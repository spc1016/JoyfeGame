// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title JoyfeToken
/// @notice Token ERC-20 oficial de la economía del videojuego JoyfeGame.
/// @dev Solo la dirección autorizada (JoyfeGame) tiene permiso para emitir (mintear) nuevos tokens.
contract JoyfeToken is ERC20, Ownable {
    /// @notice Dirección del contrato autorizado para mintear tokens (JoyfeGame).
    address public minter;

    /// @notice Se emite cuando el propietario cambia la dirección autorizada para mintear.
    /// @param anteriorMinter Dirección que tenía el permiso previamente.
    /// @param nuevoMinter Nueva dirección autorizada.
    event MinterActualizado(address indexed anteriorMinter, address indexed nuevoMinter);

    /// @notice Se emite cuando se mintean nuevos tokens JOY.
    /// @param destinatario Dirección que recibe los tokens.
    /// @param cantidad Cantidad de tokens emitidos (en wei de JOY, 18 decimales).
    event TokensMinteados(address indexed destinatario, uint256 cantidad);

    /// @notice Error lanzado cuando una cuenta no autorizada intenta mintear.
    /// @param llamante Dirección que intentó ejecutar la función.
    error SoloMinterAutorizado(address llamante);

    /// @notice Error lanzado cuando se intenta asignar la dirección cero (0x0).
    error DireccionCeroNoPermitida();

    /// @notice Restringe la ejecución únicamente al contrato autorizado (JoyfeGame).
    modifier onlyMinter() {
        if (msg.sender != minter) {
            revert SoloMinterAutorizado(msg.sender);
        }
        _;
    }

    /// @notice Inicializa el token con nombre "JoyfeToken", símbolo "JOY" y asigna el owner.
    constructor() ERC20("JoyfeToken", "JOY") Ownable(msg.sender) {}

    /// @notice Establece o actualiza la dirección autorizada para mintear tokens.
    /// @dev Solo puede llamarla el owner del contrato.
    /// @param nuevoMinter Dirección del contrato JoyfeGame.
    function setMinter(address nuevoMinter) external onlyOwner {
        if (nuevoMinter == address(0)) {
            revert DireccionCeroNoPermitida();
        }

        address anteriorMinter = minter;
        minter = nuevoMinter;

        emit MinterActualizado(anteriorMinter, nuevoMinter);
    }

    /// @notice Emite nuevos tokens JOY a una dirección concreta.
    /// @dev Solo puede llamarla la dirección configurada en `minter` (JoyfeGame).
    /// @param to Dirección del jugador que recibirá los tokens.
    /// @param amount Cantidad de tokens a emitir (con 18 decimales).
    function mint(address to, uint256 amount) external onlyMinter {
        if (to == address(0)) {
            revert DireccionCeroNoPermitida();
        }

        _mint(to, amount);
        emit TokensMinteados(to, amount);
    }
}