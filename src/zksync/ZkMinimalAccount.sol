// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {IAccount, ACCOUNT_VALIDATION_SUCCESS_MAGIC} from "@foundry-era-contracts/interfaces/IAccount.sol";
import {Transaction, MemoryTransactionHelper} from "@foundry-era-contracts/libraries/MemoryTransactionHelper.sol";
import {SystemContractsCaller} from "@foundry-era-contracts/libraries/SystemContractsCaller.sol";
import {
    NONCE_HOLDER_SYSTEM_CONTRACT,
    BOOTLOADER_FORMAL_ADDRESS,
    DEPLOYER_SYSTEM_CONTRACT
} from "@foundry-era-contracts/Constants.sol";
import {Utils} from "@foundry-era-contracts/libraries/Utils.sol";
import {INonceHolder} from "@foundry-era-contracts/interfaces/INonceHolder.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @author Michealking(@BuildsWithKing)
 * @title ZkMinimalAccount
 * @dev A minimal implementation of an account that can be used with the zksync era account abstraction standard.
 * This contract allows for executing calls and validating user operations.
 */
contract ZkMinimalAccount is IAccount, Ownable {
    using MemoryTransactionHelper for Transaction;

    // ============================================== Custom Errors ======================================
    /// @dev Thrown when this contract does not have enough funds to pay for the transaction.
    error ZKMinimalAccount__InsufficientFunds();

    /// @dev Thrown when the caller is not the bootloader.
    error ZKMinimalAccount__NotFromBootLoader();

    /// @dev Thrown when the execution of a call fails.
    error ZKMinimalAccount__ExecutionFailed();

    /// @dev Thrown when the caller is neither the bootloader nor the owner of the contract.
    error ZKMinimalAccount__NotFromBootLoaderOrOwner();

    /// @dev Thrown when the payment for the transaction fails.
    error ZKMinimalAccount__PaymentFailed();

    /// @dev Thrown when the validation of the transaction fails.
    error ZKMinimalAccount__ValidationFailed();

    // ============================================== Modifiers ============================================
    /// @dev Ensures that the caller is the bootloader.
    modifier onlyBootLoader() {
        if (msg.sender != BOOTLOADER_FORMAL_ADDRESS) {
            revert ZKMinimalAccount__NotFromBootLoader();
        }
        _;
    }

    /// @dev Ensures that the caller is either the bootloader or the owner of the contract.
    modifier onlyBootLoaderOrOwner() {
        if (msg.sender != owner() && msg.sender != BOOTLOADER_FORMAL_ADDRESS) {
            revert ZKMinimalAccount__NotFromBootLoaderOrOwner();
        }
        _;
    }

    // ============================================== Constructor ============================================
    /// @dev Initializes the contract and sets the owner.
    constructor() Ownable(msg.sender) {}

    // ============================================== Receive Function =======================================
    /// @dev Allows the contract to receive Ether.
    receive() external payable {}

    // ============================================== External Functions =====================================
    /**
     * @dev Validates a transaction before execution.
     * @param _transaction The transaction to validate.
     * @return magic The magic value indicating validation result.
     */
    function validateTransaction(
        bytes32,
        /*_txHash*/
        bytes32,
        /*_suggestedSignedHash*/
        Transaction memory _transaction
    )
        external
        payable
        onlyBootLoader
        returns (bytes4 magic)
    {
        magic = _validateTransaction(_transaction);
    }

    /**
     * @dev Executes a transaction.
     * @param _transaction The transaction to execute.
     */
    function executeTransaction(
        bytes32,
        /*_txHash*/
        bytes32,
        /*_suggestedSignedHash*/
        Transaction memory _transaction
    )
        external
        payable
        onlyBootLoaderOrOwner
    {
        _executeTransaction(_transaction);
    }

    /**
     * @dev Executes a transaction from an external caller.
     * @param _transaction The transaction to execute.
     */
    function executeTransactionFromOutside(Transaction memory _transaction) external payable {
        bytes4 magic = _validateTransaction(_transaction);
        if (magic != ACCOUNT_VALIDATION_SUCCESS_MAGIC) {
            revert ZKMinimalAccount__ValidationFailed();
        }
        _executeTransaction(_transaction);
    }

    /**
     * @dev Pays for a transaction.
     * @param _transaction The transaction to pay for.
     */
    function payForTransaction(
        bytes32,
        /*_txHash*/
        bytes32,
        /*_suggestedSignedHash*/
        Transaction memory _transaction
    )
        external
        payable
    {
        bool success = _transaction.payToTheBootloader();
        if (!success) {
            revert ZKMinimalAccount__PaymentFailed();
        }
    }

    /**
     * @dev Prepares the account for payment by the paymaster.
     * @param _transaction The transaction to prepare.
     */
    function prepareForPaymaster(
        bytes32,
        /*_txHash*/
        bytes32,
        /*_possibleSignedHash*/
        Transaction memory _transaction
    )
        external
        payable {}

    // ============================================== Internal Functions =====================================
    /**
     * @dev Validates a transaction.
     * @param _transaction The transaction to validate.
     * @return magic The magic value indicating the validation result.
     */
    function _validateTransaction(Transaction memory _transaction) internal returns (bytes4 magic) {
        // Call the nonce holder contract and increase the nonce.
        SystemContractsCaller.systemCallWithPropagatedRevert(
            uint32(gasleft()),
            address(NONCE_HOLDER_SYSTEM_CONTRACT),
            0,
            abi.encodeCall(INonceHolder.incrementMinNonceIfEquals, (_transaction.nonce))
        );

        // Check the fee to pay.
        uint256 totalRequiredBalance = _transaction.totalRequiredBalance();
        if (totalRequiredBalance > address(this).balance) {
            revert ZKMinimalAccount__InsufficientFunds();
        }

        // Check the signature.
        bytes32 txHash = _transaction.encodeHash();
        address signer = ECDSA.recover(txHash, _transaction.signature);
        bool isValidSigner = signer == owner();
        if (isValidSigner) {
            magic = ACCOUNT_VALIDATION_SUCCESS_MAGIC;
        } else {
            magic = bytes4(0);
        }
        return magic;
    }

    /**
     * @dev Executes a transaction.
     * @param _transaction The transaction to execute.
     */
    function _executeTransaction(Transaction memory _transaction) internal {
        // Converts the `to` field of the transaction to an address type using `address(uint160)`
        address target = address(uint160(_transaction.to));
        uint128 value = Utils.safeCastToU128(_transaction.value);
        bytes memory data = _transaction.data;

        // If the target is a deployer address, calculate the gas,
        // call the system contract and deploy the smart contract.
        if (target == address(DEPLOYER_SYSTEM_CONTRACT)) {
            uint32 gas = Utils.safeCastToU32(gasleft());
            SystemContractsCaller.systemCallWithPropagatedRevert(gas, target, value, data);
        } else {
            // Else execute the transaction.
            bool success;
            assembly {
                success := call(gas(), target, value, add(data, 0x20), mload(data), 0, 0)
            }

            if (!success) {
                revert ZKMinimalAccount__ExecutionFailed();
            }
        }
    }
}
