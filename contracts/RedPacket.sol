// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

contract RedPacket {
    struct Packet {
        address creator;
        uint256 totalAmount;
        uint256 remainingAmount;
        uint256 count;
        uint256 remainingCount;
        string message;
        bool isRandom;
        mapping(address => bool) claimed;
        address[] claimers;
        uint256[] amounts;
        uint256 createdAt;
        bool active;
    }
    
    mapping(uint256 => Packet) public packets;
    uint256 public nextPacketId;
    
    event RedPacketCreated(
        uint256 indexed packetId,
        address indexed creator,
        uint256 totalAmount,
        uint256 count,
        string message
    );
    
    event RedPacketClaimed(
        uint256 indexed packetId,
        address indexed claimer,
        uint256 amount
    );
    
    event RedPacketExpired(uint256 indexed packetId);
    
    function createRedPacket(
        string memory message,
        uint256 count,
        bool isRandom
    ) external payable {
        require(msg.value > 0, "Amount must be greater than 0");
        require(count > 0 && count <= 100, "Count must be between 1 and 100");
        
        uint256 packetId = nextPacketId++;
        Packet storage packet = packets[packetId];
        
        packet.creator = msg.sender;
        packet.totalAmount = msg.value;
        packet.remainingAmount = msg.value;
        packet.count = count;
        packet.remainingCount = count;
        packet.message = message;
        packet.isRandom = isRandom;
        packet.createdAt = block.timestamp;
        packet.active = true;
        
        emit RedPacketCreated(packetId, msg.sender, msg.value, count, message);
    }
    
    function claimRedPacket(uint256 packetId) external {
        Packet storage packet = packets[packetId];
        
        require(packet.active, "Red packet not active");
        require(packet.remainingCount > 0, "Red packet is empty");
        require(!packet.claimed[msg.sender], "Already claimed");
        require(block.timestamp <= packet.createdAt + 24 hours, "Red packet expired");
        
        uint256 claimAmount;
        
        if (packet.isRandom) {
            if (packet.remainingCount == 1) {
                claimAmount = packet.remainingAmount;
            } else {
                uint256 maxAmount = packet.remainingAmount * 2 / packet.remainingCount;
                claimAmount = (uint256(keccak256(abi.encodePacked(
                    block.timestamp, 
                    msg.sender, 
                    packetId
                ))) % maxAmount) + 1;
                
                if (claimAmount > packet.remainingAmount) {
                    claimAmount = packet.remainingAmount;
                }
            }
        } else {
            claimAmount = packet.remainingAmount / packet.remainingCount;
        }
        
        packet.claimed[msg.sender] = true;
        packet.claimers.push(msg.sender);
        packet.amounts.push(claimAmount);
        packet.remainingAmount -= claimAmount;
        packet.remainingCount--;
        
        if (packet.remainingCount == 0) {
            packet.active = false;
        }
        
        // payable(msg.sender).transfer(claimAmount);
        
        (bool success, ) = payable(msg.sender).call{value: claimAmount}("");
        require(success, "Transfer failed");

        
        emit RedPacketClaimed(packetId, msg.sender, claimAmount);
    }
    
    function getPacketInfo(uint256 packetId) external view returns (
        address creator,
        uint256 totalAmount,
        uint256 remainingAmount,
        uint256 count,
        uint256 remainingCount,
        string memory message,
        bool isRandom,
        bool active,
        uint256 createdAt
    ) {
        Packet storage packet = packets[packetId];
        return (
            packet.creator,
            packet.totalAmount,
            packet.remainingAmount,
            packet.count,
            packet.remainingCount,
            packet.message,
            packet.isRandom,
            packet.active,
            packet.createdAt
        );
    }
    
    function hasClaimedPacket(uint256 packetId, address user) external view returns (bool) {
        return packets[packetId].claimed[user];
    }
    
    function getClaimHistory(uint256 packetId) external view returns (
        address[] memory claimers,
        uint256[] memory amounts
    ) {
        Packet storage packet = packets[packetId];
        return (packet.claimers, packet.amounts);
    }
}