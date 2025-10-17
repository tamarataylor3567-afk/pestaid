
A blockchain-based platform ensuring fair and transparent distribution of pesticide subsidies to farmers using smart contracts on the Stacks blockchain.

## Overview

PestAid addresses the challenges in traditional pesticide subsidy programs by providing:
- **Transparent Distribution**: All subsidy allocations and distributions are recorded on-chain
- **Fair Access**: Automated eligibility verification and priority-based allocation
- **Fraud Prevention**: Immutable records and verification mechanisms
- **Efficient Processing**: Streamlined application and approval workflows

## System Architecture

### Core Components

1. **Farmer Registry Contract** (`farmer-registry.clar`)
   - Farmer registration and profile management
   - Land ownership verification
   - Farmer classification and scoring
   - Historical performance tracking

2. **Subsidy Distribution Contract** (`subsidy-distribution.clar`)
   - Subsidy program management
   - Application processing
   - Automated distribution calculations
   - Payment processing and tracking

## Key Features

### 🚜 Farmer Management
- **Registration System**: Secure farmer onboarding with identity verification
- **Profile Management**: Comprehensive farmer profiles with land details
- **Classification Tiers**: Different farmer categories (small, medium, large-scale)
- **Performance Scoring**: Track subsidy utilization and farming outcomes

### 💰 Subsidy Programs
- **Program Creation**: Administrators can create targeted subsidy programs
- **Eligibility Rules**: Automated eligibility checking based on farmer profiles
- **Priority Allocation**: Fair distribution based on need and performance
- **Budget Management**: Real-time tracking of program budgets and allocations

### 📋 Application Processing
- **Digital Applications**: Streamlined online application process
- **Automated Verification**: Smart contract-based eligibility verification
- **Status Tracking**: Real-time application status updates
- **Appeal Process**: Mechanism for handling disputed applications

### 📊 Transparency & Reporting
- **Public Dashboards**: View program statistics and distributions
- **Audit Trails**: Complete transaction history for accountability
- **Performance Metrics**: Track program effectiveness and outcomes
- **Compliance Reporting**: Generate reports for regulatory requirements

## Data Models

### Farmer Profile
```clarity
{
  farmer-id: uint,
  owner: principal,
  name: string-ascii,
  location: string-ascii,
  land-size: uint,
  farm-type: string-ascii,
  registration-date: uint,
  verification-status: string-ascii,
  performance-score: uint,
  total-subsidies-received: uint
}
```

### Subsidy Program
```clarity
{
  program-id: uint,
  name: string-ascii,
  budget: uint,
  allocated: uint,
  distributed: uint,
  start-block: uint,
  end-block: uint,
  eligibility-criteria: string-ascii,
  status: string-ascii
}
```

### Subsidy Application
```clarity
{
  application-id: uint,
  program-id: uint,
  farmer-id: uint,
  applicant: principal,
  requested-amount: uint,
  approved-amount: uint,
  application-date: uint,
  status: string-ascii,
  priority-score: uint
}
```

## Smart Contract Functions

### Farmer Registry Functions
- `register-farmer`: Register new farmer with profile details
- `update-farmer-profile`: Update farmer information
- `verify-farmer`: Admin verification of farmer credentials
- `get-farmer-profile`: Retrieve farmer information
- `calculate-eligibility-score`: Compute farmer priority score

### Subsidy Distribution Functions
- `create-subsidy-program`: Create new subsidy program
- `apply-for-subsidy`: Submit subsidy application
- `process-applications`: Batch process pending applications
- `distribute-subsidy`: Transfer approved subsidies
- `update-application-status`: Modify application status
- `get-program-statistics`: Retrieve program metrics

## Verification & Security

### Multi-Layer Verification
1. **Identity Verification**: Farmer identity and land ownership verification
2. **Eligibility Checks**: Automated compliance with program criteria
3. **Anti-Fraud Measures**: Detection of duplicate applications and fraud patterns
4. **Administrative Oversight**: Human verification for high-value applications

