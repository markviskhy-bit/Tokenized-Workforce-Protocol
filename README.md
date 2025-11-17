# Tokenized Workforce Protocol 💼

On-chain registry and tokenized incentives for a decentralized workforce.

## Contract overview 🔍

The core contract is `tokenized-workforce-protocol.clar` and provides:

- Worker registration and activation
- Project creation and deactivation
- Assignment acceptance and completion tracking
- Internal token balances used to reward completed work

## Data model 🧱

### Globals

- `admin: principal`
- `worker-count: uint`
- `project-count: uint`
- `min-stake: uint`
- `token-scale: uint`

### Maps

- `workers`:
  - key: `{ account: principal }`
  - value: `{ active, stake, reputation, joined-height }`
- `projects`:
  - key: `{ id: uint }`
  - value: `{ creator, title, description, reward, created-height, active }`
- `assignments`:
  - key: `{ id: uint, worker: principal }`
  - value: `{ accepted, completed, completion-height }`
- `balances`:
  - key: `{ owner: principal }`
  - value: `{ amount: uint }`

## Key functions 🚀

### Admin

- `set-admin (new-admin)`
- `set-min-stake (amount)`
- `set-token-scale (scale)`
- `get-params()`

### Workforce

- `register-worker()`
- `deactivate-worker()`
- `is-worker (account)`
- `get-worker (account)`

### Projects

- `create-project (title description reward)` → returns `project-id`
- `deactivate-project (project-id)`
- `get-project (project-id)`
- `is-project-active (project-id)`
- `get-project-reward (project-id)`

### Assignments and rewards

- `accept-assignment (project-id)`
- `complete-assignment (project-id)`
- `get-assignment (project-id worker)`
- `transfer-tokens (to amount)`
- `get-balance (owner)`

### Utility

- `get-admin()`
- `get-worker-count()`
- `get-project-count()`
- `get-current-height()`
- `get-current-time()`
- `get-config()`

## Running checks ✅

From the project root:

```bash path=null start=null
clarinet check
```

## Using Clarinet console 🧪

Start the console:

```bash path=null start=null
clarinet console
```

Example session:

```clarity path=null start=null
(contract-call? .tokenized-workforce-protocol register-worker)

(contract-call? .tokenized-workforce-protocol create-project "Design Logo" u"Design a new logo for our protocol" u100)

(define-constant pid u1)

(contract-call? .tokenized-workforce-protocol accept-assignment pid)
(contract-call? .tokenized-workforce-protocol complete-assignment pid)
(contract-call? .tokenized-workforce-protocol get-balance tx-sender)
```

## Deployment 🌐

1. Build and test locally with Clarinet.
2. Deploy the contract to your target Stacks network.
3. Connect your workforce dApp or UI to this contract to manage workers, projects, and tokenized rewards.
