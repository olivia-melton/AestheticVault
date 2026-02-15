# AestheticVault

A decentralized smart contract platform for merit-based aesthetic competitions on the Stacks blockchain. AestheticVault enables creators to submit artistic works, communities to vote anonymously, and winners (laureates) to receive tokenized rewards through secure escrow mechanics.

## Overview

AestheticVault provides a transparent and trustless framework for running creative competitions where:
- Creators submit aesthetic works with IPFS-based content storage
- Community members vote anonymously during designated voting periods
- Prize pools are held in escrow and automatically distributed to winners
- All competition data is immutably recorded on-chain

## Features

### Competition Management
- Create time-bound aesthetic competitions with configurable submission and voting periods
- Define custom prize pools with STX token escrow
- Track competition lifecycle through open, voting, and closed states
- Support for multiple concurrent competitions

### Creative Submissions
- Submit artistic works with metadata (title, description, IPFS content hash)
- Automatic submission tracking and validation
- Block-height based timestamping for all submissions
- Support for up to 10 submissions per competition (configurable)

### Anonymous Voting System
- One vote per user per competition
- Anonymous voting during designated periods
- Self-voting prevention mechanism
- Real-time vote counting and ranking

### Automated Prize Distribution
- Secure STX token escrow for prize pools
- Automatic winner determination based on vote counts
- Smart contract-based prize transfer to laureates
- Support for additional contributions to prize pools

## Technical Specifications

**Blockchain:** Stacks
**Language:** Clarity
**Contract Version:** 1.0.0
**Token Standard:** STX (native Stacks tokens)

### Smart Contract Architecture

#### Data Structures

**Competitions Map:**
```clarity
{
  title: string-ascii 100,
  description: string-utf8 500,
  creator: principal,
  prize-pool: uint,
  start-block: uint,
  voting-start-block: uint,
  end-block: uint,
  status: string-ascii 20,
  winner: optional principal,
  total-submissions: uint
}
```

**Submissions Map:**
```clarity
{
  creator: principal,
  title: string-ascii 100,
  content-hash: string-ascii 64,
  description: string-utf8 500,
  submission-block: uint,
  votes: uint
}
```

**Votes Map:**
```clarity
{
  submission-id: uint,
  vote-block: uint
}
```

#### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action restricted to contract owner |
| u101 | err-not-found | Resource not found |
| u102 | err-already-exists | Resource already exists |
| u103 | err-competition-closed | Competition is closed |
| u104 | err-competition-active | Competition is still active |
| u105 | err-already-voted | User has already voted |
| u106 | err-cannot-vote-own | Cannot vote for own submission |
| u107 | err-insufficient-funds | Insufficient funds for operation |
| u108 | err-invalid-submission | Invalid submission data |
| u109 | err-voting-not-started | Voting period has not started |
| u110 | err-voting-ended | Voting period has ended |
| u111 | err-no-winner | No winner could be determined |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or higher
- [Node.js](https://nodejs.org/) v18 or higher
- [Stacks Wallet](https://www.hiro.so/wallet) for testnet/mainnet deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd AestheticVault
```

2. Navigate to the contract directory:
```bash
cd AestheticVault_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

5. Run tests with coverage:
```bash
npm run test:report
```

6. Watch mode for development:
```bash
npm run test:watch
```

## Usage Examples

### Creating a Competition

```clarity
;; Create a competition with 1000 STX prize pool
;; Submission period: 144 blocks (~24 hours)
;; Voting period: 288 blocks (~48 hours)
(contract-call? .AestheticVault create-competition
  "Digital Art Showcase 2026"
  u"Submit your best digital artwork for a chance to win 1000 STX"
  u1000000000  ;; 1000 STX in microSTX
  u144         ;; submission duration in blocks
  u288         ;; voting duration in blocks
)
;; Returns: (ok u0) where u0 is the competition ID
```

### Submitting Creative Work

```clarity
;; Submit artwork to competition ID 0
(contract-call? .AestheticVault submit-work
  u0  ;; competition-id
  "Sunset Dreams"
  "QmYwAPJzv5CZsnA625s3Xf2nemtYgPpHdWEz79ojWnPbdG"  ;; IPFS hash
  u"An abstract representation of sunset over mountains"
)
;; Returns: (ok u0) where u0 is the submission ID
```

### Voting for a Submission

```clarity
;; Vote for submission ID 2 in competition 0
(contract-call? .AestheticVault vote-for-submission
  u0  ;; competition-id
  u2  ;; submission-id
)
;; Returns: (ok true)
```

### Finalizing Competition

```clarity
;; Finalize competition and distribute prizes
;; Can only be called after voting period ends
(contract-call? .AestheticVault finalize-competition u0)
;; Returns: (ok <winner-principal>)
```

### Adding to Prize Pool

```clarity
;; Add 500 STX to competition 0 prize pool
(contract-call? .AestheticVault add-to-prize-pool
  u0
  u500000000  ;; 500 STX in microSTX
)
;; Returns: (ok true)
```

## Contract Functions Documentation

### Public Functions

#### create-competition
Creates a new aesthetic competition with escrowed prize pool.

**Parameters:**
- `title` (string-ascii 100): Competition title
- `description` (string-utf8 500): Competition description
- `prize-amount` (uint): Prize pool in microSTX
- `submission-duration` (uint): Number of blocks for submission period
- `voting-duration` (uint): Number of blocks for voting period

**Returns:** `(ok uint)` - Competition ID

**Errors:** `err-insufficient-funds`

#### submit-work
Submit creative work to an active competition.

**Parameters:**
- `competition-id` (uint): Target competition ID
- `title` (string-ascii 100): Submission title
- `content-hash` (string-ascii 64): IPFS or content hash
- `description` (string-utf8 500): Submission description

**Returns:** `(ok uint)` - Submission ID

**Errors:** `err-not-found`, `err-competition-closed`

#### vote-for-submission
Cast an anonymous vote for a submission during voting period.

**Parameters:**
- `competition-id` (uint): Competition ID
- `submission-id` (uint): Submission ID to vote for

**Returns:** `(ok true)`

**Errors:** `err-not-found`, `err-voting-not-started`, `err-voting-ended`, `err-already-voted`, `err-cannot-vote-own`

#### finalize-competition
Determine winner and distribute prize pool. Must be called after voting ends.

**Parameters:**
- `competition-id` (uint): Competition ID to finalize

**Returns:** `(ok principal)` - Winner's principal address

**Errors:** `err-not-found`, `err-competition-active`, `err-competition-closed`, `err-no-winner`

#### add-to-prize-pool
Add additional funds to a competition's prize pool.

**Parameters:**
- `competition-id` (uint): Competition ID
- `amount` (uint): Amount to add in microSTX

**Returns:** `(ok true)`

**Errors:** `err-not-found`, `err-competition-closed`, `err-insufficient-funds`

### Read-Only Functions

#### get-competition
Retrieve full competition details.

**Parameters:**
- `competition-id` (uint): Competition ID

**Returns:** `(ok (optional {...}))` - Competition data or none

#### get-submission
Retrieve submission details.

**Parameters:**
- `competition-id` (uint): Competition ID
- `submission-id` (uint): Submission ID

**Returns:** `(ok (optional {...}))` - Submission data or none

#### get-user-vote
Get a user's vote in a specific competition.

**Parameters:**
- `competition-id` (uint): Competition ID
- `voter` (principal): Voter's principal address

**Returns:** `(ok (optional {...}))` - Vote data or none

#### has-voted-for-submission
Check if a user voted for a specific submission.

**Parameters:**
- `competition-id` (uint): Competition ID
- `submission-id` (uint): Submission ID
- `voter` (principal): Voter's principal address

**Returns:** `(ok bool)`

#### get-competition-status
Get detailed status information for a competition.

**Parameters:**
- `competition-id` (uint): Competition ID

**Returns:** `(ok {...})` - Status object with current state, block heights, and action permissions

**Errors:** `err-not-found`

#### get-competition-count
Get total number of competitions created.

**Returns:** `(ok uint)` - Total competition count

#### get-submission-count
Get number of submissions for a competition.

**Parameters:**
- `competition-id` (uint): Competition ID

**Returns:** `(ok uint)` - Submission count

## Deployment Guide

### Testnet Deployment

1. Configure Clarinet for testnet:
```bash
clarinet integrate
```

2. Deploy to testnet:
```bash
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Verify deployment:
```bash
clarinet deployments check -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Prepare mainnet configuration:
```bash
clarinet deployments generate --mainnet
```

2. Review deployment plan carefully:
```bash
cat deployments/default.mainnet-plan.yaml
```

3. Deploy to mainnet (ensure sufficient STX for deployment):
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

4. Verify contract on Stacks explorer:
```
https://explorer.stacks.co/txid/<deployment-txid>
```

### Post-Deployment

After deployment, note the contract principal address in the format:
```
<deployer-address>.AestheticVault
```

Users will interact with the contract using this principal in their function calls.

## Security Notes

### Competition Integrity
- **Immutable Prize Pools:** Once a competition is created, the prize pool is locked in escrow and cannot be withdrawn by the creator
- **One Vote Per User:** Each principal can only vote once per competition, preventing vote manipulation
- **Self-Vote Prevention:** Creators cannot vote for their own submissions
- **Time-Lock Mechanisms:** Submissions and voting are strictly enforced by block heights

### Potential Considerations

1. **Winner Determination:** The current implementation selects the winner from the first 10 submissions (u0-u9) due to Clarity's iteration limitations. For competitions expecting more submissions, consider implementing an off-chain indexing solution or multiple finalization calls.

2. **Prize Distribution:** Prizes are automatically transferred upon finalization. Ensure the contract has sufficient balance before calling `finalize-competition`.

3. **No Cancellation:** Competitions cannot be cancelled once created. Prize pools are locked until finalization.

4. **Block Height Timing:** All timing is based on block heights, not wall-clock time. On Stacks, blocks are produced approximately every 10 minutes.

5. **Content Storage:** The contract stores IPFS hashes but does not verify content availability. Ensure content is properly pinned on IPFS.

### Best Practices

- Always test competitions on testnet before mainnet deployment
- Verify block height calculations for submission and voting periods
- Consider adding a delay between voting-start and end blocks to allow sufficient voting time
- Pin all content to reliable IPFS nodes or use Pinata/Infura for production
- Monitor competition status using read-only functions before actions
- Keep track of competition IDs and submission IDs off-chain for better UX

## Testing

The contract includes comprehensive unit tests using Vitest and Clarinet SDK.

### Running Tests

```bash
# Run all tests
npm test

# Run with coverage and cost analysis
npm run test:report

# Watch mode for development
npm run test:watch
```

### Test Coverage

Tests should cover:
- Competition creation and lifecycle
- Submission validation and storage
- Voting mechanics and restrictions
- Winner determination logic
- Prize distribution
- Error conditions and edge cases

## License

ISC

## Contributing

Contributions are welcome. Please ensure all tests pass and add tests for new features.

## Support

For issues, questions, or contributions, please open an issue in the repository.

---

**Version:** 1.0.0
**Last Updated:** February 2026
