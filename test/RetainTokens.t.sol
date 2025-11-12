// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

// Foundry libraries
import {Test} from "forge-std/Test.sol";

import {Deployers} from "@uniswap/v4-core/test/utils/Deployers.sol";
import {PoolSwapTest} from "v4-core/test/PoolSwapTest.sol";
import {MockERC20} from "solmate/src/test/utils/mocks/MockERC20.sol";
import {SwapParams, ModifyLiquidityParams} from "v4-core/types/PoolOperation.sol";

import {PoolManager} from "v4-core/PoolManager.sol";
import {IPoolManager} from "v4-core/interfaces/IPoolManager.sol";
import {SwapParams, ModifyLiquidityParams} from "v4-core/types/PoolOperation.sol";

import {PoolId, PoolIdLibrary} from "v4-core/types/PoolId.sol";
import {Currency, CurrencyLibrary} from "v4-core/types/Currency.sol";
import {StateLibrary} from "v4-core/libraries/StateLibrary.sol";
import {PoolKey} from "v4-core/types/PoolKey.sol";

import {Hooks} from "v4-core/libraries/Hooks.sol";
import {TickMath} from "v4-core/libraries/TickMath.sol";

import {ERC1155Holder} from "@openzeppelin/contracts/token/ERC1155/utils/ERC1155Holder.sol";

import {RetainTokens} from "../src/RetainTokens.sol";

contract RetainTokensTest is Test, Deployers, ERC1155Holder {

    // Use the libraries
    using StateLibrary for IPoolManager;

    RetainTokens hook;

    function setUp() public {
        // Deploy v4 core contracts
        deployFreshManagerAndRouters();

        // Deploy two test tokens
        deployMintAndApprove2Currencies();

        // Deploy our hook
        uint160 flags = uint160(
            Hooks.BEFORE_SWAP_FLAG | Hooks.BEFORE_SWAP_RETURNS_DELTA_FLAG
        );
        address hookAddress = address(flags);
        deployCodeTo(
            "RetainTokens.sol",
            abi.encode(manager),
            hookAddress
        );
        hook = RetainTokens(hookAddress);

        // Approve our hook address to spend these tokens as well
        MockERC20(Currency.unwrap(currency0)).approve(
            address(hook),
            type(uint256).max
        );
        MockERC20(Currency.unwrap(currency1)).approve(
            address(hook),
            type(uint256).max
        );

        // Initialize a pool with these two tokens
        (key, ) = initPool(currency0, currency1, hook, 3000, SQRT_PRICE_1_1);

        // Add initial liquidity to the pool
        modifyLiquidityRouter.modifyLiquidity(
            key,
            ModifyLiquidityParams({
                tickLower: TickMath.minUsableTick(60),
                tickUpper: TickMath.maxUsableTick(60),
                liquidityDelta: 10 ether,
                salt: bytes32(0)
            }),
            ZERO_BYTES
        );
    }

    function test_CanSwapWithTokensRetained(bool _takeTokens) public {
        deal(Currency.unwrap(currency0), address(this), 5 ether);
        deal(Currency.unwrap(currency1), address(this), 5 ether);

        SwapParams memory params = SwapParams({
            zeroForOne: true,
            amountSpecified: -1 ether,
            sqrtPriceLimitX96: TickMath.MIN_SQRT_PRICE + 1
        });

        PoolSwapTest.TestSettings memory testSettings = PoolSwapTest.TestSettings({takeClaims: false, settleUsingBurn: false});

        swapRouter.swap(key, params, testSettings, abi.encode(_takeTokens));

        // Check that the hook has retained 5% of the input token amount
        if (_takeTokens) {
            assertEq(currency0.balanceOf(address(hook)), 0.05 ether);
            assertEq(currency1.balanceOf(address(hook)), 0);

            assertEq(currency0.balanceOf(address(this)), 4 ether);
            assertEq(currency1.balanceOf(address(this)), 5_865202358604751008);
        } else {
            assertEq(currency0.balanceOf(address(hook)), 0);
            assertEq(currency1.balanceOf(address(hook)), 0);

            assertEq(currency0.balanceOf(address(this)), 4 ether);
            assertEq(currency1.balanceOf(address(this)), 5_906610893880149131);
        }
    }

}
