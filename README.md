# ContestDAO

A decentralized peer-judged design evaluation framework for creative contests built on the Stacks blockchain using Clarity smart contracts.

## Overview

ContestDAO enables creators to host design contests with prize pools, allowing participants to submit entries and community members to serve as peer judges. The platform ensures fair and transparent winner determination through on-chain voting and automated prize distribution.

## Features

- **Decentralized Contest Creation**: Anyone can create a contest with customizable parameters including prize pools, deadlines, and minimum judge requirements
- **Prize Pool Escrow**: Prize funds are locked in the contract until winner determination, ensuring security and trust
- **Submission Management**: One submission per participant per contest, timestamped on-chain
- **Peer-Based Judging**: Community-driven evaluation system where judges score submissions (0-100 scale) with feedback
- **Anti-Gaming Mechanisms**: Participants cannot judge their own submissions
- **Transparent Scoring**: All judgments are recorded on-chain with aggregate scoring
- **Automated Prize Distribution**: Winners can claim prizes once contests are finalized
- **Flexible Timeline**: Separate submission and judging periods with block-height-based deadlines

## Technical Specifications

**Blockchain**: Stacks
**Language**: Clarity 3
**Contract Version**: 1.0.0
**Epoch**: Latest

### Data Structures

#### Contest
```clarity
{
  creator: principal,
  title: (string-ascii 100),
  description: (string-ascii 500),
  prize-pool: uint,
  submission-deadline: uint,
  judging-deadline: uint,
  min-judges: uint,
  is-finalized: bool,
  winner: (optional principal)
}
```

#### Submission
```clarity
{
  contest-id: uint,
  creator: principal,
  submission-uri: (string-ascii 256),
  timestamp: uint,
  total-score: uint,
  judge-count: uint
}
```

#### Judgment
```clarity
{
  score: uint,
  feedback: (string-ascii 256)
}
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation restricted to contract owner |
| u101 | err-not-found | Resource not found |
| u102 | err-unauthorized | Caller lacks permission |
| u103 | err-already-exists | Resource already exists |
| u104 | err-contest-closed | Contest deadline has passed |
| u105 | err-contest-active | Contest is still active |
| u106 | err-invalid-params | Invalid parameters provided |
| u107 | err-already-submitted | User already submitted to this contest |
| u108 | err-already-judged | Judge already evaluated this submission |
| u109 | err-cannot-judge-own | Cannot judge own submission |
| u110 | err-insufficient-balance | Insufficient balance for operation |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity runtime packaged as a CLI
- [Stacks Wallet](https://www.hiro.so/wallet) - For mainnet/testnet interactions

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ContestDAO
```

2. Install Clarinet (if not already installed):
```bash
# macOS
brew install clarinet

# Other platforms - see https://github.com/hirosystems/clarinet
```

3. Verify installation:
```bash
cd ContestDAO_contract
clarinet --version
```

4. Run tests (if available):
```bash
clarinet test
```

5. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Creating a Contest

```clarity
(contract-call? .ContestDAO create-contest
  "Logo Design Contest"
  "Design a modern logo for our new DeFi platform. Must include blue color scheme."
  u1000000 ;; 1 STX prize pool (in microSTX)
  u1050   ;; Submission deadline (block height)
  u1100   ;; Judging deadline (block height)
  u3      ;; Minimum 3 judges required
)
;; Returns: (ok u0) where u0 is the contest-id
```

### Submitting an Entry

```clarity
(contract-call? .ContestDAO submit-entry
  u0 ;; contest-id
  "ipfs://QmXyz123..." ;; IPFS URI to submission
)
;; Returns: (ok u0) where u0 is the submission-id
```

### Judging a Submission

```clarity
(contract-call? .ContestDAO judge-submission
  u0  ;; submission-id
  u85 ;; score (0-100)
  "Great use of color and clean typography. Could improve spacing."
)
;; Returns: (ok true)
```

### Finalizing a Contest

```clarity
;; Contest creator finalizes after judging period
(contract-call? .ContestDAO finalize-contest u0)
;; Returns: (ok true)
```

### Setting the Winner

```clarity
;; Contest creator sets winner based on highest scores
(contract-call? .ContestDAO set-winner
  u0 ;; contest-id
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 ;; winner principal
)
;; Returns: (ok true)
```

### Claiming Prize

```clarity
;; Winner claims the prize pool
(contract-call? .ContestDAO claim-prize u0)
;; Returns: (ok true)
```

## Contract Functions Documentation

### Public Functions

#### create-contest
Creates a new design contest with prize pool escrow.

**Parameters:**
- `title` (string-ascii 100): Contest title
- `description` (string-ascii 500): Contest description and requirements
- `prize-pool` (uint): Prize amount in microSTX
- `submission-deadline` (uint): Block height when submissions close
- `judging-deadline` (uint): Block height when judging closes
- `min-judges` (uint): Minimum number of judges required

**Returns:** `(ok contest-id)` or error

**Requirements:**
- Prize pool must be > 0
- Submission deadline must be in the future
- Judging deadline must be after submission deadline
- Minimum judges must be > 0
- Caller must have sufficient STX balance

#### submit-entry
Submit a design entry to an active contest.

**Parameters:**
- `contest-id` (uint): Target contest identifier
- `submission-uri` (string-ascii 256): URI pointing to submission (e.g., IPFS)