### Security Features
- **Access Control**: Role-based permissions for different user types
- **Data Integrity**: Immutable record keeping on blockchain
- **Smart Validation**: Automated checks prevent invalid transactions
- **Audit Logging**: Complete transaction history for accountability

## Subsidy Calculation Algorithm

The system uses a priority-based allocation algorithm:

1. **Base Eligibility**: Check farmer registration and program criteria
2. **Priority Scoring**: Calculate score based on:
   - Farm size (smaller farms get higher priority)
   - Previous subsidy history (prevent over-allocation)
   - Performance metrics (reward good outcomes)
   - Geographic factors (prioritize underserved areas)
3. **Budget Allocation**: Distribute available funds based on priority scores
4. **Fair Distribution**: Ensure equitable access across all farmer categories

## Usage Examples

### Register a Farmer
```clarity
(contract-call? .farmer-registry register-farmer
  "John Smith"
  "District A, State B"
  u50  ;; 50 hectares
  "Organic Farming"
)
```

### Create Subsidy Program
```clarity
(contract-call? .subsidy-distribution create-subsidy-program
  "Organic Pesticide Program 2024"
  u1000000  ;; 1M STX budget
  u100000   ;; Start block
  u200000   ;; End block
  "organic-farming"
)
```

### Apply for Subsidy
```clarity
(contract-call? .subsidy-distribution apply-for-subsidy
  u1        ;; Program ID
  u5000     ;; Requested amount
  "Pest control for organic crops"
)
```

## Governance & Administration

### Administrative Roles
- **System Administrator**: Overall system management and configuration
- **Program Manager**: Create and manage subsidy programs
- **Verifier**: Verify farmer credentials and applications
- **Auditor**: Review transactions and generate compliance reports

### Governance Mechanisms
- **Multi-signature Controls**: Critical operations require multiple approvals
- **Emergency Procedures**: Ability to pause/resume system operations
- **Upgrade Pathways**: Controlled contract upgrade mechanisms
- **Community Feedback**: Channels for farmer and stakeholder input

## Development & Testing

### Setup
```bash
# Clone the project
git clone <repository-url>
cd pestaid

# Install dependencies
npm install

# Run tests
npm test

# Check contracts
clarinet check
```

### Testing Framework
- **Unit Tests**: Individual function testing
- **Integration Tests**: Multi-contract interaction testing
- **Scenario Tests**: End-to-end workflow testing
- **Performance Tests**: Load and stress testing

## Deployment Guide

### Prerequisites
- Stacks wallet for deployment
- STX tokens for deployment costs
- Verified farmer data for initial setup

### Deployment Steps
1. Deploy `farmer-registry` contract first
2. Deploy `subsidy-distribution` contract
3. Initialize system parameters
4. Register initial administrators
5. Create initial subsidy programs

## Roadmap & Future Enhancements

### Phase 2 Features
- **Mobile Applications**: Farmer-friendly mobile interfaces
- **IoT Integration**: Connect with farm sensors and devices
- **AI-Powered Verification**: Automated fraud detection
- **Cross-Border Programs**: Multi-regional subsidy coordination

### Phase 3 Vision
- **Carbon Credit Integration**: Link subsidies to environmental outcomes
- **Supply Chain Tracking**: End-to-end crop tracking
- **Insurance Integration**: Connect with crop insurance programs
- **Market Access**: Direct farmer-to-market connections

## Contributing

We welcome contributions from the community! Please see our [Contributing Guidelines](CONTRIBUTING.md) for details on:
- Code standards and conventions
- Testing requirements
- Pull request process
- Security considerations

## Support & Documentation

- **Technical Documentation**: Detailed API and function references
- **User Guides**: Step-by-step guides for farmers and administrators
- **FAQ**: Common questions and troubleshooting
- **Community Forum**: Connect with other users and developers

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---

**PestAid** - Democratizing agricultural subsidies through blockchain technology 🌱