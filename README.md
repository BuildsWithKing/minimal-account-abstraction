# Account Abstraction

A Foundry project that implements minimal smart contract accounts for two account abstraction models:

- **Ethereum / EVM**: an ERC-4337-style account that validates `PackedUserOperation` signatures through an `EntryPoint`.
- **zkSync Era**: a native zkSync account that validates and executes transactions through the Era bootloader flow.

The repository is intentionally small and educational. It focuses on the core mechanics of account validation, owner-authorized execution, prefunding, and transaction forwarding without adding production wallet features such as recovery modules, batching, session keys, paymaster policy, or upgradeability.

## Contents

- [Account Abstraction](#account-abstraction)
  - [Contents](#contents)
  - [Architecture](#architecture)
    - [Ethereum Account](#ethereum-account)
    - [zkSync Account](#zksync-account)
  - [Contracts](#contracts)
  - [Scripts](#scripts)
  - [Getting Started](#getting-started)
    - [Requirements](#requirements)
    - [Install](#install)
  - [Build and Test](#build-and-test)
  - [Local Development](#local-development)
  - [Deployment and User Operations](#deployment-and-user-operations)
    - [Deploy the EVM Account](#deploy-the-evm-account)
    - [Send a User Operation](#send-a-user-operation)
    - [zkSync Commands](#zksync-commands)
  - [Project Structure](#project-structure)
  - [Tests](#tests)
  - [Security Notes](#security-notes)
  - [License](#license)

## Architecture

### Ethereum Account

`MinimalAccount` is a lightweight ERC-4337 account implementation.

It supports:

- Owner-controlled execution through `execute`.
- EntryPoint-controlled execution for validated user operations.
- ECDSA signature validation against the account owner.
- Prefunding of missing EntryPoint funds during validation.
- Direct ETH receives so the account can pay for execution.

The account trusts a configured `IEntryPoint` and only allows `validateUserOp` to be called by that EntryPoint.

### zkSync Account

`ZkMinimalAccount` implements zkSync Era's native `IAccount` interface.

It supports:

- Transaction validation through the bootloader.
- Owner-controlled execution.
- Execution from outside the bootloader when the transaction signature is valid.
- Nonce handling through zkSync's nonce holder system contract.
- Fee payment through `payToTheBootloader`.
- System-contract-aware execution for deployments.

The zkSync account validates signatures against the owner and returns `ACCOUNT_VALIDATION_SUCCESS_MAGIC` when validation succeeds.

## Contracts

| Contract | Description |
| --- | --- |
| `src/ethereum/MinimalAccount.sol` | Minimal ERC-4337 account controlled by an owner and an EntryPoint. |
| `src/zksync/ZkMinimalAccount.sol` | Minimal zkSync Era native account controlled by an owner and the bootloader. |

## Scripts

| Script | Description |
| --- | --- |
| `script/DeployMinimalAccount.s.sol` | Deploys the EVM `MinimalAccount` and transfers ownership to the configured account. |
| `script/HelperConfig.s.sol` | Provides network-specific EntryPoint and account configuration. Local Anvil deployments create a fresh EntryPoint. |
| `script/SendPackedUserOp.s.sol` | Builds, signs, and sends a `PackedUserOperation` through the configured EntryPoint. |

## Getting Started

### Requirements

- [Foundry](https://book.getfoundry.sh/)
- Git submodules enabled for dependencies
- Node.js / Yarn only for the zkSync helper commands that use `yarn` or `npx`
- `foundryup-zksync` for zkSync build and test flows

### Install

```bash
git clone https://github.com/BuildsWithKing/minimal-account-abstraction
cd minimal-account-abstraction
forge install
```

If you prefer the provided dependency pins, use:

```bash
make install
```

The project uses:

- `forge-std`
- OpenZeppelin Contracts
- `eth-infinitism/account-abstraction`
- `foundry-era-contracts`
- `foundry-devops`

## Build and Test

Build the EVM contracts:

```bash
make build
```

Run the EVM test suite:

```bash
make test
```

Run formatting:

```bash
make format
```

Build with zkSync tooling:

```bash
make zkbuild
```

Run zkSync tests:

```bash
make zktest
```

The GitHub Actions workflow runs:

```bash
forge fmt --check
forge build --sizes
forge test -vvv
```

## Local Development

Start a local EVM chain:

```bash
make anvil
```

The local config deploys a fresh EntryPoint when running against chain id `31337`.

Start a local zkSync development node:

```bash
make zkanvil
```

## Deployment and User Operations

### Deploy the EVM Account

The Makefile includes a deployment command:

```bash
make deployEth
```

This expects environment variables and Foundry account configuration used by the command, including:

- `SMALL_MONEY_SENDER`
- a Foundry keystore account named `smallmoney`
- an RPC alias named `arbitrum`
- `ETHERSCAN_API_KEY` when verification is enabled

### Send a User Operation

After deploying `MinimalAccount`, send a packed user operation with:

```bash
make sendUserOp
```

`SendPackedUserOp` currently builds a user operation that calls `approve(address,uint256)` on the configured token through the account's `execute` function.

### zkSync Commands

The Makefile includes zkSync-oriented helpers:

```bash
make zkdeploy
make sendTx
```

These commands delegate to Yarn scripts, so ensure the corresponding package scripts exist before using them.

## Project Structure

```text
.
|-- src
|   |-- ethereum
|   |   `-- MinimalAccount.sol
|   `-- zksync
|       `-- ZkMinimalAccount.sol
|-- script
|   |-- DeployMinimalAccount.s.sol
|   |-- HelperConfig.s.sol
|   `-- SendPackedUserOp.s.sol
|-- test
|   |-- ethereum
|   |   `-- MinimalAccountTest.t.sol
|   `-- zksync
|       `-- ZkMinimalAccountTest.t.sol
|-- foundry.toml
`-- Makefile
```

## Tests

The EVM tests cover:

- Owner execution.
- Rejection of unauthorized execution.
- Signed user operation recovery.
- EntryPoint validation.
- EntryPoint execution through `handleOps`.

The zkSync tests cover:

- Owner execution.
- Bootloader transaction validation.
- External execution with a valid signed transaction.

## Security Notes

This code is a minimal learning implementation and has not been audited.

Before using similar logic in production, consider:

- Strong replay protection and nonce handling for all target networks.
- More complete gas accounting and prefund behavior.
- Signature scheme flexibility, including EIP-1271 or modular validation.
- Recovery flows and owner rotation safety.
- Paymaster restrictions and validation policy.
- Extensive fuzzing, invariant testing, and external review.

## License

MIT
