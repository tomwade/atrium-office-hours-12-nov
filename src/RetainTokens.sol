// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import {BaseHook} from "v4-periphery/src/utils/BaseHook.sol";
import {IPoolManager} from "v4-core/interfaces/IPoolManager.sol";
import {Hooks} from "v4-core/libraries/Hooks.sol";

import {PoolKey} from "v4-core/types/PoolKey.sol";
import {SwapParams} from "v4-core/types/PoolOperation.sol";
import {BeforeSwapDelta, toBeforeSwapDelta} from "v4-core/types/BeforeSwapDelta.sol";


contract RetainTokens is BaseHook {

    // Constructor
    constructor(IPoolManager _manager) BaseHook(_manager) {}

    // BaseHook Functions
    function getHookPermissions()
        public
        pure
        override
        returns (Hooks.Permissions memory)
    {
        return
            Hooks.Permissions({
                beforeInitialize: false,
                afterInitialize: false,
                beforeAddLiquidity: false,
                afterAddLiquidity: false,
                beforeRemoveLiquidity: false,
                afterRemoveLiquidity: false,
                beforeSwap: true,
                afterSwap: false,
                beforeDonate: false,
                afterDonate: false,
                beforeSwapReturnDelta: true,
                afterSwapReturnDelta: false,
                afterAddLiquidityReturnDelta: false,
                afterRemoveLiquidityReturnDelta: false
            });
    }

    function _beforeSwap(address _sender, PoolKey calldata _key, SwapParams calldata _params, bytes calldata _hookData)
        internal
        override
        returns (bytes4 selector_, BeforeSwapDelta delta_, uint24 lpFee_)
    {
        // Set the correct selector
        selector_ = this.beforeSwap.selector;

        (bool takeTokens) = abi.decode(_hookData, (bool));
        if (takeTokens) {
            // Calculate the amount of tokens to hold from the user
            int128 amountToHold = int128(-_params.amountSpecified * 5 / 100);

            // Our return delta will capture 5% of the input token amount of the swap
            delta_ = toBeforeSwapDelta({
                deltaSpecified: amountToHold,
                deltaUnspecified: 0
            });

            // Take the tokens from the PoolManager
            poolManager.take(_key.currency0, address(this), uint256(uint128(amountToHold)));
        } else {
            delta_ = toBeforeSwapDelta({
                deltaSpecified: 0,
                deltaUnspecified: 0
            });
        }

        // We don't charge any LP fees
        lpFee_ = 0;
    }

}
