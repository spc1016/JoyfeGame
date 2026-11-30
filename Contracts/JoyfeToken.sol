// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

//@title JoyfeToken
//@notice Toke ERC-20 oficial de la economia de JoyfeGame.
//@dev Solo la direccion autorizada (JoyfeGame) tiene permiso para emitir(mintear)
contract JoyfeToken is ERC20, Ownable {
    
    //@notice Direccion del contrato autorizado para mintear tokens(JoyfeGame)
    address public minter;
    
    //@notice Se emite cando el owner cambia la direccion autorizada para mintear
    //@param anteriorMinter Direccion que tenia el permiso previamente.
    //@para nuevoMinter Nueva direcion autrizada
    event MinterActualizado(
        address indexed anteriorMinter,
        address indexed  nuevoMinter
    );

    //@notice Se emite al mintear nuevos tokens JOY
    //@param destinatario Direccion que recibe el token
    //@para cantidad Cantidad de tokens emitidos(en wei de JOY, 18 decimales)
    event TokensMinteados(
        address indexed destinatario, 
        address indexed cantidad
    );

}