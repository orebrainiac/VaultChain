# VaultChain - Scheduled Treasury Release Management

## Overview

VaultChain is an innovative Stacks smart contract that provides secure, time-locked fund distribution. It acts as a digital treasury vault that automatically releases funds to beneficiaries on a predetermined schedule, ensuring trust and transparency in scheduled payments.

## 🔐 What is VaultChain?

VaultChain creates secure "vaults" that hold and distribute funds automatically over time. Vault owners can schedule regular releases to beneficiaries without manual intervention, making it perfect for trust funds, vesting schedules, and structured payments.

## ✨ Core Capabilities

- **Time-Locked Releases**: Funds unlock automatically on schedule
- **Customizable Schedules**: Set any interval (minimum 1 day)
- **Vault Management**: Lock, reopen, or close vaults as needed
- **Complete Transparency**: Track all releases and vault history
- **Minimal System Charge**: Only 0.5% per release
- **Efficient Batching**: Process multiple vaults simultaneously

## 📋 Vault Status Types

Vaults exist in three states:

- **OPEN (1)**: Active and releasing funds on schedule
- **LOCKED (2)**: Temporarily suspended by owner
- **CLOSED (3)**: Permanently disabled

## 🚀 Main Functions

### For Vault Owners

#### `open-vault`
Creates a new scheduled release vault.
```clarity
(open-vault beneficiary-principal amount schedule-in-blocks)
```

#### `lock-vault`
Temporarily suspends an active vault.
```clarity
(lock-vault vault-id)
```

#### `reopen-vault`
Reactivates a locked vault.
```clarity
(reopen-vault vault-id)
```

#### `close-vault`
Permanently stops vault operations.
```clarity
(close-vault vault-id)
```

### For Anyone

#### `unlock-vault`
Processes a scheduled vault release (callable by anyone).
```clarity
(unlock-vault vault-id)
```

#### `batch-unlock-vaults`
Processes multiple vault releases in one transaction.
```clarity
(batch-unlock-vaults (list vault-id-1 vault-id-2 ...))
```

### Query Functions

- `get-vault`: Retrieve vault details
- `get-owner-vaults`: Get all vaults owned by an address
- `is-vault-unlocked`: Check if vault is ready for release
- `get-vault-counter`: Total vaults created
- `get-system-charge`: Current charge rate
- `get-system-reserves`: System reserve balance

## 💡 Perfect For

- **Trust Funds**: Distribute inheritance on schedule
- **Vesting Schedules**: Release tokens to team members over time
- **Structured Settlements**: Ensure scheduled legal payments
- **Allowances**: Create automated periodic distributions
- **Escrow Services**: Time-locked fund releases

## 🔧 Technical Specifications

- **Minimum Schedule**: 144 blocks (~1 day)
- **System Charge**: 50 basis points (0.5%)
- **Max Vaults Per Owner**: 100
- **Bulk Operation Limit**: 20 vaults per transaction

## 🛡️ Security Architecture

- Owner-exclusive vault management
- Pre-transaction balance validation
- State-based operation restrictions
- Complete audit trail for all releases
- Immutable historical records

## 📊 Vault Structure

Each vault stores:
- Owner and beneficiary addresses
- Release amount and schedule interval
- Next unlock block height
- Current vault status
- Total amount released
- Release counter
- Opening timestamp

## 🎯 Quick Start Guide

1. Deploy VaultChain contract
2. Call `open-vault` with beneficiary, amount, and schedule
3. Vault automatically becomes ready at scheduled intervals
4. Anyone can trigger `unlock-vault` when due
5. Manage vault lifecycle with lock/reopen/close functions

## ⚡ Gas Efficiency

Utilize `batch-unlock-vaults` to process multiple ready vaults in a single transaction, dramatically reducing gas costs.

## 🔐 Administrative Controls

System admin can:
- Adjust system charge (maximum 10%)
- Withdraw from system reserves

## 📝 Event System

VaultChain logs events for:
- Vault openings
- Vault unlocks
- All events include full context and block heights

---

**Securing scheduled payments on Stacks**