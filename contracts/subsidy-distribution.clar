;; PestAid Subsidy Distribution Contract
;; Manages subsidy programs, applications, and distributions

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-PROGRAM-NOT-FOUND (err u404))
(define-constant ERR-APPLICATION-NOT-FOUND (err u405))
(define-constant ERR-INVALID-PARAMETERS (err u400))
(define-constant ERR-PROGRAM-EXPIRED (err u408))
(define-constant ERR-PROGRAM-NOT-ACTIVE (err u406))
(define-constant ERR-INSUFFICIENT-BUDGET (err u407))
(define-constant ERR-FARMER-NOT-ELIGIBLE (err u403))
(define-constant ERR-DUPLICATE-APPLICATION (err u409))
(define-constant ERR-APPLICATION-ALREADY-PROCESSED (err u410))
(define-constant ERR-INVALID-STATUS (err u422))
(define-constant ERR-TRANSFER-FAILED (err u500))

;; Data Variables
(define-data-var next-program-id uint u1)
(define-data-var next-application-id uint u1)
(define-data-var total-programs uint u0)
(define-data-var total-applications uint u0)
(define-data-var total-distributed-amount uint u0)
(define-data-var contract-owner principal CONTRACT-OWNER)
(define-data-var system-active bool true)

;; Data Maps
(define-map subsidy-programs
    uint ;; program-id
    {
        name: (string-ascii 100),
        description: (string-ascii 500),
        budget: uint,
        allocated: uint,
        distributed: uint,
        start-block: uint,
        end-block: uint,
        eligibility-criteria: (string-ascii 100),
        min-land-size: uint,
        max-land-size: uint,
        target-farm-types: (list 10 (string-ascii 50)),
        max-amount-per-farmer: uint,
        status: (string-ascii 20),
        created-by: principal,
        created-at: uint,
        total-applications: uint,
        approved-applications: uint
    }
)

(define-map subsidy-applications
    uint ;; application-id
    {
        program-id: uint,
        farmer-id: uint,
        applicant: principal,
        requested-amount: uint,
        approved-amount: uint,
        application-date: uint,
        status: (string-ascii 20),
        priority-score: uint,
        justification: (string-ascii 500),
        reviewed-by: (optional principal),
        reviewed-at: (optional uint),
        distribution-date: (optional uint)
    }
)

(define-map farmer-applications
    {farmer-id: uint, program-id: uint}
    uint ;; application-id
)

(define-map program-type-index
    (string-ascii 50) ;; farm-type
    (list 50 uint) ;; list of program-ids
)

(define-map program-managers
    principal
    {
        is-authorized: bool,
        specialization: (string-ascii 100),
        programs-managed: uint,
        authorized-date: uint
    }
)

(define-map application-queue
    uint ;; program-id
    (list 200 uint) ;; list of application-ids sorted by priority
)

(define-map distribution-history
    uint ;; application-id
    {
        distributed-amount: uint,
        distribution-block: uint,
        transaction-hash: (optional (buff 32)),
        recipient: principal,
        program-name: (string-ascii 100)
    }
)

;; Authorization functions
(define-private (is-contract-owner)
    (is-eq tx-sender (var-get contract-owner))
)

(define-private (is-authorized-manager (user principal))
    (match (map-get? program-managers user)
        manager-data (get is-authorized manager-data)
        false
    )
)

(define-private (is-system-active)
    (var-get system-active)
)

;; Helper functions
(define-private (is-program-active (program-id uint))
    (match (map-get? subsidy-programs program-id)
        program-data 
        (and 
            (is-eq (get status program-data) "active")
            (>= stacks-block-height (get start-block program-data))
            (<= stacks-block-height (get end-block program-data))
        )
        false
    )
)

(define-private (calculate-application-priority (farmer-id uint) (program-id uint) (requested-amount uint))
    ;; This would typically call the farmer-registry contract to get farmer score
    ;; For now, implementing a simplified version
    (let (
        (base-score u50)
        (amount-factor (if (> requested-amount u0) (/ u10000 requested-amount) u10))
        (urgency-factor u20)
    )
    (+ base-score amount-factor urgency-factor)
    )
)

(define-private (check-farmer-eligibility (farmer-id uint) (program-id uint))
    (match (map-get? subsidy-programs program-id)
        program-data
        (begin
            ;; For now, return true - in full implementation would check farmer-registry
            ;; Would verify: land size, farm type, verification status, etc.
            true
        )
        false
    )
)

