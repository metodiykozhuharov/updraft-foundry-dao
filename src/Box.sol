// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title Box
 * @notice Simple storage contract used as a governance-controlled target.
 * @dev The TimeLock is expected to own this contract; Box.store can be called only by the owner.
 */
contract Box is Ownable {
    uint256 private s_number;

    event Box__NumberChanged(uint256 number);

    constructor() Ownable(msg.sender) {}

    function store(uint256 _newNumber) public onlyOwner {
        s_number = _newNumber;
        emit Box__NumberChanged(_newNumber);
    }

    function retrieve() public view returns (uint256) {
        return s_number;
    }
}
