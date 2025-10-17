;; PestAid Farmer Registry Contract
;; Manages farmer registration, verification, and profile data

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-FARMER-NOT-FOUND (err u404))
(define-constant ERR-FARMER-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-PARAMETERS (err u400))
(define-constant ERR-VERIFICATION-FAILED (err u403))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u402))
(define-constant ERR-INVALID-STATUS (err u422))

;; Data Variables
(define-data-var next-farmer-id uint u1)
(define-data-var total-farmers uint u0)
(define-data-var total-verified-farmers uint u0)
(define-data-var contract-owner principal CONTRACT-OWNER)

;; Data Maps
(define-map farmer-profiles
    uint ;; farmer-id
    {
        owner: principal,
        name: (string-ascii 100),
        location: (string-ascii 150),
        land-size: uint, ;; in hectares
        farm-type: (string-ascii 50),
        registration-date: uint,
        verification-status: (string-ascii 20),
        performance-score: uint,
        total-subsidies-received: uint,
        verification-date: (optional uint),
        verifier: (optional principal),
        is-active: bool
    }
)

(define-map farmer-by-owner
    principal ;; owner
    uint ;; farmer-id
)

(define-map farmer-location-index
    (string-ascii 150) ;; location
    (list 100 uint) ;; list of farmer-ids
)

(define-map farmer-type-index
    (string-ascii 50) ;; farm-type
    (list 100 uint) ;; list of farmer-ids
)

(define-map authorized-verifiers
    principal
    {
        is-authorized: bool,
        specialization: (string-ascii 50),
        authorized-date: uint,
        total-verifications: uint
    }
)

(define-map farmer-performance-history
    uint ;; farmer-id
    {
        total-applications: uint,
        successful-applications: uint,
        total-amount-received: uint,
        last-subsidy-date: (optional uint),
        compliance-score: uint,
        feedback-count: uint
    }
)

;; Authorization functions
(define-private (is-contract-owner)
    (is-eq tx-sender (var-get contract-owner))
)

(define-private (is-authorized-verifier (user principal))
    (match (map-get? authorized-verifiers user)
        verifier-data (get is-authorized verifier-data)
        false
    )
)

(define-private (is-farmer-owner (farmer-id uint))
    (match (map-get? farmer-profiles farmer-id)
        farmer-data (is-eq tx-sender (get owner farmer-data))
        false
    )
)

;; Helper functions
(define-private (calculate-priority-score (farmer-id uint))
    (match (map-get? farmer-profiles farmer-id)
        farmer-data
        (begin
            (let (
                (land-size (get land-size farmer-data))
                (performance-score (get performance-score farmer-data))
                (subsidies-received (get total-subsidies-received farmer-data))
                (is-verified (is-eq (get verification-status farmer-data) "verified"))
            )
            ;; Priority calculation: smaller farms get higher priority, verified farmers get bonus
            (+ 
                ;; Base score inversely related to land size (max 100 points)
                (if (> land-size u0) (/ u10000 land-size) u100)
                ;; Performance bonus (0-50 points)
                (if (<= performance-score u50) performance-score u50)
                ;; Verification bonus (25 points)
                (if is-verified u25 u0)
                ;; Penalty for high subsidy history (reduce by 1 point per 1000 STX received)
                (if (> subsidies-received u0) (- u0 (/ subsidies-received u1000)) u0)
            ))
        )
        u0
    )
)

(define-private (add-to-location-index (location (string-ascii 150)) (farmer-id uint))
    (let (
        (current-list (default-to (list) (map-get? farmer-location-index location)))
        (updated-list (unwrap-panic (as-max-len? (append current-list farmer-id) u100)))
    )
    (map-set farmer-location-index location updated-list)
    )
)

(define-private (add-to-type-index (farm-type (string-ascii 50)) (farmer-id uint))
    (let (
        (current-list (default-to (list) (map-get? farmer-type-index farm-type)))
        (updated-list (unwrap-panic (as-max-len? (append current-list farmer-id) u100)))
    )
    (map-set farmer-type-index farm-type updated-list)
    )
)

;; Public functions

