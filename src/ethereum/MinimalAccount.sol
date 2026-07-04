// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {IAccount} from "@account-abstraction/contracts/interfaces/IAccount.sol";
import {PackedUserOperation} from "@account-abstraction/contracts/interfaces/PackedUserOperation.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {SIG_VALIDATION_FAILED, SIG_VALIDATION_SUCCESS} from "@account-abstraction/contracts/core/Helpers.sol";
import {IEntryPoint} from "@account-abstraction/contracts/interfaces/IEntryPoint.sol";

/**
 * @author Michealking(@BuildsWithKing)
 * @title MinimalAccount
 * @dev A minimal implementation of an account that can be used with the ERC-4337 account abstraction standard.
 *      This contract allows for executing calls and validating user operations.
 */

contract MinimalAccount is IAccount, Ownable {
    // ==================================== Custom Errors ==================================
    /// @dev Thrown when the caller is not the entry point.
    error MinimalAccount__NotFromEntryPoint();

    /// @dev Thrown when the caller is neither the entry point nor the owner of the contract.
    error MinimalAccount__NotFromEntryPointOrOwner();

    /**
     * @dev Thrown when the execution of a call fails.
     * @param target The target address of the call.
     * @param value The value sent with the call.
     * @param returnData The data returned from the failed call.
     */
    error MinimalAccount__ExecuteFailed(address target, uint256 value, bytes returnData);

    // ==================================== State Variables ================================
    /// @dev Records the entry point's address.
    IEntryPoint private immutable i_entryPoint;

    // ==================================== Modifier =======================================
    /// @dev Ensures that the caller is the entry point.
    modifier requireCallerIsEntryPoint() {
        if (msg.sender != address(i_entryPoint)) {
            revert MinimalAccount__NotFromEntryPoint();
        }
        _;
    }

    /// @dev Ensures that the caller is either the entry point or the owner of the contract.
    modifier requireCallerIsEntryPointOrOwner() {
        if (msg.sender != address(i_entryPoint) && msg.sender != owner()) {
            revert MinimalAccount__NotFromEntryPointOrOwner();
        }
        _;
    }

    // ==================================== Constructor ====================================
    /**
     * @dev Initializes the contract with the entry point address and sets the owner.
     * @param entryPoint The address of the entry point contract.
     */
    constructor(address entryPoint) Ownable(msg.sender) {
        i_entryPoint = IEntryPoint(entryPoint);
    }

    // ==================================== Receive Function ================================
    /// @dev Accepts ETH transfers to the contract.
    receive() external payable {
        // Accept ETH transfers
    }

    // ==================================== External Write Functions =======================
    /**
     * @notice This function can only be called by the entry point or the owner of the contract.
     * @dev Executes a call to a target address with the specified value and function data.
     * @dev Reverts if the call fails.
     * @param target The target address to call.
     * @param value The value to send with the call.
     * @param functionData The function data to send with the call.
     */
    function execute(address target, uint256 value, bytes calldata functionData)
        external
        requireCallerIsEntryPointOrOwner
    {
        (bool success, bytes memory returnData) = target.call{value: value}(functionData);
        if (!success) {
            revert MinimalAccount__ExecuteFailed(target, value, returnData);
        }
    }

    /**
     * @dev Validates a user operation.
     * @dev The signature is valid if its from the contract owner.
     * @param userOp The user operation to validate.
     * @param userOpHash The hash of the user operation.
     * @param missingAccountFunds The amount of funds missing from the account.
     * @return validationData The validation data.
     */
    function validateUserOp(PackedUserOperation calldata userOp, bytes32 userOpHash, uint256 missingAccountFunds)
        external
        requireCallerIsEntryPoint
        returns (uint256 validationData)
    {
        validationData = _validateSignature(userOp, userOpHash);
        _payPrefund(missingAccountFunds);
    }

    // ==================================== Internal Write Functions =======================
    /**
     * @dev Pays the missing account funds to the entry point.
     * @param missingAccountFunds The amount of funds missing from the account.
     */
    function _payPrefund(uint256 missingAccountFunds) internal {
        if (missingAccountFunds != 0) {
            (bool success,) =
                payable(address(i_entryPoint)).call{value: missingAccountFunds, gas: type(uint256).max}("");
            (success);
        }
    }

    // ==================================== Internal Read Functions =========================
    /**
     * @dev Validates the signature of a user operation.
     * @dev The signature is valid if its from the contract owner.
     * @param userOp The user operation to validate.
     * @param userOpHash The hash of the user operation.
     * @return validationData The validation data.
     */
    function _validateSignature(PackedUserOperation calldata userOp, bytes32 userOpHash)
        internal
        view
        requireCallerIsEntryPoint
        returns (uint256 validationData)
    {
        bytes32 ethSignedMessageHash = MessageHashUtils.toEthSignedMessageHash(userOpHash);
        address signer = ECDSA.recover(ethSignedMessageHash, userOp.signature);
        if (signer != owner()) {
            return SIG_VALIDATION_FAILED;
        }
        return SIG_VALIDATION_SUCCESS;
    }

    // ==================================== External Read Functions ==================================
    /**
     * @dev Returns the entry point address.
     * @return The entry point address.
     */
    function getEntryPoint() external view returns (IEntryPoint) {
        return i_entryPoint;
    }
}
