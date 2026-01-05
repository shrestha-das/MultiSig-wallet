// SPDX-License-Identifier: MIT
pragma solidity ^0.8.31;

contract MultiSigWallet {
    // events
    event Deposit(address indexed sender, uint amount); // Deposit some amount
    event Submit(uint indexed txId); // Submit a transaction to execute
    event Approve(address indexed owner, uint indexed txId); // Owners of the Wallet might Approve
    event Revoke(address indexed owner, uint indexed txId);  // Owner might revoke the tx
    event Execute(uint indexed txId); // If approved, then tx will be executed

    struct Transaction{
        address to; // address to send the amount
        uint value; // value(amount) to send
        bytes data; // data to send along with the tx
        bool executed; // to check if the tx is executed or not
    }

    address[] public owners; // array of owners
    mapping(address => bool) public isOwner;
    uint public requiredApproval; 

    Transaction[] public transactions; // array of (struct)transactions
    mapping(uint => mapping(address => bool)) public approved;

    modifier onlyOwner() {
        require(isOwner[msg.sender], "Not Owner!!!");
        _;
    }

    modifier txExists(uint _txId) {
        require(_txId < transactions.length, "txId does not exist!");
        _;
    }

    modifier notApproved(uint _txId) {
        require(!approved[_txId][msg.sender], "tx already approved");
        _;
    }

    modifier notExecuted(uint _txId) {
        require(!transactions[_txId].executed, "tx already executed");
        _;
    }

    constructor(address[] memory _owners, uint _requiredApproval) {
        require(_owners.length > 0, "Owner Required!");
        require(_requiredApproval > 0 && _requiredApproval <= _owners.length, "Invalid Required Approval");

        for(uint i=0; i < _owners.length; i++) {
            address owner = _owners[i];
            require(owner != address(0), "Invalid Owner Address");
            require(!isOwner[owner], "Not a unique owner!");

            isOwner[owner] = true;
            owners.push(owner);
        }
        requiredApproval = _requiredApproval;
    }

    receive() external payable { 
        emit Deposit(msg.sender, msg.value);
    }

    function submit(address _to, uint _value, bytes calldata _data) external onlyOwner {
        transactions.push(Transaction({
            to : _to,
            value : _value,
            data : _data,
            executed : false
        }));
        emit Submit(transactions.length - 1);
    }

    function approve(uint _txId) 
    external 
    onlyOwner 
    txExists(_txId) 
    notApproved(_txId) 
    notExecuted(_txId) {
        approved[_txId][msg.sender] = true;
        emit Approve(msg.sender, _txId);
    }

    function _getApprovalCount(uint _txId) private view returns (uint count) {
        for(uint i = 0; i < owners.length; i++) {
            if(approved[_txId][owners[i]]) {
                count++;
            }
        }
    }

    function execute(uint _txId) external txExists(_txId) notExecuted(_txId) {
        require(_getApprovalCount(_txId) >= requiredApproval, "approvals < required");
        Transaction storage transaction = transactions[_txId];

        transaction.executed = true;

        (bool success, ) = transaction.to.call{value: transaction.value}(transaction.data);
        require(success, "tx failed!");
           
        emit Execute(_txId);
    }

    function revoke(uint _txId) 
    external 
    onlyOwner 
    txExists(_txId)
    notExecuted(_txId) {
        require(approved[_txId][msg.sender], "Tx Not Aprroved");
        approved[_txId][msg.sender] = false;
        
        emit Revoke(msg.sender, _txId);
    }
}