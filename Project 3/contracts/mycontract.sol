// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

import "hardhat/console.sol";

contract Splitwise {
    //users
    address[] private users;

    //creditor list of a given debtor
    mapping(address => address[]) private neighbors; //neighbors = creditors

    //check if user is activated
    mapping(address => bool) private userCheck;

    //get total owe of an user
    mapping(address => uint) private totalUserOwed;

    //last time being active of an user
    mapping(address => uint) private lastActive;

    //who owes who how much
    mapping(address => mapping(address => uint)) private owes;

    //==========================================================

    //get address of the user
    function getAddress() public view returns(address){
    return msg.sender;
    }

    //get list of users
    function getUsers() public view returns(address[] memory) {
        return users;
    }

    //get total money owed of a given user
    function getTotalOwed(address _user) public view returns(uint) {
        return totalUserOwed[_user];
    }

    //get last active time of an user
    function getLastActive(address _user) public view returns(uint) {
        return lastActive[_user];

    }
    //get list of user's creditor
    function getNeighbors(address _user) public view returns(address[] memory) {
        return neighbors[_user];
    }

    //remove neighbor from user's neighbor list
    function removeNeighbor(address _user, address _neighbor) private {
        uint id;
        for(uint i = 0; i < neighbors[_user].length; i++) {
            if(neighbors[_user][i] == _neighbor) {
                id = i;
                break;
            }
        }
        if(id < neighbors[_user].length - 1) {
            for(uint i = id; i < neighbors[_user].length - 1; i++) {
            neighbors[_user][i] = neighbors[_user][i+1];
            }
        }
        neighbors[_user].pop();
    }

    //find out who owes whom how much
    function lookup(address _debtor, address _creditor) public view returns(uint) {
        return owes[_debtor][_creditor];
    }
    
    //add_IOU, adjust if there is cycle
    function add_IOU(address _creditor, uint _amount, address[] calldata path, bool check) public {
        require(_creditor != msg.sender, "You cannot owe yourself!");
        require(_amount > 0, "Must owe real money!");
        address _debtor = msg.sender;
        if(!userCheck[_debtor]) {
            userCheck[_debtor] = true;
            users.push(_debtor);
        }
        if(!userCheck[_creditor]) {
            userCheck[_creditor] = true;
            users.push(_creditor);
        }
        if(owes[_debtor][_creditor] == 0) neighbors[_debtor].push(_creditor);
        owes[_debtor][_creditor] += _amount;
        totalUserOwed[_debtor] += _amount;
        lastActive[_debtor] = block.timestamp;
        lastActive[_creditor] = block.timestamp;
        
        if (check) {
            uint min = _amount;
            for(uint i = 0; i < path.length - 1; i++) {
                if(min > owes[path[i]][path[i+1]]) min = owes[path[i]][path[i+1]];
            }
            for(uint i = 0; i < path.length - 1; i++) {
                owes[path[i]][path[i+1]] -= min;
                totalUserOwed[path[i]] -= min;
                if (owes[path[i]][path[i+1]] == 0) {
                    removeNeighbor(path[i], path[i+1]);
                }
            }
        }
    }
}
