-include .env

.PHONY: all test deploy local

install :
		forge install foundry-rs/forge-std && forge install openzeppelin/openzeppelin-contracts


#### LOCAL ####

local-test : 
		forge test


#### SEPOLIA ####

sepolia-test : 
		forge test --fork-url $(SEPOLIA_RPC_URL)