// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title JoyfeWhitelist
/// @notice Registro on-chain de direcciones permitidas y baneadas para JoyfeGame.
/// @dev Solo el owner y el contrato JoyfeGame pueden permitir o banear direcciones; solo el owner puede desbanear.
contract JoyfeWhitelist is Ownable {
    /// @notice Posibles estados de una dirección dentro de la lista blanca.
    /// @dev `SinRegistrar` es el valor 0 por defecto para cualquier address en Solidity.
    enum Estado {
        SinRegistrar,
        Permitida,
        Baneada
    }

    /// @notice Dirección del contrato JoyfeGame autorizado para gestionar jugadores.
    address public gameContract;

    /// @notice Relación privada entre cada dirección y su estado actual.
    mapping(address => Estado) private estados;

    /// @notice Se emite cuando el owner actualiza la dirección del contrato JoyfeGame.
    /// @param anteriorGame Dirección anterior del contrato del juego.
    /// @param nuevoGame Nueva dirección autorizada del contrato del juego.
    event GameContractActualizado(address indexed anteriorGame, address indexed nuevoGame);

    /// @notice Se emite cuando una dirección pasa al estado Permitida.
    /// @param cuenta Dirección autorizada para jugar.
    event DireccionPermitida(address indexed cuenta);

    /// @notice Se emite cuando una dirección es baneada.
    /// @param cuenta Dirección bloqueada.
    event DireccionBaneada(address indexed cuenta);

    /// @notice Se emite cuando el owner retira explícitamente el baneo de una dirección.
    /// @param cuenta Dirección desbaneada.
    event DireccionDesbaneada(address indexed cuenta);

    /// @notice Error lanzado cuando una cuenta distinta al owner o a JoyfeGame intenta modificar la lista.
    /// @param llamante Dirección que intentó ejecutar la función.
    error NoAutorizado(address llamante);

    /// @notice Error lanzado cuando se recibe la dirección cero (0x0).
    error DireccionCeroNoPermitida();

    /// @notice Error lanzado al intentar permitir una dirección que está baneada sin haberla desbaneado antes.
    /// @param cuenta Dirección baneada.
    error DireccionBaneadaRequiereDesbaneo(address cuenta);

    /// @notice Error lanzado al intentar desbanear una dirección que no está baneada.
    /// @param cuenta Dirección sobre la que se intentó desbanear.
    error DireccionNoEstaBaneada(address cuenta);

    /// @notice Restringe la ejecución únicamente al owner o al contrato JoyfeGame.
    modifier onlyOwnerOrGame() {
        if (msg.sender != owner() && msg.sender != gameContract) {
            revert NoAutorizado(msg.sender);
        }
        _;
    }

    /// @notice Inicializa el contrato asignando como owner a la cuenta que lo despliega.
    constructor() Ownable(msg.sender) {}

    /// @notice Configura o actualiza la dirección del contrato JoyfeGame autorizado.
    /// @dev Solo puede llamarla el owner del contrato.
    /// @param nuevoGame Dirección del contrato JoyfeGame desplegado.
    function setGameContract(address nuevoGame) external onlyOwner {
        if (nuevoGame == address(0)) {
            revert DireccionCeroNoPermitida();
        }

        address anteriorGame = gameContract;
        gameContract = nuevoGame;

        emit GameContractActualizado(anteriorGame, nuevoGame);
    }

    /// @notice Marca una dirección como permitida para participar en JoyfeGame.
    /// @dev Revierte si la dirección está baneada; primero debe ser desbaneada por el owner.
    /// @param cuenta Dirección a permitir.
    function allowAddress(address cuenta) external onlyOwnerOrGame {
        if (cuenta == address(0)) {
            revert DireccionCeroNoPermitida();
        }
        if (estados[cuenta] == Estado.Baneada) {
            revert DireccionBaneadaRequiereDesbaneo(cuenta);
        }

        estados[cuenta] = Estado.Permitida;
        emit DireccionPermitida(cuenta);
    }

    /// @notice Banea una dirección impidiéndole jugar o volver a ser permitida directamente.
    /// @dev Puede ser llamada por el owner o por el contrato JoyfeGame.
    /// @param cuenta Dirección a banear.
    function banAddress(address cuenta) external onlyOwnerOrGame {
        if (cuenta == address(0)) {
            revert DireccionCeroNoPermitida();
        }

        estados[cuenta] = Estado.Baneada;
        emit DireccionBaneada(cuenta);
    }

    /// @notice Retira explícitamente el baneo de una dirección, devolviéndola al estado SinRegistrar.
    /// @dev Solo puede llamarla el owner (ni siquiera JoyfeGame puede desbanear).
    /// @param cuenta Dirección a desbanear.
    function unbanAddress(address cuenta) external onlyOwner {
        if (cuenta == address(0)) {
            revert DireccionCeroNoPermitida();
        }
        if (estados[cuenta] != Estado.Baneada) {
            revert DireccionNoEstaBaneada(cuenta);
        }

        estados[cuenta] = Estado.SinRegistrar;
        emit DireccionDesbaneada(cuenta);
    }

    /// @notice Consulta si una dirección tiene permiso para jugar.
    /// @param cuenta Dirección a comprobar.
    /// @return True si el estado es Permitida, false en caso contrario.
    function isAllowed(address cuenta) external view returns (bool) {
        return estados[cuenta] == Estado.Permitida;
    }

    /// @notice Consulta si una dirección está baneada.
    /// @param cuenta Dirección a comprobar.
    /// @return True si el estado es Baneada, false en caso contrario.
    function isBanned(address cuenta) external view returns (bool) {
        return estados[cuenta] == Estado.Baneada;
    }
}