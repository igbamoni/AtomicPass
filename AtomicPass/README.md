# AtomicPass Smart Contract

A comprehensive atomic pass management system built on the Stacks blockchain using Clarity smart contracts. AtomicPass enables secure, indivisible operations for creating, managing, and transferring digital passes with built-in expiration and usage tracking.

## Overview

AtomicPass is a smart contract system that provides:
- **Atomic Operations**: All pass operations are indivisible and secure
- **Flexible Pass Types**: Support for multiple pass categories with different pricing and durations
- **Ownership Management**: Secure pass creation, transfer, and usage tracking
- **Administrative Controls**: Comprehensive management system for contract operators
- **Expiration Handling**: Built-in time-based pass validity

## Features

### Core Functionality
- ✅ **Pass Creation**: Users can mint passes by paying the required fee
- ✅ **Pass Usage**: Atomic marking of passes as used (prevents double-spending)
- ✅ **Pass Transfer**: Secure ownership transfer between users
- ✅ **Pass Validation**: Real-time validity checking based on expiration and usage
- ✅ **Multi-Type Support**: Different pass types with varying fees and durations

### Administrative Features
- 🔐 **Owner Controls**: Contract owner has full administrative privileges
- 👥 **Operator System**: Delegate management to authorized operators
- 🎛️ **Pass Type Management**: Create and modify pass types dynamically
- 💰 **Fee Management**: Adjustable pricing for different pass types
- 🚫 **Emergency Controls**: Contract pause and pass invalidation capabilities

### Security Features
- 🛡️ **Access Control**: Role-based permissions for all operations
- 💸 **Payment Verification**: Automatic balance checks and STX transfers
- ⏰ **Expiration Checks**: Time-based validity enforcement
- 🔒 **Atomic Operations**: Prevention of race conditions and double-spending
- 📝 **Comprehensive Logging**: All operations are recorded on-chain

## Architecture

### Data Structures

#### Pass Structure
```clarity
{
    owner: principal,
    created-at: uint,
    expires-at: uint,
    is-used: bool,
    pass-type: (string-ascii 64),
    metadata: (string-ascii 256)
}
```

#### Pass Type Structure
```clarity
{
    fee: uint,
    duration: uint,
    active: bool
}
```

### Key Maps
- `passes`: Maps pass IDs to pass data
- `user-passes`: Maps users to their owned pass IDs
- `authorized-operators`: Maps operators to authorization status
- `pass-types`: Maps pass type names to their configurations

## Installation & Deployment

### Prerequisites
- Stacks blockchain node access
- Clarity CLI tools
- STX tokens for deployment and testing

### Deployment Steps

1. **Clone the contract**
```bash
git clone <repository-url>
cd atomicpass-contract
```

2. **Deploy to testnet**
```bash
clarinet deploy --testnet
```

3. **Deploy to mainnet**
```bash
clarinet deploy --mainnet
```

### Initial Setup

After deployment, the contract owner should:

1. **Create pass types**
```clarity
(contract-call? .atomic-pass add-pass-type "basic" u1000000 u144) ;; 1 STX, 144 blocks (~24 hours)
(contract-call? .atomic-pass add-pass-type "premium" u5000000 u1008) ;; 5 STX, 1008 blocks (~1 week)
```

2. **Authorize operators (optional)**
```clarity
(contract-call? .atomic-pass authorize-operator 'SP1234...OPERATOR)
```

## Usage

### Creating a Pass

Users can create passes by calling the `create-pass` function:

```clarity
;; Create a basic pass with metadata
(contract-call? .atomic-pass create-pass "basic" "Event access pass for BlockConf 2024")
```

### Using a Pass

Pass owners can mark their passes as used:

```clarity
;; Use pass with ID 1
(contract-call? .atomic-pass use-pass u1)
```

### Transferring a Pass

Pass owners can transfer ownership to another user:

```clarity
;; Transfer pass ID 1 to another user
(contract-call? .atomic-pass transfer-pass u1 'SP5678...RECIPIENT)
```

### Checking Pass Validity

Anyone can check if a pass is valid:

```clarity
;; Check if pass ID 1 is valid
(contract-call? .atomic-pass is-pass-valid u1)
```

## API Reference

### Read-Only Functions

#### `get-pass-info`
Returns detailed information about a specific pass.
```clarity
(get-pass-info (pass-id uint)) -> (optional pass-data)
```

#### `get-user-passes`
Returns list of pass IDs owned by a user.
```clarity
(get-user-passes (user principal)) -> (list 100 uint)
```

#### `is-pass-valid`
Checks if a pass is valid (not used and not expired).
```clarity
(is-pass-valid (pass-id uint)) -> bool
```

#### `get-contract-info`
Returns general contract information.
```clarity
(get-contract-info) -> contract-info
```

#### `get-pass-type-info`
Returns information about a specific pass type.
```clarity
(get-pass-type-info (type-name (string-ascii 64))) -> (optional pass-type-info)
```