**Returns:** `(ok submission-id)` or error

**Requirements:**
- Contest must exist
- Current block height must be before submission deadline
- User cannot have already submitted to this contest

#### judge-submission
Evaluate a submission with a score and feedback.

**Parameters:**
- `submission-id` (uint): Submission to judge
- `score` (uint): Score from 0-100
- `feedback` (string-ascii 256): Written feedback

**Returns:** `(ok true)` or error

**Requirements:**
- Submission must exist
- Current block must be after submission deadline
- Current block must be before judging deadline
- Judge cannot be the submission creator
- Judge cannot have already judged this submission
- Score must be between 0-100

#### finalize-contest
Mark contest as finalized (creator only).

**Parameters:**
- `contest-id` (uint): Contest to finalize

**Returns:** `(ok true)` or error

**Requirements:**
- Contest must exist
- Caller must be contest creator
- Current block must be after judging deadline
- Contest must not already be finalized

#### set-winner
Designate the contest winner (creator only).

**Parameters:**
- `contest-id` (uint): Contest identifier
- `winner` (principal): Winner's principal address

**Returns:** `(ok true)` or error

**Requirements:**
- Contest must exist and be finalized
- Caller must be contest creator
- Winner must have a valid submission

#### claim-prize
Allow winner to claim the prize pool.

**Parameters:**
- `contest-id` (uint): Contest identifier

**Returns:** `(ok true)` or error

**Requirements:**
- Contest must be finalized
- Winner must be set
- Caller must be the designated winner

### Read-Only Functions

#### get-contest
Retrieve contest details.

**Parameters:** `contest-id` (uint)
**Returns:** `(ok (optional contest-data))`

#### get-submission
Retrieve submission details.

**Parameters:** `submission-id` (uint)
**Returns:** `(ok (optional submission-data))`

#### get-average-score
Calculate average score for a submission.

**Parameters:** `submission-id` (uint)
**Returns:** `(ok uint)` - average score or u0 if no judges

#### get-judgment
Retrieve a specific judge's evaluation.

**Parameters:**
- `submission-id` (uint)
- `judge` (principal)

**Returns:** `(ok (optional judgment-data))`

#### get-user-submission
Get user's submission ID for a contest.

**Parameters:**
- `contest-id` (uint)
- `user` (principal)

**Returns:** `(ok (optional submission-id))`

#### is-contest-submission
Verify if a submission belongs to a contest.

**Parameters:**
- `contest-id` (uint)
- `submission-id` (uint)

**Returns:** `(ok bool)`

#### get-judge-participation
Get number of submissions a judge has evaluated in a contest.

**Parameters:**
- `contest-id` (uint)
- `judge` (principal)

**Returns:** `(ok uint)`

#### get-contest-nonce
Get the next contest ID.

**Returns:** `(ok uint)`

#### get-submission-nonce
Get the next submission ID.

**Returns:** `(ok uint)`

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
cd ContestDAO_contract
clarinet console
```

2. Deploy and interact with contract:
```clarity
(contract-call? .ContestDAO create-contest "Test Contest" "Description" u1000000 u100 u200 u3)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

3. Verify deployment on [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Review and audit contract code thoroughly

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Verify on [Stacks Explorer](https://explorer.stacks.co/)

## Security Notes

### Audited Considerations

- **Prize Pool Security**: Funds are locked in contract escrow and only released to verified winners
- **Reentrancy Protection**: Clarity's design prevents reentrancy attacks
- **Access Control**: Creator-only functions protected by principal verification
- **Deadline Enforcement**: Block-height-based deadlines prevent manipulation
- **Double-Submission Prevention**: Map-based tracking prevents duplicate submissions
- **Self-Judging Prevention**: Built-in check prevents users from judging own work

### Known Limitations

1. **Winner Selection**: The contract requires the contest creator to manually set the winner after reviewing scores. This introduces a trust requirement.
   - **Mitigation**: Future versions could implement automatic winner determination based on highest average score

2. **Off-Chain Storage**: Submission content is stored off-chain (IPFS/Arweave), only URIs are on-chain
   - **Mitigation**: Use permanent storage solutions like Arweave for critical content

3. **Judge Incentivization**: No built-in rewards for judges, which may affect participation
   - **Mitigation**: Consider implementing judge reward pools in future versions

4. **Minimum Judge Enforcement**: The contract tracks minimum judge requirements but doesn't enforce them before winner selection
   - **Mitigation**: Contest creators should verify sufficient judging occurred

5. **Score Manipulation**: Without sybil resistance, judges could create multiple addresses
   - **Mitigation**: Implement reputation systems or stake requirements for judges

### Best Practices

- Always test thoroughly on devnet and testnet before mainnet deployment
- Use IPFS or Arweave for submission storage to ensure content permanence
- Set realistic deadlines accounting for block time variability
- Clearly communicate contest rules and judging criteria to participants
- Monitor judge participation to ensure minimum requirements are met
- Consider implementing dispute resolution mechanisms for edge cases

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with clear description

## License

This project is available for use under standard open-source principles. Please verify license terms before commercial deployment.

## Support

For questions, issues, or feature requests:
- Open an issue on GitHub
- Review existing documentation
- Check Clarity language documentation: https://docs.stacks.co/clarity

## Acknowledgments

Built with Clarity on the Stacks blockchain, leveraging Bitcoin's security for decentralized creative contests.