;; Register new farmer
(define-public (register-farmer 
    (name (string-ascii 100))
    (location (string-ascii 150))
    (land-size uint)
    (farm-type (string-ascii 50))
)
    (let (
        (farmer-id (var-get next-farmer-id))
        (existing-farmer (map-get? farmer-by-owner tx-sender))
    )
    ;; Check if farmer already registered
    (asserts! (is-none existing-farmer) ERR-FARMER-ALREADY-EXISTS)
    ;; Validate parameters
    (asserts! (> (len name) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> (len location) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> land-size u0) ERR-INVALID-PARAMETERS)
    (asserts! (> (len farm-type) u0) ERR-INVALID-PARAMETERS)
    
    ;; Create farmer profile
    (map-set farmer-profiles farmer-id {
        owner: tx-sender,
        name: name,
        location: location,
        land-size: land-size,
        farm-type: farm-type,
        registration-date: stacks-block-height,
        verification-status: "pending",
        performance-score: u0,
        total-subsidies-received: u0,
        verification-date: none,
        verifier: none,
        is-active: true
    })
    
    ;; Create owner mapping
    (map-set farmer-by-owner tx-sender farmer-id)
    
    ;; Initialize performance history
    (map-set farmer-performance-history farmer-id {
        total-applications: u0,
        successful-applications: u0,
        total-amount-received: u0,
        last-subsidy-date: none,
        compliance-score: u100, ;; Start with perfect compliance
        feedback-count: u0
    })
    
    ;; Update indices
    (add-to-location-index location farmer-id)
    (add-to-type-index farm-type farmer-id)
    
    ;; Update counters
    (var-set next-farmer-id (+ farmer-id u1))
    (var-set total-farmers (+ (var-get total-farmers) u1))
    
    (ok farmer-id)
    )
)

;; Update farmer profile (only by farmer owner)
(define-public (update-farmer-profile
    (farmer-id uint)
    (name (string-ascii 100))
    (location (string-ascii 150))
    (land-size uint)
    (farm-type (string-ascii 50))
)
    (let (
        (farmer-data (unwrap! (map-get? farmer-profiles farmer-id) ERR-FARMER-NOT-FOUND))
    )
    ;; Only farmer owner can update
    (asserts! (is-eq tx-sender (get owner farmer-data)) ERR-NOT-AUTHORIZED)
    ;; Validate parameters
    (asserts! (> (len name) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> (len location) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> land-size u0) ERR-INVALID-PARAMETERS)
    (asserts! (> (len farm-type) u0) ERR-INVALID-PARAMETERS)
    
    ;; Update profile (preserve existing verification and performance data)
    (map-set farmer-profiles farmer-id (merge farmer-data {
        name: name,
        location: location,
        land-size: land-size,
        farm-type: farm-type
    }))
    
    ;; Update indices if location or type changed
    (if (not (is-eq (get location farmer-data) location))
        (add-to-location-index location farmer-id)
        true
    )
    (if (not (is-eq (get farm-type farmer-data) farm-type))
        (add-to-type-index farm-type farmer-id)
        true
    )
    
    (ok true)
    )
)

;; Verify farmer (only by authorized verifiers)
(define-public (verify-farmer (farmer-id uint) (verification-status (string-ascii 20)))
    (let (
        (farmer-data (unwrap! (map-get? farmer-profiles farmer-id) ERR-FARMER-NOT-FOUND))
        (verifier-data (unwrap! (map-get? authorized-verifiers tx-sender) ERR-NOT-AUTHORIZED))
    )
    ;; Check if verifier is authorized
    (asserts! (get is-authorized verifier-data) ERR-NOT-AUTHORIZED)
    ;; Validate status
    (asserts! (or (is-eq verification-status "verified") 
                  (is-eq verification-status "rejected")
                  (is-eq verification-status "pending")) ERR-INVALID-STATUS)
    
    ;; Update farmer verification
    (map-set farmer-profiles farmer-id (merge farmer-data {
        verification-status: verification-status,
        verification-date: (some stacks-block-height),
        verifier: (some tx-sender)
    }))
    
    ;; Update verifier statistics
    (map-set authorized-verifiers tx-sender (merge verifier-data {
        total-verifications: (+ (get total-verifications verifier-data) u1)
    }))
    
    ;; Update total verified farmers count
    (if (is-eq verification-status "verified")
        (var-set total-verified-farmers (+ (var-get total-verified-farmers) u1))
        true
    )
    
    (ok true)
    )
)