(define-private (add-to-type-index (farm-type (string-ascii 50)) (program-id uint))
    (let (
        (current-list (default-to (list) (map-get? program-type-index farm-type)))
        (updated-list (unwrap-panic (as-max-len? (append current-list program-id) u50)))
    )
    (map-set program-type-index farm-type updated-list)
    )
)

(define-private (add-to-application-queue (program-id uint) (application-id uint))
    (let (
        (current-queue (default-to (list) (map-get? application-queue program-id)))
        (updated-queue (unwrap-panic (as-max-len? (append current-queue application-id) u200)))
    )
    (map-set application-queue program-id updated-queue)
    )
)

(define-private (update-program-statistics (program-id uint) (approved bool) (amount uint))
    (match (map-get? subsidy-programs program-id)
        program-data
        (begin
            (map-set subsidy-programs program-id (merge program-data {
                total-applications: (+ (get total-applications program-data) u1),
                approved-applications: (if approved 
                                         (+ (get approved-applications program-data) u1)
                                         (get approved-applications program-data)),
                allocated: (if approved 
                             (+ (get allocated program-data) amount)
                             (get allocated program-data))
            }))
            true
        )
        false
    )
)

;; Public functions

;; Create new subsidy program
(define-public (create-subsidy-program
    (name (string-ascii 100))
    (description (string-ascii 500))
    (budget uint)
    (start-block uint)
    (end-block uint)
    (eligibility-criteria (string-ascii 100))
    (min-land-size uint)
    (max-land-size uint)
    (target-farm-types (list 10 (string-ascii 50)))
    (max-amount-per-farmer uint)
)
    (let (
        (program-id (var-get next-program-id))
    )
    ;; Check authorization (contract owner or authorized manager)
    (asserts! (or (is-contract-owner) (is-authorized-manager tx-sender)) ERR-NOT-AUTHORIZED)
    ;; Validate parameters
    (asserts! (> (len name) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> budget u0) ERR-INVALID-PARAMETERS)
    (asserts! (> end-block start-block) ERR-INVALID-PARAMETERS)
    (asserts! (> max-amount-per-farmer u0) ERR-INVALID-PARAMETERS)
    (asserts! (>= max-land-size min-land-size) ERR-INVALID-PARAMETERS)
    
    ;; Create program
    (map-set subsidy-programs program-id {
        name: name,
        description: description,
        budget: budget,
        allocated: u0,
        distributed: u0,
        start-block: start-block,
        end-block: end-block,
        eligibility-criteria: eligibility-criteria,
        min-land-size: min-land-size,
        max-land-size: max-land-size,
        target-farm-types: target-farm-types,
        max-amount-per-farmer: max-amount-per-farmer,
        status: "active",
        created-by: tx-sender,
        created-at: stacks-block-height,
        total-applications: u0,
        approved-applications: u0
    })
    
    ;; Update indices for target farm types (simplified approach)
    ;; In a full implementation, would iterate through target-farm-types
    ;; For now, just add the first farm type if the list is not empty
    (if (> (len target-farm-types) u0)
        (match (element-at target-farm-types u0)
            first-type (add-to-type-index first-type program-id)
            true
        )
        true
    )
    
    ;; Update counters
    (var-set next-program-id (+ program-id u1))
    (var-set total-programs (+ (var-get total-programs) u1))
    
    ;; Update manager statistics
    (if (is-authorized-manager tx-sender)
        (match (map-get? program-managers tx-sender)
            manager-data
            (map-set program-managers tx-sender (merge manager-data {
                programs-managed: (+ (get programs-managed manager-data) u1)
            }))
            true
        )
        true
    )
    
    (ok program-id)
    )
)


