const { ethers } = require("hardhat");

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Deploying contracts with:", deployer.address);

  const RedPacket = await ethers.getContractFactory("contracts/RedPacket1.sol:RedPacket");
  const contract = await RedPacket.deploy();
  console.log("Deploy tx hash:", contract.deploymentTransaction().hash);

  await contract.waitForDeployment();
  console.log("RedPacket deployed to:", await contract.getAddress());
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
