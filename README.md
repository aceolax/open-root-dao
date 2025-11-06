# OpenRoot DAO

OpenRoot DAO is a revolutionary decentralized autonomous organization platform that introduces the innovative "Root Democracy" governance model, combining liquid democracy with skill-weighted voting and dynamic treasury allocation. Unlike traditional DAOs that rely on simple token-weighted voting, OpenRoot implements a sophisticated multi-layered decision-making system where community members can delegate their voting power to domain experts while retaining the ability to override decisions on critical issues. The platform features an "Expertise Graph" that tracks member contributions and knowledge areas, automatically adjusting voting weights based on relevant experience and past decision outcomes.

# OpenRoot DAO - Smart Contract Documentation

## Overview

OpenRoot DAO is a sophisticated decentralized autonomous organization (DAO) smart contract built on the Stacks blockchain using Clarity. It implements an innovative "Root Democracy" governance model that combines liquid democracy with skill-weighted voting, dynamic reputation systems, and expertise-based decision making.

## Key Features

### 🗳️ Liquid Democracy
- Members can delegate their voting power to trusted experts in specific domains
- Delegations can be revoked at any time
- Direct voting always remains available to all members

### 🎯 Skill-Weighted Voting
- Voting power is calculated based on both reputation and domain expertise
- Members build expertise scores in specific categories
- Higher expertise in relevant domains increases voting influence

### 📈 Reputation System
- Members earn reputation through participation and successful proposals
- Reputation affects voting power and proposal creation rights
- Dynamic scoring based on historical contributions

### 💰 Treasury Management
- On-chain treasury for managing DAO funds
- Proposal-based fund allocation
- Transparent tracking of all treasury operations

### ⏱️ Conviction Voting
- Voting power accumulates based on consistent participation
- Long-term active members gain increased influence
- Encourages sustained community engagement

## Contract Architecture

### Data Structures

#### Members
```clarity
{
    reputation: uint,              // Base voting power (starts at 100)
    expertise-areas: (list 5),     // Up to 5 areas of expertise
    joined-at: uint,               // Block height when joined
    total-votes: uint,             // Number of votes cast
    successful-proposals: uint     // Number of passed proposals
}
```

#### Proposals
```clarity
{
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    category: (string-ascii 50),
    amount: uint,                  // Amount to allocate if passed
    recipient: principal,          // Where funds go if passed
    votes-for: uint,
    votes-against: uint,
    conviction-score: uint,
    start-block: uint,
    end-block: uint,
    executed: bool,
    passed: bool
}
```

#### Delegations
```clarity
{
    delegate: principal,           // Who receives the voting power
    domains: (list 5),            // Domains where delegation applies
    active: bool                  // Whether delegation is currently active
}
```

#### Votes
```clarity
{
    vote-power: uint,             // Total voting power used
    support: bool,                // true = for, false = against
    conviction: uint,             // Conviction score at time of vote
    block-height: uint            // When the vote was cast
}
```

## Public Functions

### Member Management

#### `register-member`
Register a new member in the DAO.

```clarity
(register-member (expertise-areas (list 5 (string-ascii 50))))
```

**Parameters:**
- `expertise-areas`: List of up to 5 domain expertise areas

**Returns:** `(ok true)` or error

**Initial Values:**
- Reputation: 100
- Total votes: 0
- Successful proposals: 0

---

#### `delegate-votes`
Delegate your voting power to another member for specific domains.

```clarity
(delegate-votes (delegate principal) (domains (list 5 (string-ascii 50))))
```

**Parameters:**
- `delegate`: Principal address of the delegate
- `domains`: List of domains where delegation applies

**Requirements:**
- Both caller and delegate must be registered members

---

#### `revoke-delegation`
Revoke your current voting delegation.

```clarity
(revoke-delegation)
```

**Returns:** `(ok true)` or error

---

### Proposal Management

#### `create-proposal`
Create a new governance proposal.

```clarity
(create-proposal 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (category (string-ascii 50))
    (amount uint)
    (recipient principal))
```

**Parameters:**
- `title`: Proposal title (max 100 characters)
- `description`: Detailed description (max 500 characters)
- `category`: Domain category for expertise weighting
- `amount`: Funds to allocate (in microSTX)
- `recipient`: Address to receive funds if passed

**Requirements:**
- Caller must have reputation ≥ min-proposal-threshold (default: 100)
- Amount must be greater than 0

**Returns:** Proposal ID (uint)

---

#### `vote`
Cast a vote on an active proposal.

```clarity
(vote (proposal-id uint) (support bool))
```

**Parameters:**
- `proposal-id`: ID of the proposal
- `support`: `true` for yes, `false` for no

**Voting Power Calculation:**
```
voting-power = reputation + (expertise-score * 2)
```

**Conviction Calculation:**
```
conviction = (blocks-active / 1000) + (total-votes * 10)
```

**Requirements:**
- Proposal must be active (before end-block)
- Proposal must not be executed
- Caller must be a registered member

---

#### `execute-proposal`
Execute a proposal after voting period ends.

```clarity
(execute-proposal (proposal-id uint))
```

**Parameters:**
- `proposal-id`: ID of the proposal to execute

**Execution Logic:**
1. Verify voting period has ended
2. Calculate if proposal passed (votes-for > votes-against)
3. Mark proposal as executed
4. If passed, increase proposer reputation by 50

**Requirements:**
- Current block must be ≥ proposal end-block
- Proposal must not already be executed

---

### Treasury Management

#### `deposit-treasury`
Deposit STX tokens into the DAO treasury.

```clarity
(deposit-treasury (amount uint))
```

**Parameters:**
- `amount`: Amount of microSTX to deposit

**Returns:** `(ok true)` or error

---

## Read-Only Functions

