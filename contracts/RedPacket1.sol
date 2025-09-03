// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract RedPacket {
    uint256 public constant TTL = 1 days; // 红包有效期 1 天

    struct Packet {
        address creator;    // 创建人
        uint256 totalAmount; // 总金额
        uint256 remainingAmount; // 余额
        uint256 count;      // 总个数
        uint256 remainingCount; // 剩余个数
        string message;     // 祝福语
        bool isRandom;      //是否随机
        uint256 createdAt;  // 创建时间
        bool active;        // 是否活跃 : 过期，|| 余额=0 || 剩余个数=0
    }

    mapping(uint256 => Packet) public packets;
    uint256 public nextPacketId;

    // 记录已领取
    mapping(uint256 => mapping(address => bool)) public hasClaimed;
    mapping(uint256 => address[]) public claimers;  // 领取人
    mapping(uint256 => uint256[]) public claimAmounts; // 领取金额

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

    // ===== 创建红包 =====  external 仅面向外部调用
    function createRedPacket(
        string memory message,
        uint256 count,
        bool isRandom
    ) external payable {
        require(msg.value > 0, "must send ETH");
        require(count > 0 && count <= 1000, "count must be between 1 and 1000");

        uint256 id = nextPacketId++;
        packets[id] = Packet({
            creator: msg.sender,
            totalAmount: msg.value,
            remainingAmount: msg.value,
            count: count,
            remainingCount: count,
            message: message,
            isRandom: isRandom,
            createdAt: block.timestamp,
            active: true
        });

        emit RedPacketCreated(id, msg.sender, msg.value, count, message);
    }

    // ===== 内部检查是否过期 =====
    function _isExpired(Packet storage p) internal view returns (bool) {
        return block.timestamp >= p.createdAt + TTL;
    }

    // ===== 内部过期处理 =====
    function _expire(uint256 packetId) internal returns (bool) {
        Packet storage p = packets[packetId];
        if (!p.active || !_isExpired(p)) return false;

        p.active = false;
        uint256 refund = p.remainingAmount;
        p.remainingAmount = 0;

        if (refund > 0) {
            (bool ok, ) = p.creator.call{value: refund}("");
            require(ok, "refund failed");
        }

        emit RedPacketExpired(packetId);
        return true;
    }

    // ===== 手动触发过期结算 =====
    function expire(uint256 packetId) external {
        require(_expire(packetId), "not expired or already closed");
    }

    // ===== 抢红包 =====
    function claimRedPacket(uint256 packetId) external {
        Packet storage p = packets[packetId];

        // 过期检查
        if (_isExpired(p)) {
            _expire(packetId);
            revert("Red packet expired");
        }

        require(p.active, "inactive");  // 是否活跃
        require(p.remainingCount > 0 && p.remainingAmount > 0, "empty");  // 剩余金额
        require(!hasClaimed[packetId][msg.sender], "already claimed");      // 是否抢过

        uint256 amount;
        if (p.isRandom && p.remainingCount > 1) {
            uint256 max = (p.remainingAmount / p.remainingCount) * 2;   // 剩余金额  /  剩余梳理  的 2倍
            // 以当前区块时间戳 + 调用者地址为输入，计算 Keccak256 哈希，再对 max 取模，得到一个 1 到 max 之间的伪随机数
            amount = 1 + (uint256(keccak256(abi.encodePacked(block.timestamp, msg.sender))) % max);
            if (amount > p.remainingAmount) {
                amount = p.remainingAmount;
            }
        } else {
            amount = p.remainingAmount / p.remainingCount;   // 剩余金额  /  剩余梳理
        }

        p.remainingAmount -= amount;
        p.remainingCount -= 1;
        hasClaimed[packetId][msg.sender] = true;
        claimers[packetId].push(msg.sender);
        claimAmounts[packetId].push(amount);

        (bool ok, ) = msg.sender.call{value: amount}(""); // 以太币转账方式
        require(ok, "transfer failed");  //手动检查 ok

        emit RedPacketClaimed(packetId, msg.sender, amount);

        if (p.remainingCount == 0 || p.remainingAmount == 0) {
            p.active = false;
        }
    }

    // ===== 查询红包信息 =====
    function getPacketInfo(uint256 packetId)
        external
        view
        returns (
            address creator,
            uint256 totalAmount,
            uint256 remainingAmount,
            uint256 count,
            uint256 remainingCount,
            string memory message,
            bool isRandom,
            bool active,
            uint256 createdAt
        )
    {
        Packet storage p = packets[packetId];
        bool activeOut = p.active && !_isExpired(p) && p.remainingAmount > 0 && p.remainingCount > 0;
        return (
            p.creator,
            p.totalAmount,
            p.remainingAmount,
            p.count,
            p.remainingCount,
            p.message,
            p.isRandom,
            activeOut,
            p.createdAt
        );
    }

    // ===== 查询领取记录 =====
    function getClaimHistory(uint256 packetId)
        external
        view
        returns (address[] memory, uint256[] memory)
    {
        return (claimers[packetId], claimAmounts[packetId]);
    }
}
