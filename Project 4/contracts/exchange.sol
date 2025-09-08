// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;


import './token.sol';
import "hardhat/console.sol";


contract TokenExchange is Ownable {
    string public exchange_name = 'YUH';

    // TODO: paste token contract address here
    // e.g. tokenAddr = 0x5FbDB2315678afecb367f032d93F642f64180aa3
    address tokenAddr = 0x5FbDB2315678afecb367f032d93F642f64180aa3; // TODO: paste token contract address here
    Token public token = Token(tokenAddr);

    // Liquidity pool for the exchange
    uint private token_reserves = 0;
    uint private eth_reserves = 0; //in WEI

    // Fee Pools
    uint private token_fee_reserves = 0;
    uint private eth_fee_reserves = 0;

    // Liquidity pool shares
    mapping(address => uint) private lps;

    // For Extra Credit only: to loop through the keys of the lps mapping
    address[] private lp_providers;      

    // Total Pool Shares
    uint private total_shares = 0;

    // liquidity rewards
    uint private swap_fee_numerator = 3;                
    uint private swap_fee_denominator = 100;

    // Constant: x * y = k
    uint private k;

    uint private multiplier = 10**5;

    constructor() {}
    

    // Function createPool: Initializes a liquidity pool between your Token and ETH.
    // ETH will be sent to pool in this transaction as msg.value
    // amountTokens specifies the amount of tokens to transfer from the liquidity provider.
    // Sets up the initial exchange rate for the pool by setting amount of token and amount of ETH.
    function createPool(uint amountTokens)
        external
        payable
        onlyOwner
    {
        // This function is already implemented for you; no changes needed.

        // require pool does not yet exist:
        require (token_reserves == 0, "Token reserves was not 0");
        require (eth_reserves == 0, "ETH reserves was not 0.");

        // require nonzero values were sent
        require (msg.value > 0, "Need eth to create pool.");
        uint tokenSupply = token.balanceOf(msg.sender);
        require(amountTokens <= tokenSupply, "Not have enough tokens to create the pool");
        require (amountTokens > 0, "Need tokens to create pool.");

        token.transferFrom(msg.sender, address(this), amountTokens);
        token_reserves = token.balanceOf(address(this));
        eth_reserves = msg.value;
        k = token_reserves * eth_reserves;

        // Pool shares set to a large value to minimize round-off errors
        total_shares = 10**5;
        // Pool creator has some low amount of shares to allow autograder to run
        lps[msg.sender] = 100;
    }

    // For use for ExtraCredit ONLY
    // Function removeLP: removes a liquidity provider from the list.
    // This function also removes the gap left over from simply running "delete".
    function removeLP(uint index) private {
        require(index < lp_providers.length, "specified index is larger than the number of lps");
        lp_providers[index] = lp_providers[lp_providers.length - 1];
        lp_providers.pop();
    }

    // Function getSwapFee: Returns the current swap fee ratio to the client.
    function getSwapFee() public view returns (uint, uint) {
        return (swap_fee_numerator, swap_fee_denominator);
    }

    // Function getReserves
    function getReserves() public view returns (uint, uint) {
        return (eth_reserves, token_reserves);
    }

    // ============================================================
    //                    FUNCTIONS TO IMPLEMENT
    // ============================================================
    
    /* ========================= Liquidity Provider Functions =========================  */ 

    // Function addLiquidity: Adds liquidity given a supply of ETH (sent to the contract as msg.value).
    // You can change the inputs, or the scope of your function, as needed.
    function addLiquidity(uint max_exchange_rate, uint min_exchange_rate) 
        external 
        payable
    {
       /******* TODO: Implement this function *******/
        uint eth_amount = msg.value;
        uint token_amount = (eth_amount * token_reserves) / eth_reserves;
        require(eth_amount > 0, "Must send some ETH");
        require(msg.sender.balance >= eth_amount, "Not enough ETH");
        require(token.balanceOf(msg.sender) >= token_amount, "Not enough tokens");

        //rate = (eth/token) * multiplier = (wei/(token * 10**18)) * multiplier
        //=> wei * multiplier = rate * token * 10**18
        //=> min_rate * token_amount * 10**18 <= eth_amount * multiplier <= max_rate * token_amount * 10**18

        require(min_exchange_rate * (token_reserves + token_amount) * 10**18 <= (eth_reserves + eth_amount) * multiplier,"Rate too low");
        require((eth_reserves + eth_amount) * multiplier <= max_exchange_rate * (token_reserves + token_amount) * 10**18,"Rate too high");

        uint share = (eth_amount * total_shares) / eth_reserves;
        total_shares += share;  
        lps[msg.sender] += share;
        eth_reserves += eth_amount;

        token.transferFrom(msg.sender, address(this), token_amount);

        token_reserves += token_amount;     

        k = token_reserves * eth_reserves;

        for(uint i = 0; i < lp_providers.length; i++) {
            if (lp_providers[i] == msg.sender) {
                break;
            }
            if (i == lp_providers.length - 1) {
                lp_providers.push(msg.sender);
            }
        }

    }


    // Function removeLiquidity: Removes liquidity given the desired amount of ETH to remove.
    // You can change the inputs, or the scope of your function, as needed.
    function removeLiquidity(uint amountETH, uint max_exchange_rate, uint min_exchange_rate)
        public 
        payable
    {
        /******* TODO: Implement this function *******/
        require(lps[msg.sender] > 0, "Not a liquidity provider");
        require(amountETH > 0, "Must request some ETH");    
        require(amountETH < eth_reserves, "Not enough ETH in reserves");
        uint token_amount = (amountETH * token_reserves) / eth_reserves;
        require(token_amount < token_reserves, "Not enough tokens in reserves");

        require(min_exchange_rate * (token_reserves - token_amount) * 10**18 <= (eth_reserves - amountETH) * multiplier &&
                (eth_reserves - amountETH) * multiplier <= max_exchange_rate * (token_reserves - token_amount) * 10**18,
                "Invalid exchange rate");

        uint share = (amountETH * total_shares) / eth_reserves;

        require(share <= lps[msg.sender], "Not enough shares");
        total_shares -= share;
        lps[msg.sender] -= share;
        if(lps[msg.sender] == 0) {
            for(uint i = 0; i < lp_providers.length; i++) {
                if (lp_providers[i] == msg.sender) {
                    removeLP(i);
                    break;
                }
            }
        }

        eth_reserves -= amountETH;
        token_reserves -= token_amount;
        k = token_reserves * eth_reserves;

        uint token_reward = (lps[msg.sender] * token_fee_reserves) / total_shares;
        uint eth_reward = (lps[msg.sender] * eth_fee_reserves) / total_shares;
        token_fee_reserves -= token_reward;
        eth_fee_reserves -= eth_reward;
        amountETH += eth_reward;
        token_amount += token_reward;

        token.transfer(msg.sender, token_amount);
        payable(msg.sender).transfer(amountETH);

    }
    // Function removeAllLiquidity: Removes all liquidity that msg.sender is entitled to withdraw
    // You can change the inputs, or the scope of your function, as needed.
    function removeAllLiquidity(uint min_exchange_rate, uint max_exchange_rate)
        external
        payable
    {
        /******* TODO: Implement this function *******/
        require(lps[msg.sender] > 0, "Not a liquidity provider");
        uint amountETH = (lps[msg.sender] * eth_reserves) / total_shares;
        removeLiquidity(amountETH, max_exchange_rate, min_exchange_rate);
    }
    /***  Define additional functions for liquidity fees here as needed ***/


    /* ========================= Swap Functions =========================  */ 

    // Function swapTokensForETH: Swaps your token with ETH
    // You can change the inputs, or the scope of your function, as needed.
    function swapTokensForETH(uint amountTokens, uint max_exchange_rate)
        external 
        payable
    {
        /******* TODO: Implement this function *******/
        require(amountTokens > 0, "Amount of tokens to swap must be positive");
        require(amountTokens < token.balanceOf(msg.sender), "Not enough tokens to swap");
        uint eth_amount = (amountTokens * eth_reserves) / (token_reserves + amountTokens);
        require(eth_amount < eth_reserves, "Not enough ETH to swap");

        require((eth_reserves - eth_amount) * multiplier <= max_exchange_rate * (token_reserves + amountTokens) * 10**18,
                "Slippage limit exceeded"
        );
        uint fee = (eth_amount * swap_fee_numerator) / swap_fee_denominator;
        eth_fee_reserves += fee;
        eth_reserves -= eth_amount;
        token_reserves += amountTokens;
        eth_amount -= fee;

        token.transferFrom(msg.sender, address(this), amountTokens);
        payable(msg.sender).transfer(eth_amount);
    }



    // Function swapETHForTokens: Swaps ETH for your tokens
    // ETH is sent to contract as msg.value
    // You can change the inputs, or the scope of your function, as needed.
    function swapETHForTokens(uint max_exchange_rate)
        external
        payable 
    {
        /******* TODO: Implement this function *******/
        uint eth_amount = msg.value;
        require(eth_amount > 0, "Amount of ETH to swap must be positive"); 
        require(eth_amount <= msg.sender.balance, "Not enough ETH to swap");
        uint token_amount = (eth_amount * token_reserves) / (eth_reserves + eth_amount);

        require(token_amount < token_reserves, "Not enough tokens to swap");

        require((eth_reserves + eth_amount) * multiplier <= max_exchange_rate * (token_reserves - token_amount)  * 10**18,
                "Slippage limit exceeded"
        );

        uint fee = (token_amount * swap_fee_numerator) / swap_fee_denominator;
        token_fee_reserves += fee;
        eth_reserves += eth_amount;
        token_reserves -= token_amount;
        token_amount -= fee;

        token.transfer(msg.sender, token_amount);
    }
}