### `get-member`
```clarity
(get-member (member principal))
```
Returns member data or `none` if not found.

---

### `get-proposal`
```clarity
(get-proposal (proposal-id uint))
```
Returns proposal data or `none` if not found.

---

### `get-vote`
```clarity
(get-vote (proposal-id uint) (voter principal))
```
Returns vote record or `none` if not found.

---

### `get-delegation`
```clarity
(get-delegation (delegator principal))
```
Returns delegation data or `none` if not found.

---

### `get-expertise`
```clarity
(get-expertise (member principal) (domain (string-ascii 50)))
```
Returns expertise score (0-1000) for member in specified domain.

---

### `get-proposal-count`
```clarity
(get-proposal-count)
```
Returns total number of proposals created.

---

### `get-treasury-balance`
```clarity
(get-treasury-balance)
```
Returns current treasury balance.

---

### `calculate-voting-power`
```clarity
(calculate-voting-power (member principal) (domain (string-ascii 50)))
```
Calculates total voting power for a member in a specific domain.

**Formula:** `base-reputation + (expertise-score * 2)`

---

## Admin Functions

### `update-expertise`
Update a member's expertise score (owner only).

```clarity
(update-expertise (member principal) (domain (string-ascii 50)) (score uint))
```

**Requirements:**
- Caller must be contract owner
- Score must be ≤ 1000

---

### `set-min-proposal-threshold`
Update minimum reputation required to create proposals.

```clarity
(set-min-proposal-threshold (new-threshold uint))
```

**Requirements:**
- Caller must be contract owner

---

### `set-voting-period`
Update the default voting period (in blocks).

```clarity
(set-voting-period (new-period uint))
```

**Requirements:**
- Caller must be contract owner

---

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action requires contract owner |
| u101 | err-not-found | Resource not found |
| u102 | err-unauthorized | Caller not authorized |
| u103 | err-already-exists | Resource already exists |
| u104 | err-invalid-input | Invalid input parameters |
| u105 | err-proposal-closed | Proposal voting period ended |
| u106 | err-insufficient-power | Insufficient voting power/reputation |

---

## Configuration

### Default Values
- **Minimum Proposal Threshold:** 100 reputation
- **Voting Period:** 1440 blocks (~10 days with 10-minute blocks)
- **Initial Member Reputation:** 100
- **Max Expertise Score:** 1000
- **Max Expertise Areas:** 5 per member

---

## Deployment Guide

### Prerequisites
- Stacks blockchain node or access to Stacks network
- Clarinet CLI tool (for testing and deployment)
- STX tokens for deployment costs

### Deployment Steps

1. **Install Clarinet:**
```bash
curl -L https://github.com/hirosystems/clarinet/releases/download/v1.8.0/clarinet-linux-x64.tar.gz | tar xz
```

2. **Initialize Project:**
```bash
clarinet new openroot-dao
cd openroot-dao
```

3. **Add Contract:**
Copy `openroot-dao.clar` to `contracts/` directory.

4. **Deploy to Testnet:**
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/testnet.yaml
```

5. **Deploy to Mainnet:**
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p deployments/mainnet.yaml
```

---

## Usage Examples

### Example 1: Register and Create Proposal

```clarity
;; 1. Register as a member
(contract-call? .openroot-dao register-member 
    (list "defi" "governance" "development"))

;; 2. Create a proposal
(contract-call? .openroot-dao create-proposal
    "Fund Community Event"
    "Allocate 5000 STX for annual community conference including venue, speakers, and catering"
    "community"
    u5000000000  ;; 5000 STX in microSTX
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Example 2: Vote on Proposal

```clarity
;; Vote YES on proposal #1
(contract-call? .openroot-dao vote u1 true)

;; Vote NO on proposal #2
(contract-call? .openroot-dao vote u2 false)
```

### Example 3: Delegate Voting Power

```clarity
;; Delegate to expert in DeFi and Development
(contract-call? .openroot-dao delegate-votes
    'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG
    (list "defi" "development"))
```

### Example 4: Execute Proposal

```clarity
;; After voting period ends, anyone can execute
(contract-call? .openroot-dao execute-proposal u1)
```

---

## Security Considerations

### ✅ Best Practices Implemented

1. **Principal Validation:** All member operations verify registration status
2. **Time-based Access Control:** Proposals can only be voted on during active period
3. **Double-execution Prevention:** Proposals marked as executed cannot be executed again
4. **Owner-only Functions:** Administrative functions restricted to contract owner
5. **Input Validation:** All inputs validated for range and format

### ⚠️ Important Notes

1. **Treasury Execution:** Current implementation marks proposals as passed but does not automatically transfer funds. This should be implemented in production based on specific treasury requirements.

2. **Delegation Override:** Members who have delegated votes can still vote directly. Consider if this is desired behavior for your use case.

3. **Expertise Updates:** Only contract owner can update expertise scores. Consider implementing a decentralized expertise assessment mechanism.

4. **Gas Costs:** Complex calculations may incur higher gas costs during peak network usage.

---

## Governance Model

### Voting Power Formula
```
Total Voting Power = Base Reputation + (Domain Expertise × 2)
```

**Example:**
- Member has 200 reputation
- Member has 500 expertise in "DeFi"
- Proposal is in "DeFi" category
- Voting Power = 200 + (500 × 2) = 1,200

### Conviction Scoring
```
Conviction = (Blocks Active ÷ 1,000) + (Total Votes × 10)
```

**Example:**
- Member active for 10,000 blocks
- Member has cast 50 votes
- Conviction = (10,000 ÷ 1,000) + (50 × 10) = 510

### Reputation Growth
- **Initial Registration:** +100 reputation
- **Successful Proposal:** +50 reputation
- **Long-term Participation:** Increases conviction (indirect influence)
