// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import {Test, console} from "forge-std/Test.sol";
import {MyGovernor} from "../src/MyGovernor.sol";
import {GovToken} from "../src/GovToken.sol";
import {TimeLock} from "../src/TimeLock.sol";
import {Box} from "../src/Box.sol";

/**
 * This test simulates the full lifecycle of a DAO proposal using Governor + Timelock pattern.
 *
 * Components:
 * - GovToken: ERC20 governance token. Holders can delegate voting power to themselves or others.
 * - MyGovernor: The core governance contract. Handles proposals, voting, quorum rules, and communicates with the Timelock.
 * - TimeLock: Acts as the on-chain "executor". It owns the target contracts (e.g., Box) and only executes actions that have passed through governance and survived the minimum delay.
 * - Box: A simple contract whose ownership is transferred to the Timelock. It represents the controlled resource that governance decides over.
 *
 * Ownership structure:
 * - Box is owned by the Timelock → only the Timelock can call Box.store().
 * - Timelock is "controlled" by the Governor, because:
 *     - Governor is granted the PROPOSER_ROLE in the Timelock (so it can schedule/queue proposals).
 *     - Anyone (address(0)) can be an executor (so execution is not restricted once a proposal is queued).
 *     - The original admin role is revoked from the deployer to avoid centralization.
 *
 * Governance flow (happy path):
 * 1. A token holder with delegated voting power (USER) creates a proposal in Governor.
 * 2. Proposal enters Pending state, then becomes Active after VOTING_DELAY.
 * 3. Token holders vote (Against / For / Abstain) during the VOTING_PERIOD.
 * 4. If quorum is met and the proposal passes, it moves to the Succeeded state.
 * 5. Governor queues the proposal in the Timelock, enforcing MIN_DELAY before execution.
 * 6. After the delay, the proposal can be executed by calling Timelock via Governor.
 * 7. The Timelock executes the call (e.g., Box.store(7)), completing the governance action.
 *
 * In summary:
 * - GovToken = who has power
 * - Governor = how power is expressed (rules, proposals, votes)
 * - Timelock = when power can be exercised (delayed execution)
 * - Box = what power controls (the governed contract)
 */
contract MyGovernorTest is Test {
    GovToken govToken;
    TimeLock timeLock;
    MyGovernor governor;
    Box box;

    // Governance parameters
    uint256 public constant MIN_DELAY = 3600; // Minimum time before execution
    uint256 public constant QUORUM_PERCENTAGE = 4; // 4% quorum requirement
    uint256 public constant VOTING_PERIOD = 50400; // Voting lasts ~1 week
    uint256 public constant VOTING_DELAY = 1; // Delay before proposal becomes active

    address[] proposers;
    address[] executors;

    uint256[] values;
    bytes[] calldatas;
    address[] targets;

    // Human-readable states for Governor's ProposalState enum
    string[] proposalStates = [
        "Pending",
        "Active",
        "Canceled",
        "Defeated",
        "Succeeded",
        "Queued",
        "Expired",
        "Executed"
    ];

    address public USER = makeAddr("user");
    uint256 public constant INITIAL_SUPPLY = 100 ether;

    function setUp() public {
        // Deploy governance token and delegate voting power to USER by minting some token for them
        govToken = new GovToken();
        govToken.mint(USER, INITIAL_SUPPLY);

        vm.startPrank(USER);
        govToken.delegate(USER);

        // Deploy timelock and governor
        timeLock = new TimeLock(MIN_DELAY, proposers, executors);
        governor = new MyGovernor(govToken, timeLock);

        // Grant governor proposer role in the timelock
        // Allow anyone (address(0)) to be executor
        // Revoke admin role from deployer (decentralization)
        bytes32 proposerRole = timeLock.PROPOSER_ROLE();
        bytes32 executorRole = timeLock.EXECUTOR_ROLE();
        bytes32 adminRole = timeLock.DEFAULT_ADMIN_ROLE();
        timeLock.grantRole(proposerRole, address(governor));
        timeLock.grantRole(executorRole, address(0));
        timeLock.revokeRole(adminRole, USER);
        vm.stopPrank();

        // Deploy Box and transfer ownership to timelock
        // => only governance can update the Box value
        box = new Box();
        box.transferOwnership(address(timeLock));
    }

    // Ensure direct interaction is blocked (Box only accepts calls via governance)
    function testCantUpdateBoxWithoutGovernance() public {
        vm.expectRevert();
        box.store(1);
    }

    // Full governance flow: propose → vote → queue → execute
    function testGovernanceUpdatesBox() public {
        uint256 numberToStore = 7;
        string memory description = "store 7 number in the box";

        // Encode function call to be executed by Box
        bytes memory encodedFunctonCall = abi.encodeWithSignature(
            "store(uint256)",
            numberToStore
        );

        values.push(0);
        calldatas.push(encodedFunctonCall);
        targets.push(address(box));

        // 1. Propose
        uint256 proposalId = governor.propose(
            targets,
            values,
            calldatas,
            description
        );

        console.log(
            "Proposal State: ",
            proposalStates[uint256(governor.state(proposalId))]
        );
        assertEq(uint256(governor.state(proposalId)), 0); // Pending

        // Fast-forward in time and blocks until voting starts
        vm.warp(block.timestamp + VOTING_DELAY + 1);
        vm.roll(block.number + VOTING_DELAY + 1);

        console.log(
            "Proposal State: ",
            proposalStates[uint256(governor.state(proposalId))]
        );
        assertEq(uint256(governor.state(proposalId)), 1); // Active

        // 2. Vote
        // 0 = Against, 1 = For, 2 = Abstain
        string memory reason = "7 is my fav number";
        uint8 voteWay = 1; // For
        vm.prank(USER);
        governor.castVoteWithReason(proposalId, voteWay, reason);

        // Fast-forward until voting ends
        vm.warp(block.timestamp + VOTING_PERIOD + 1);
        vm.roll(block.number + VOTING_PERIOD + 1);

        console.log(
            "Proposal State: ",
            proposalStates[uint256(governor.state(proposalId))]
        );
        assertEq(uint256(governor.state(proposalId)), 4); // Succeeded

        // 3. Queue proposal in timelock
        bytes32 descriptionHash = keccak256(abi.encodePacked(description));
        governor.queue(targets, values, calldatas, descriptionHash);

        // Fast-forward beyond timelock delay
        vm.roll(block.number + MIN_DELAY + 1);
        vm.warp(block.timestamp + MIN_DELAY + 1);

        console.log(
            "Proposal State: ",
            proposalStates[uint256(governor.state(proposalId))]
        ); // Queued
        assertEq(uint256(governor.state(proposalId)), 5);

        // 4. Execute
        governor.execute(targets, values, calldatas, descriptionHash);

        console.log(
            "Proposal State: ",
            proposalStates[uint256(governor.state(proposalId))]
        );
        assertEq(uint256(governor.state(proposalId)), 7); // Executed

        // Verify Box was updated through governance
        uint256 endingNumber = box.retrieve();
        console.log("Number: ", endingNumber);
        assert(endingNumber == numberToStore);
    }
}
