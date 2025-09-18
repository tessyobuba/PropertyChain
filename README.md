# PropertyChain Smart Contract

A blockchain-based real estate tokenization platform built on Stacks that facilitates secure digital property ownership transfers with multi-party verification protocols.

## Overview

PropertyChain enables the tokenization of real estate assets on the blockchain, providing a secure, transparent, and efficient way to handle property transactions. The platform uses a three-party verification system involving buyers, sellers, and certified validators to ensure transaction legitimacy.

## Key Features

- **Asset Tokenization**: Convert real estate properties into digital tokens on the blockchain
- **Multi-Party Verification**: Three-way confirmation system (buyer, seller, validator)
- **Escrow System**: Automatic fund holding during transaction processing
- **Validator Network**: Certified validators for transaction verification
- **Automated Refunds**: Time-based automatic refunds for expired transactions
- **Admin Controls**: Platform administration for validator management

## Architecture

### Data Structures

- **Real Estate Assets**: Stores property information including owner, metadata, market value, and sale status
- **Certified Validators**: Registry of approved validators with regional operating areas
- **Holding Transactions**: Escrow system for pending property transfers

### Key Components

1. **Asset Management**: Registration, metadata updates, and sale listings
2. **Transaction System**: Multi-stage verification process with escrow
3. **Validator Network**: Certified third-party verification system
4. **Administration**: Platform governance and validator management

## Core Functions

### Asset Management

- `register-asset`: Register a new property on the platform
- `update-asset-metadata`: Update property information (owner only)
- `list-asset-for-sale`: List property for sale with price
- `remove-asset-from-sale`: Remove property from market

### Transaction Processing

- `initiate-purchase-transaction`: Start purchase process with escrow deposit
- `confirm-transaction-as-vendor`: Seller confirms transaction
- `confirm-transaction-as-validator`: Validator verifies and confirms
- `finalize-transfer`: Complete ownership transfer after all confirmations
- `cancel-transaction`: Cancel pending transaction with refund
- `refund-expired-transaction`: Auto-refund for expired transactions

### Validator Management (Admin Only)

- `add-validator`: Add certified validator to network
- `deactivate-validator`: Remove validator from active status
- `transfer-platform-admin`: Transfer platform administration

### Query Functions

- `get-asset`: Retrieve property details
- `is-asset-holder`: Check property ownership
- `get-holding-details`: View pending transaction details
- `is-validator-active`: Check validator status
- `get-validator-details`: Get validator information

## Transaction Flow

1. **Property Registration**: Owner registers property with metadata and market value
2. **List for Sale**: Owner lists property with sale price
3. **Purchase Initiation**: Buyer initiates purchase, funds held in escrow
4. **Multi-Party Confirmation**: 
   - Buyer confirms (automatic on initiation)
   - Seller confirms transaction
   - Validator verifies and confirms
5. **Transfer Completion**: Ownership transfers, funds released to seller
6. **Transaction Cleanup**: Escrow cleared, property delisted

## Security Features

- **Input Validation**: All user inputs are sanitized and validated
- **Authorization Checks**: Proper access control for all functions
- **Time-Based Expiry**: Transactions expire after ~10 days (1440 blocks)
- **Escrow Protection**: Funds secured during transaction processing
- **Multi-Party Verification**: Prevents fraudulent transactions

## Error Handling

Comprehensive error codes for different scenarios:
- `ERR-UNAUTHORIZED-ACCESS` (100): Access denied
- `ERR-ASSET-NOT-EXISTS` (101): Property not found
- `ERR-ASSET-ALREADY-EXISTS` (102): Property already registered
- `ERR-NOT-ASSET-HOLDER` (103): Not property owner
- `ERR-ASSET-NOT-LISTED` (104): Property not for sale
- `ERR-INSUFFICIENT-BALANCE` (105): Insufficient funds
- `ERR-TRANSACTION-NOT-EXISTS` (106): Transaction not found
- `ERR-TRANSACTION-DEADLINE-PASSED` (107): Transaction expired
- `ERR-INVALID-INPUT` (111): Invalid input data
- `ERR-TRANSACTION-EXISTS` (112): Transaction already exists
- `ERR-NOT-EXPIRED` (113): Transaction not yet expired

## Usage Example

```clarity
;; Register a property
(contract-call? .property-chain register-asset 
  "property-uuid-1234-5678-9012-3456789012" 
  "3BR/2BA House, 2000 sqft, Downtown" 
  u500000)

;; List for sale
(contract-call? .property-chain list-asset-for-sale 
  "property-uuid-1234-5678-9012-3456789012" 
  u450000)

;; Initiate purchase
(contract-call? .property-chain initiate-purchase-transaction 
  "property-uuid-1234-5678-9012-3456789012")
```

## Prerequisites

- Stacks blockchain environment
- STX tokens for transaction fees and property purchases
- Certified validator network for transaction verification

## Deployment

Deploy the contract on Stacks blockchain using:
```bash
clarinet deploy --testnet
```

## Testing

Run comprehensive tests using:
```bash
clarinet test
```