;; Apply for subsidy
(define-public (apply-for-subsidy
    (program-id uint)
    (farmer-id uint)
    (requested-amount uint)
    (justification (string-ascii 500))
)
    (let (
        (application-id (var-get next-application-id))
        (program-data (unwrap! (map-get? subsidy-programs program-id) ERR-PROGRAM-NOT-FOUND))
        (existing-application (map-get? farmer-applications {farmer-id: farmer-id, program-id: program-id}))
    )
    ;; Check system is active
    (asserts! (is-system-active) ERR-NOT-AUTHORIZED)
    ;; Check if program is active
    (asserts! (is-program-active program-id) ERR-PROGRAM-NOT-ACTIVE)
    ;; Check for duplicate application
    (asserts! (is-none existing-application) ERR-DUPLICATE-APPLICATION)
    ;; Validate parameters
    (asserts! (> requested-amount u0) ERR-INVALID-PARAMETERS)
    (asserts! (<= requested-amount (get max-amount-per-farmer program-data)) ERR-INVALID-PARAMETERS)
    (asserts! (> (len justification) u0) ERR-INVALID-PARAMETERS)
    ;; Check farmer eligibility
    (asserts! (check-farmer-eligibility farmer-id program-id) ERR-FARMER-NOT-ELIGIBLE)
    
    ;; Calculate priority score
    (let (
        (priority-score (calculate-application-priority farmer-id program-id requested-amount))
    )
    
    ;; Create application
    (map-set subsidy-applications application-id {
        program-id: program-id,
        farmer-id: farmer-id,
        applicant: tx-sender,
        requested-amount: requested-amount,
        approved-amount: u0,
        application-date: stacks-block-height,
        status: "pending",
        priority-score: priority-score,
        justification: justification,
        reviewed-by: none,
        reviewed-at: none,
        distribution-date: none
    })
    
    ;; Create farmer application mapping
    (map-set farmer-applications {farmer-id: farmer-id, program-id: program-id} application-id)
    
    ;; Add to application queue
    (add-to-application-queue program-id application-id)
    
    ;; Update counters
    (var-set next-application-id (+ application-id u1))
    (var-set total-applications (+ (var-get total-applications) u1))
    
    (ok application-id)
    )
    )
)

;; Process application (approve/reject)
(define-public (process-application
    (application-id uint)
    (approved bool)
    (approved-amount uint)
)
    (let (
        (application-data (unwrap! (map-get? subsidy-applications application-id) ERR-APPLICATION-NOT-FOUND))
        (program-data (unwrap! (map-get? subsidy-programs (get program-id application-data)) ERR-PROGRAM-NOT-FOUND))
    )
    ;; Check authorization
    (asserts! (or (is-contract-owner) (is-authorized-manager tx-sender)) ERR-NOT-AUTHORIZED)
    ;; Check if application is pending
    (asserts! (is-eq (get status application-data) "pending") ERR-APPLICATION-ALREADY-PROCESSED)
    ;; Validate approved amount if approved
    (if approved
        (begin
            (asserts! (> approved-amount u0) ERR-INVALID-PARAMETERS)
            (asserts! (<= approved-amount (get requested-amount application-data)) ERR-INVALID-PARAMETERS)
            ;; Check if sufficient budget available
            (asserts! (<= (+ (get allocated program-data) approved-amount) (get budget program-data)) ERR-INSUFFICIENT-BUDGET)
        )
        true
    )
    
    ;; Update application
    (map-set subsidy-applications application-id (merge application-data {
        status: (if approved "approved" "rejected"),
        approved-amount: (if approved approved-amount u0),
        reviewed-by: (some tx-sender),
        reviewed-at: (some stacks-block-height)
    }))
    
    ;; Update program statistics
    (update-program-statistics (get program-id application-data) approved (if approved approved-amount u0))
    
    (ok true)
    )
)

;; Distribute subsidy to approved application
(define-public (distribute-subsidy (application-id uint))
    (let (
        (application-data (unwrap! (map-get? subsidy-applications application-id) ERR-APPLICATION-NOT-FOUND))
        (program-data (unwrap! (map-get? subsidy-programs (get program-id application-data)) ERR-PROGRAM-NOT-FOUND))
        (distribution-amount (get approved-amount application-data))
    )
    ;; Check authorization
    (asserts! (or (is-contract-owner) (is-authorized-manager tx-sender)) ERR-NOT-AUTHORIZED)
    ;; Check if application is approved
    (asserts! (is-eq (get status application-data) "approved") ERR-INVALID-STATUS)
    ;; Check if not already distributed
    (asserts! (is-none (get distribution-date application-data)) ERR-APPLICATION-ALREADY-PROCESSED)
    
    ;; Transfer STX to applicant (simplified - in real implementation would use proper STX transfer)
    ;; For now, just record the distribution
    
    ;; Update application with distribution date
    (map-set subsidy-applications application-id (merge application-data {
        status: "distributed",
        distribution-date: (some stacks-block-height)
    }))
    
    ;; Update program distributed amount
    (map-set subsidy-programs (get program-id application-data) (merge program-data {
        distributed: (+ (get distributed program-data) distribution-amount)
    }))
    
    ;; Record distribution history
    (map-set distribution-history application-id {
        distributed-amount: distribution-amount,
        distribution-block: stacks-block-height,
        transaction-hash: none,
        recipient: (get applicant application-data),
        program-name: (get name program-data)
    })
    
    ;; Update global statistics
    (var-set total-distributed-amount (+ (var-get total-distributed-amount) distribution-amount))
    
    (ok distribution-amount)
    )
)