;; Authorize new verifier (only by contract owner)
(define-public (authorize-verifier 
    (verifier principal)
    (specialization (string-ascii 50))
)
    (begin
    ;; Only contract owner can authorize verifiers
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    ;; Validate parameters
    (asserts! (> (len specialization) u0) ERR-INVALID-PARAMETERS)
    
    (map-set authorized-verifiers verifier {
        is-authorized: true,
        specialization: specialization,
        authorized-date: stacks-block-height,
        total-verifications: u0
    })
    
    (ok true)
    )
)

;; Deactivate farmer account
(define-public (deactivate-farmer (farmer-id uint))
    (let (
        (farmer-data (unwrap! (map-get? farmer-profiles farmer-id) ERR-FARMER-NOT-FOUND))
    )
    ;; Only farmer owner or contract owner can deactivate
    (asserts! (or (is-eq tx-sender (get owner farmer-data)) (is-contract-owner)) ERR-NOT-AUTHORIZED)
    
    ;; Update farmer status
    (map-set farmer-profiles farmer-id (merge farmer-data {
        is-active: false
    }))
    
    (ok true)
    )
)

;; Update farmer performance (called by subsidy distribution contract)
(define-public (update-farmer-performance
    (farmer-id uint)
    (application-successful bool)
    (amount-received uint)
)
    (let (
        (farmer-data (unwrap! (map-get? farmer-profiles farmer-id) ERR-FARMER-NOT-FOUND))
        (performance-data (unwrap! (map-get? farmer-performance-history farmer-id) ERR-FARMER-NOT-FOUND))
    )
    ;; Update farmer profile subsidy total
    (map-set farmer-profiles farmer-id (merge farmer-data {
        total-subsidies-received: (+ (get total-subsidies-received farmer-data) amount-received),
        performance-score: (if application-successful 
                             (if (<= (+ (get performance-score farmer-data) u5) u100) (+ (get performance-score farmer-data) u5) u100)
                             (if (>= (- (get performance-score farmer-data) u2) u0) (- (get performance-score farmer-data) u2) u0))
    }))
    
    ;; Update performance history
    (map-set farmer-performance-history farmer-id {
        total-applications: (+ (get total-applications performance-data) u1),
        successful-applications: (if application-successful 
                                    (+ (get successful-applications performance-data) u1)
                                    (get successful-applications performance-data)),
        total-amount-received: (+ (get total-amount-received performance-data) amount-received),
        last-subsidy-date: (some stacks-block-height),
        compliance-score: (get compliance-score performance-data),
        feedback-count: (get feedback-count performance-data)
    })
    
    (ok true)
    )
)

;; Read-only functions

;; Get farmer profile by ID
(define-read-only (get-farmer-profile (farmer-id uint))
    (map-get? farmer-profiles farmer-id)
)

;; Get farmer by owner
(define-read-only (get-farmer-by-owner (owner principal))
    (match (map-get? farmer-by-owner owner)
        farmer-id (map-get? farmer-profiles farmer-id)
        none
    )
)

;; Get farmer performance history
(define-read-only (get-farmer-performance (farmer-id uint))
    (map-get? farmer-performance-history farmer-id)
)

;; Calculate farmer eligibility score
(define-read-only (get-farmer-priority-score (farmer-id uint))
    (calculate-priority-score farmer-id)
)

;; Get farmers by location
(define-read-only (get-farmers-by-location (location (string-ascii 150)))
    (map-get? farmer-location-index location)
)

;; Get farmers by type
(define-read-only (get-farmers-by-type (farm-type (string-ascii 50)))
    (map-get? farmer-type-index farm-type)
)

;; Check if farmer is verified
(define-read-only (is-farmer-verified (farmer-id uint))
    (match (map-get? farmer-profiles farmer-id)
        farmer-data (is-eq (get verification-status farmer-data) "verified")
        false
    )
)

;; Check if user is authorized verifier
(define-read-only (is-authorized-verifier-check (verifier principal))
    (is-authorized-verifier verifier)
)

;; Get system statistics
(define-read-only (get-system-stats)
    {
        total-farmers: (var-get total-farmers),
        total-verified-farmers: (var-get total-verified-farmers),
        next-farmer-id: (var-get next-farmer-id)
    }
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