### Public Functions

#### `create-pass`
Creates a new pass for the caller.
```clarity
(create-pass (pass-type (string-ascii 64)) (metadata (string-ascii 256))) -> (response uint uint)
```

#### `use-pass`
Marks a pass as used (atomic operation).
```clarity
(use-pass (pass-id uint)) -> (response bool uint)
```

#### `transfer-pass`
Transfers pass ownership to another user.
```clarity
(transfer-pass (pass-id uint) (new-owner principal)) -> (response bool uint)
```

### Administrative Functions

#### `add-pass-type`
Creates a new pass type (owner/operator only).
```clarity
(add-pass-type (type-name (string-ascii 64)) (fee uint) (duration uint)) -> (response bool uint)
```

#### `authorize-operator`
Authorizes a new operator (owner only).
```clarity
(authorize-operator (operator principal)) -> (response bool uint)
```

#### `toggle-contract`
Enables or disables the contract (owner only).
```clarity
(toggle-contract (enabled bool)) -> (response bool uint)
```

## Security Considerations

### Access Control
- **Contract Owner**: Has full administrative privileges
- **Authorized Operators**: Limited administrative privileges
- **Users**: Can only manage their own passes

### Payment Security
- All payments are verified before pass creation
- STX transfers are atomic with pass creation
- Balance checks prevent insufficient fund scenarios

### Time-Based Security
- Pass expiration is enforced at the block level
- No possibility of using expired passes
- Creation timestamps are immutable

### Anti-Double-Spending
- Pass usage is an atomic operation
- Once used, passes cannot be reused
- Transfer operations check usage status

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | `err-owner-only` | Operation requires contract owner |
| 101 | `err-not-authorized` | Caller not authorized for operation |
| 102 | `err-pass-not-found` | Pass ID does not exist |
| 103 | `err-pass-expired` | Pass has expired |
| 104 | `err-pass-already-used` | Pass has already been used |
| 105 | `err-insufficient-payment` | Insufficient STX balance |
| 106 | `err-pass-exists` | Pass already exists |
| 107 | `err-invalid-duration` | Invalid duration specified |

## Examples

### Complete Pass Lifecycle

```clarity
;; 1. Owner sets up pass types
(contract-call? .atomic-pass add-pass-type "event" u2000000 u288) ;; 2 STX, ~48 hours

;; 2. User creates a pass
(contract-call? .atomic-pass create-pass "event" "Concert ticket for venue ABC")
;; Returns: (ok u1) - Pass ID 1 created

;; 3. Check pass validity
(contract-call? .atomic-pass is-pass-valid u1)
;; Returns: true

;; 4. Transfer pass to friend
(contract-call? .atomic-pass transfer-pass u1 'SP9876...FRIEND)
;; Returns: (ok true)

;; 5. Friend uses the pass
(contract-call? .atomic-pass use-pass u1)
;; Returns: (ok true)

;; 6. Check pass validity after use
(contract-call? .atomic-pass is-pass-valid u1)
;; Returns: false (pass is now used)
```

### Operator Management

```clarity
;; Owner authorizes an operator
(contract-call? .atomic-pass authorize-operator 'SP1111...OPERATOR)

;; Operator creates a new pass type
(contract-call? .atomic-pass add-pass-type "vip" u10000000 u2016) ;; 10 STX, ~2 weeks

;; Owner revokes operator access
(contract-call? .atomic-pass revoke-operator 'SP1111...OPERATOR)
```

### Emergency Procedures

```clarity
;; Disable contract in emergency
(contract-call? .atomic-pass toggle-contract false)

;; Invalidate a specific pass
(contract-call? .atomic-pass invalidate-pass u123)

;; Re-enable contract
(contract-call? .atomic-pass toggle-contract true)
```

## Gas Optimization

The contract is optimized for gas efficiency:
- Minimal storage operations
- Efficient data structures
- Atomic operations prevent multiple transactions
- Read-only functions for queries

## Testing

### Unit Tests
Run the included test suite:
```bash
clarinet test
```

### Integration Tests
Test with a local Stacks node:
```bash
clarinet integrate
```

## Upgrade Path

The contract is designed to be upgradeable through:
- New contract deployment with data migration
- Operator system for delegated management
- Emergency controls for critical situations

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

### Development Guidelines
- Follow Clarity best practices
- Include comprehensive tests
- Document all new functions
- Maintain security standards

## Support

For support and questions:
- Create an issue in the repository
- Join our Discord community
- Check the documentation wiki

## Roadmap

### Phase 1 ✅
- Basic pass creation and management
- Pass type system
- Transfer functionality

### Phase 2 🚧
- Batch operations
- Pass metadata extensions
- Integration APIs

### Phase 3 📋
- Cross-chain compatibility
- Advanced analytics
- Mobile SDK