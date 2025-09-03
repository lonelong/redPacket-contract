const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("RedPacket expire", function () {
    let RedPacket, contract, owner, alice, bob;

    beforeEach(async function () {
        [owner, alice, bob] = await ethers.getSigners();

        // 用 Fully Qualified Name (FQN) 避免冲突
        RedPacket = await ethers.getContractFactory("contracts/RedPacket.sol:RedPacket");
        contract = await RedPacket.deploy(); // ethers v6 返回的就是部署好的实例
    });

    it("should refund remaining ETH to creator after expire()", async function () {
        const tx = await contract.connect(owner).createRedPacket(
            "test message",
            3,
            false,
            { value: ethers.parseEther("3") }
        );
        await tx.wait();

        await contract.connect(alice).claimRedPacket(0);

        await ethers.provider.send("evm_increaseTime", [24 * 60 * 60 + 1]);
        await ethers.provider.send("evm_mine");

        const beforeBalance = await ethers.provider.getBalance(owner.address);

        const tx2 = await contract.connect(bob).expire(0);
        const receipt = await tx2.wait();
        const gasUsed = receipt.gasUsed * receipt.gasPrice;

        const afterBalance = await ethers.provider.getBalance(owner.address);

        expect(afterBalance - beforeBalance + gasUsed).to.be.closeTo(
            ethers.parseEther("2"),
            ethers.parseEther("0.01")
        );
    });

    it("claimRedPacket should auto-expire if expired", async function () {
        await contract.connect(owner).createRedPacket("msg", 2, false, {
            value: ethers.parseEther("2"),
        });

        await ethers.provider.send("evm_increaseTime", [24 * 60 * 60 + 1]);
        await ethers.provider.send("evm_mine");

        await expect(contract.connect(alice).claimRedPacket(0)).to.be.revertedWith(
            "Red packet expired"
        );

        const info = await contract.getPacketInfo(0);
        expect(info.active).to.equal(false);
    });
});
