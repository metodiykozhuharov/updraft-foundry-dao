# Foundry DAOs

**[⭐️ Updraft Advance Foundry | DAOs](https://updraft.cyfrin.io/courses/advanced-foundry/daos/introduction-to-dao)**

## About  

This project demonstrates a minimal on-chain DAO governance system built with Solidity and Foundry.
It includes the following smart contracts:
- GovToken – ERC20 governance token with delegation.
- MyGovernor – governance contract that manages proposals and voting.
- TimeLock – timelock controller that enforces execution delays.
- Box – a simple target contract governed by the DAO.
The contracts GovToken and MyGovernor were generated using the [OpenZeppelin Wizard](https://docs.openzeppelin.com/contracts/5.x/wizard).

**Please note:** ERC20-based voting is not always recommended in production governance systems, as it can introduce centralization risks when token supply is concentrated.

⚠️ This is an **educational project**, and the code is adapted from course materials for learning purposes.

## ⚙️ Setup  

```bash
git clone https://github.com/metodiykozhuharov/updraft-foundry-dao.git
cd updraft-foundry-dao 
make install
```

## 🏗️ Build & Test

```bash
forge build
forge test
```
