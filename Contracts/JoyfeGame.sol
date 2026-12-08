// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title IJoyfeToken
/// @notice Interfaz mínima para interactuar con el contrato JoyfeToken desplegado.
interface IJoyfeToken {
    function mint(address to, uint256 amount) external;
    function transferFrom(address from, address to, uint256 value) external returns (bool);
}

/// @title IJoyfeWhitelist
/// @notice Interfaz mínima para interactuar con el contrato JoyfeWhitelist desplegado.
interface IJoyfeWhitelist {
    function allowAddress(address cuenta) external;
    function banAddress(address cuenta) external;
    function isAllowed(address cuenta) external view returns (bool);
    function isBanned(address cuenta) external view returns (bool);
}

/// @title JoyfeGame
/// @notice Punto de entrada principal de la economía on-chain de JoyfeGame.
/// @dev Gestiona registro de jugadores, swap ETH->JOY, catálogo, compras, retirada automática de ETH y recompensas.
contract JoyfeGame is Ownable {
    /// @notice Datos on-chain del perfil de un jugador (sin datos personales).
    struct Jugador {
        string nick;
        uint256 fechaAlta;
        uint256 itemsComprados;
        bool registrado;
    }

    /// @notice Datos de un ítem disponible en el catálogo del juego.
    struct Item {
        uint256 id;
        string nombre;
        uint256 precio;
        uint256 stock;
        bool activo;
    }

    /// @notice Tipo de cambio fijo: 1 ETH equivale a 1.000 JOY.
    uint256 public constant TASA_CAMBIO = 1000;

    /// @notice Referencia inmutable al contrato JoyfeToken.
    IJoyfeToken public immutable joyfeToken;

    /// @notice Referencia inmutable al contrato JoyfeWhitelist.
    IJoyfeWhitelist public immutable joyfeWhitelist;

    /// @notice Saldo mínimo de ETH que dispara la retirada automática al owner.
    uint256 public immutable umbralRetirada;

    /// @notice Contador incremental para asignar identificadores únicos a cada ítem.
    uint256 public siguienteItemId;

    /// @notice Catálogo público de ítems indexado por su ID.
    mapping(uint256 => Item) public catalogo;

    /// @notice Registro privado de perfiles de jugadores indexado por su address.
    mapping(address => Jugador) private jugadores;

    /// @notice Registro privado de IDs de ítems adquiridos por cada jugador.
    mapping(address => uint256[]) private inventarios;

    /// @notice Se emite cuando un jugador completa su registro con un nick.
    /// @param jugador Dirección del jugador registrado.
    /// @param nick Alias elegido por el jugador.
    /// @param fechaAlta Marca de tiempo del bloque de registro.
    event JugadorRegistrado(address indexed jugador, string nick, uint256 fechaAlta);

    /// @notice Se emite cuando un jugador intercambia ETH por tokens JOY.
    /// @param jugador Dirección del jugador.
    /// @param ethEnviado Cantidad de ETH enviada (en wei).
    /// @param joyRecibido Cantidad de tokens JOY minteados (con 18 decimales).
    event SwapRealizado(address indexed jugador, uint256 ethEnviado, uint256 joyRecibido);

    /// @notice Se emite cuando el owner crea un nuevo ítem en el catálogo.
    /// @param itemId Identificador único del ítem.
    /// @param nombre Nombre del ítem.
    /// @param precio Precio en JOY (con 18 decimales).
    /// @param stock Unidades iniciales disponibles.
    event ItemCreado(uint256 indexed itemId, string nombre, uint256 precio, uint256 stock);

    /// @notice Se emite cuando el owner activa o desactiva un ítem.
    /// @param itemId Identificador del ítem.
    /// @param activo Nuevo estado del ítem.
    event EstadoItemActualizado(uint256 indexed itemId, bool activo);

    /// @notice Se emite cuando un jugador compra un ítem con JOY.
    /// @param jugador Dirección del comprador.
    /// @param itemId Identificador del ítem comprado.
    /// @param precioPagado Cantidad de JOY pagada.
    event ItemComprado(address indexed jugador, uint256 indexed itemId, uint256 precioPagado);

    /// @notice Se emite cuando el saldo del contrato alcanza el umbral y se transfiere al owner.
    /// @param destinatario Dirección del owner que recibe el ETH.
    /// @param cantidad Cantidad de ETH retirada (en wei).
    event FondosRetirados(address indexed destinatario, uint256 cantidad);

    /// @notice Se emite cuando el owner recompensa a un jugador con tokens JOY ([F-10]).
    /// @param jugador Dirección del jugador premiado.
    /// @param cantidad Cantidad de tokens JOY entregados.
    event RecompensaEntregada(address indexed jugador, uint256 cantidad);

    /// @notice Error lanzado si se pasa la dirección cero (0x0).
    error DireccionCeroNoPermitida();

    /// @notice Error lanzado si un importe, precio o umbral es cero.
    error CantidadInvalida();

    /// @notice Error lanzado si una dirección baneada intenta operar.
    /// @param jugador Dirección baneada.
    error JugadorBaneado(address jugador);

    /// @notice Error lanzado si una dirección no está permitida en la whitelist.
    /// @param jugador Dirección no permitida.
    error JugadorNoPermitido(address jugador);

    /// @notice Error lanzado si una dirección intenta registrarse más de una vez.
    /// @param jugador Dirección ya registrada.
    error JugadorYaRegistrado(address jugador);

    /// @notice Error lanzado si una cuenta no registrada intenta jugar.
    /// @param jugador Dirección sin perfil registrado.
    error JugadorNoRegistrado(address jugador);

    /// @notice Error lanzado si un texto obligatorio (nick o nombre de ítem) está vacío.
    error TextoVacioNoPermitido();

    /// @notice Error lanzado si se consulta o compra un ítem inexistente.
    /// @param itemId ID solicitado.
    error ItemNoExiste(uint256 itemId);

    /// @notice Error lanzado si se intenta comprar un ítem desactivado.
    /// @param itemId ID del ítem inactivo.
    error ItemInactivo(uint256 itemId);

    /// @notice Error lanzado si un ítem no tiene unidades disponibles.
    /// @param itemId ID del ítem sin stock.
    error SinStock(uint256 itemId);

    /// @notice Error lanzado si falla el cobro de JOY mediante transferFrom.
    error ErrorTransferenciaJoy();

    /// @notice Error lanzado si falla la transferencia automática de ETH al owner.
    error ErrorEnvioEth();

    /// @notice Restringe la ejecución a jugadores registrados, permitidos y no baneados.
    modifier onlyRegisteredPlayer() {
        if (joyfeWhitelist.isBanned(msg.sender)) {
            revert JugadorBaneado(msg.sender);
        }
        if (!joyfeWhitelist.isAllowed(msg.sender)) {
            revert JugadorNoPermitido(msg.sender);
        }
        if (!jugadores[msg.sender].registrado) {
            revert JugadorNoRegistrado(msg.sender);
        }
        _;
    }

    /// @notice Inicializa JoyfeGame vinculando JoyfeToken, JoyfeWhitelist y el umbral de retirada.
    /// @param tokenAddress Dirección del contrato JoyfeToken desplegado.
    /// @param whitelistAddress Dirección del contrato JoyfeWhitelist desplegado.
    /// @param umbralRetiradaInicial Saldo de ETH (en wei) a partir del cual se retira automáticamente al owner.
    constructor(
        address tokenAddress,
        address whitelistAddress,
        uint256 umbralRetiradaInicial
    ) Ownable(msg.sender) {
        if (tokenAddress == address(0) || whitelistAddress == address(0)) {
            revert DireccionCeroNoPermitida();
        }
        if (umbralRetiradaInicial == 0) {
            revert CantidadInvalida();
        }

        joyfeToken = IJoyfeToken(tokenAddress);
        joyfeWhitelist = IJoyfeWhitelist(whitelistAddress);
        umbralRetirada = umbralRetiradaInicial;
    }

    /// @notice Permite recibir ETH directo y dispara la comprobación del umbral de retirada.
    receive() external payable {
        _verificarYRetirarEth();
    }

    /// @notice Da de alta (permite) una dirección en JoyfeWhitelist desde JoyfeGame ([F-3]).
    /// @dev Solo puede llamarla el owner de JoyfeGame.
    /// @param jugador Dirección a autorizar.
    function permitirJugador(address jugador) external onlyOwner {
        joyfeWhitelist.allowAddress(jugador);
    }

    /// @notice Banea una dirección en JoyfeWhitelist desde JoyfeGame ([F-3]).
    /// @dev Solo puede llamarla el owner de JoyfeGame.
    /// @param jugador Dirección a banear.
    function banearJugador(address jugador) external onlyOwner {
        joyfeWhitelist.banAddress(jugador);
    }

    /// @notice Permite a una dirección autorizada registrarse con un alias (nick) ([F-4]).
    /// @dev Revierte si la dirección está baneada, no está permitida o ya está registrada.
    /// @param nick Alias público del jugador (no introducir datos personales).
    function registrarJugador(string calldata nick) external {
        if (joyfeWhitelist.isBanned(msg.sender)) {
            revert JugadorBaneado(msg.sender);
        }
        if (!joyfeWhitelist.isAllowed(msg.sender)) {
            revert JugadorNoPermitido(msg.sender);
        }
        if (jugadores[msg.sender].registrado) {
            revert JugadorYaRegistrado(msg.sender);
        }
        if (bytes(nick).length == 0) {
            revert TextoVacioNoPermitido();
        }

        jugadores[msg.sender] = Jugador({
            nick: nick,
            fechaAlta: block.timestamp,
            itemsComprados: 0,
            registrado: true
        });

        emit JugadorRegistrado(msg.sender, nick, block.timestamp);
    }

    /// @notice Intercambia ETH enviado por tokens JOY al tipo de cambio fijo ([F-5] y [F-9]).
    /// @dev Mintea los JOY al jugador y comprueba automáticamente si se alcanzó el umbral de retirada de ETH.
    function swapEthPorJoy() external payable onlyRegisteredPlayer {
        if (msg.value == 0) {
            revert CantidadInvalida();
        }

        uint256 cantidadJoy = msg.value * TASA_CAMBIO;
        joyfeToken.mint(msg.sender, cantidadJoy);

        emit SwapRealizado(msg.sender, msg.value, cantidadJoy);

        _verificarYRetirarEth();
    }

    /// @notice Crea un nuevo ítem activo en el catálogo del juego ([F-6]).
    /// @dev Solo puede llamarla el owner.
    /// @param nombre Nombre del ítem.
    /// @param precio Precio en unidades base de JOY (18 decimales).
    /// @param stock Cantidad inicial disponible.
    /// @return itemId Identificador asignado al nuevo ítem.
    function crearItem(
        string calldata nombre,
        uint256 precio,
        uint256 stock
    ) external onlyOwner returns (uint256 itemId) {
        if (bytes(nombre).length == 0) {
            revert TextoVacioNoPermitido();
        }
        if (precio == 0) {
            revert CantidadInvalida();
        }

        itemId = ++siguienteItemId;
        catalogo[itemId] = Item({
            id: itemId,
            nombre: nombre,
            precio: precio,
            stock: stock,
            activo: true
        });

        emit ItemCreado(itemId, nombre, precio, stock);
    }

    /// @notice Activa o desactiva un ítem existente del catálogo ([F-6]).
    /// @dev Solo puede llamarla el owner.
    /// @param itemId Identificador del ítem.
    /// @param activo True para activarlo, false para desactivarlo.
    function cambiarEstadoItem(uint256 itemId, bool activo) external onlyOwner {
        if (catalogo[itemId].id == 0) {
            revert ItemNoExiste(itemId);
        }

        catalogo[itemId].activo = activo;
        emit EstadoItemActualizado(itemId, activo);
    }

    /// @notice Permite a un jugador registrado comprar un ítem pagando con JOY ([F-7]).
    /// @dev El jugador debe haber ejecutado previamente `approve` en JoyfeToken a favor de JoyfeGame.
    /// @param itemId Identificador del ítem a comprar.
    function comprarItem(uint256 itemId) external onlyRegisteredPlayer {
        Item storage item = catalogo[itemId];
        if (item.id == 0) {
            revert ItemNoExiste(itemId);
        }
        if (!item.activo) {
            revert ItemInactivo(itemId);
        }
        if (item.stock == 0) {
            revert SinStock(itemId);
        }

        item.stock -= 1;
        jugadores[msg.sender].itemsComprados += 1;
        inventarios[msg.sender].push(itemId);

        bool exito = joyfeToken.transferFrom(msg.sender, address(this), item.precio);
        if (!exito) {
            revert ErrorTransferenciaJoy();
        }

        emit ItemComprado(msg.sender, itemId, item.precio);
    }

    /// @notice Recompensa a un jugador registrado y activo con tokens JOY ([F-10]).
    /// @dev Funcionalidad libre: solo el owner puede otorgar premios en JOY.
    /// @param jugador Dirección del jugador premiado.
    /// @param cantidad Cantidad de tokens JOY a emitir (con 18 decimales).
    function recompensarJugador(address jugador, uint256 cantidad) external onlyOwner {
        if (cantidad == 0) {
            revert CantidadInvalida();
        }
        if (joyfeWhitelist.isBanned(jugador)) {
            revert JugadorBaneado(jugador);
        }
        if (!jugadores[jugador].registrado) {
            revert JugadorNoRegistrado(jugador);
        }

        joyfeToken.mint(jugador, cantidad);
        emit RecompensaEntregada(jugador, cantidad);
    }

    /// @notice Devuelve el perfil completo de un jugador a partir de su dirección ([F-8]).
    /// @param jugador Dirección del jugador a consultar.
    /// @return Estructura Jugador con nick, fecha de alta, total de compras y estado de registro.
    function obtenerPerfil(address jugador) external view returns (Jugador memory) {
        return jugadores[jugador];
    }

    /// @notice Devuelve la lista de IDs de ítems comprados por un jugador ([F-8]).
    /// @param jugador Dirección del jugador a consultar.
    /// @return Array con los identificadores de los ítems en su inventario.
    function obtenerInventario(address jugador) external view returns (uint256[] memory) {
        return inventarios[jugador];
    }

    /// @notice Comprueba si el saldo de ETH del contrato alcanza el umbral y lo transfiere al owner ([F-9]).
    /// @dev Función interna invocada tras recibir ETH en `swapEthPorJoy` o `receive`.
    function _verificarYRetirarEth() internal {
        uint256 saldo = address(this).balance;
        if (saldo >= umbralRetirada) {
            (bool exito, ) = payable(owner()).call{value: saldo}("");
            if (!exito) {
                revert ErrorEnvioEth();
            }
            emit FondosRetirados(owner(), saldo);
        }
    }
}