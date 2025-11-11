# 🚨 Emergency Alert Rewards System

A decentralized emergency alert system built on the Stacks blockchain that rewards users for reporting and verifying emergency situations in their communities.

## 🔥 Overview

The Emergency Alert Rewards System enables community members to:
- 📢 Report emergency situations and receive rewards
- ✅ Verify reported emergencies through a staking mechanism
- 💰 Earn rewards based on the severity of verified emergencies
- 🏆 Build reputation through accurate reporting and verification

## 🚀 Features

### 🔔 Emergency Reporting
- Report emergencies with location, description, and severity level
- Automatic reward calculation based on emergency severity
- Timestamped alerts with blockchain immutability

### 🔍 Community Verification
- Stake-based verification system to prevent spam
- Minimum stake requirement to participate in verification
- Democratic voting system with configurable thresholds

### 💎 Reward System
- Automatic reward distribution for verified emergencies
- Tiered rewards based on severity levels:
  - 🟢 Low: 1x base reward (1 STX)
  - 🟡 Medium: 2x base reward (2 STX)
  - 🟠 High: 3x base reward (3 STX)
  - 🔴 Critical: 4x base reward (4 STX)

### 📊 Analytics & Stats
- Track user statistics and reputation
- Monitor contract performance metrics
- View verification accuracy and history

## 📋 Contract Functions

### 🔧 Public Functions

#### `report-emergency`
Report a new emergency alert
```clarity
(report-emergency location description severity)
```
- `location`: String description of emergency location
- `description`: Detailed description of the emergency
- `severity`: Severity level (1=Low, 2=Medium, 3=High, 4=Critical)

#### `verify-alert`
Verify an existing emergency alert
```clarity
(verify-alert alert-id is-valid stake-amount)
```
- `alert-id`: ID of the alert to verify
- `is-valid`: Boolean indicating if the alert is valid
- `stake-amount`: STX amount to stake for verification

#### `claim-reward`
Claim reward for a verified emergency alert
```clarity
(claim-reward alert-id)
```
- `alert-id`: ID of the verified alert to claim reward for

#### `resolve-alert`
Mark an emergency as resolved
```clarity
(resolve-alert alert-id)
```
- `alert-id`: ID of the alert to mark as resolved

#### `withdraw-stake`
Withdraw staked STX after alert resolution
```clarity
(withdraw-stake alert-id)
```
- `alert-id`: ID of the alert to withdraw stake from

#### `fund-contract`
Add STX to the contract's reward pool
```clarity
(fund-contract)
```

### 👀 Read-Only Functions

#### `get-alert`
Retrieve alert details by ID
```clarity
(get-alert alert-id)
```

#### `get-user-stats`
Get statistics for a specific user
```clarity
(get-user-stats user-principal)
```

#### `get-contract-stats`
Get overall contract statistics
```clarity
(get-contract-stats)
```

## 🏗️ Setup & Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm for testing

### Installation
1. Clone the repository
```bash
git clone <repository-url>
cd Emergency-Alert-Rewards
```

2. Check contract syntax
```bash
clarinet check
```

3. Run tests
```bash
npm install
npm test
```

### 🎮 Usage Example

1. **Report an Emergency**
```bash
clarinet console
(contract-call? .Emergency-Alert-Rewards report-emergency 
  "Downtown Main Street" 
  "Building fire with people trapped" 
  u4)
```

2. **Verify the Alert**
```bash
(contract-call? .Emergency-Alert-Rewards verify-alert u1 true u100000)
```

3. **Claim Reward**
```bash
(contract-call? .Emergency-Alert-Rewards claim-reward u1)
```

## 🛡️ Security Features

- 🔒 Owner-only functions for sensitive operations
- 💰 Stake-based verification to prevent spam
- ✋ Anti-double-voting mechanisms
- 🔄 Proper state management and validation

## 📈 Status Levels

- **Pending** (0): Alert awaiting verification
- **Verified** (1): Alert confirmed by community
- **Rejected** (2): Alert deemed invalid
- **Resolved** (3): Emergency situation resolved


## 📄 License

MIT License - see LICENSE file for details