;; Batch process applications by priority
(define-public (batch-process-applications (program-id uint) (max-applications uint))
    (let (
        (program-data (unwrap! (map-get? subsidy-programs program-id) ERR-PROGRAM-NOT-FOUND))
        (application-queue-list (default-to (list) (map-get? application-queue program-id)))
    )
    ;; Check authorization
    (asserts! (or (is-contract-owner) (is-authorized-manager tx-sender)) ERR-NOT-AUTHORIZED)
    ;; Check if program exists and has applications
    (asserts! (> (len application-queue-list) u0) ERR-APPLICATION-NOT-FOUND)
    
    ;; Process applications in batch (simplified implementation)
    (ok (len application-queue-list))
    )
)

;; Update program status
(define-public (update-program-status (program-id uint) (new-status (string-ascii 20)))
    (let (
        (program-data (unwrap! (map-get? subsidy-programs program-id) ERR-PROGRAM-NOT-FOUND))
    )
    ;; Check authorization
    (asserts! (or (is-contract-owner) (is-authorized-manager tx-sender)) ERR-NOT-AUTHORIZED)
    ;; Validate status
    (asserts! (or (is-eq new-status "active")
                  (is-eq new-status "paused")
                  (is-eq new-status "ended")
                  (is-eq new-status "cancelled")) ERR-INVALID-STATUS)
    
    ;; Update program status
    (map-set subsidy-programs program-id (merge program-data {
        status: new-status
    }))
    
    (ok true)
    )
)

;; Authorize program manager
(define-public (authorize-program-manager
    (manager principal)
    (specialization (string-ascii 100))
)
    (begin
    ;; Only contract owner can authorize managers
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    ;; Validate parameters
    (asserts! (> (len specialization) u0) ERR-INVALID-PARAMETERS)
    
    (map-set program-managers manager {
        is-authorized: true,
        specialization: specialization,
        programs-managed: u0,
        authorized-date: stacks-block-height
    })
    
    (ok true)
    )
)

;; Emergency system pause
(define-public (pause-system)
    (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (var-set system-active false)
    (ok true)
    )
)

;; Resume system
(define-public (resume-system)
    (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (var-set system-active true)
    (ok true)
    )
)

;; Read-only functions

;; Get program details
(define-read-only (get-program-details (program-id uint))
    (map-get? subsidy-programs program-id)
)

;; Get application details
(define-read-only (get-application-details (application-id uint))
    (map-get? subsidy-applications application-id)
)

;; Get farmer application for program
(define-read-only (get-farmer-application (farmer-id uint) (program-id uint))
    (match (map-get? farmer-applications {farmer-id: farmer-id, program-id: program-id})
        application-id (map-get? subsidy-applications application-id)
        none
    )
)

;; Get programs by farm type
(define-read-only (get-programs-by-type (farm-type (string-ascii 50)))
    (map-get? program-type-index farm-type)
)

;; Get application queue for program
(define-read-only (get-application-queue (program-id uint))
    (map-get? application-queue program-id)
)

;; Get distribution history
(define-read-only (get-distribution-history (application-id uint))
    (map-get? distribution-history application-id)
)

;; Check if program is active
(define-read-only (check-program-active (program-id uint))
    (is-program-active program-id)
)

;; Get program statistics
(define-read-only (get-program-statistics (program-id uint))
    (match (map-get? subsidy-programs program-id)
        program-data
        (some {
            total-budget: (get budget program-data),
            allocated: (get allocated program-data),
            distributed: (get distributed program-data),
            remaining-budget: (- (get budget program-data) (get allocated program-data)),
            total-applications: (get total-applications program-data),
            approved-applications: (get approved-applications program-data),
            approval-rate: (if (> (get total-applications program-data) u0)
                             (/ (* (get approved-applications program-data) u100) (get total-applications program-data))
                             u0)
        })
        none
    )
)

;; Get system statistics
(define-read-only (get-system-statistics)
    {
        total-programs: (var-get total-programs),
        total-applications: (var-get total-applications),
        total-distributed: (var-get total-distributed-amount),
        system-active: (var-get system-active)
    }
)

;; Check if user is authorized manager
(define-read-only (is-manager-authorized (manager principal))
    (is-authorized-manager manager)
)

;; Administrative functions

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
    (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (var-set contract-owner new-owner)
    (ok true)
    )
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)
