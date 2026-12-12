# JoyfeGame

## 1. Descripción del proyecto
JoyfeGame es un proyecto de contratos inteligentes desplegados en la red de pruebas Sepolia que gestiona la economía on-chain de un juego. Permite controlar qué direcciones pueden participar, intercambiar ETH por el token del juego (`JOY`), administrar un catálogo de ítems, realizar compras y entregar recompensas a los jugadores.

El proyecto está dividido en tres contratos verificados en Sepolia Etherscan (`JoyfeToken`, `JoyfeWhitelist` y `JoyfeGame`). Las direcciones desplegadas, los hashes de transacción y las pruebas funcionales (`F-1` a `F-10`) se recogen en `DATOS.md`, junto con sus capturas en la carpeta `Evidencias/`.

## 2. Arquitectura y comunicación entre contratos
El sistema se divide en tres contratos independientes para separar responsabilidades. `JoyfeGame` actúa como punto de entrada principal para los jugadores y se comunica con `JoyfeToken` y `JoyfeWhitelist` usando las interfaces `IJoyfeToken` e `IJoyfeWhitelist`, guardando sus direcciones como variables `immutable`.

Para que todo funcione conectado, primero se despliegan `JoyfeToken` y `JoyfeWhitelist`, y después se despliega `JoyfeGame` pasándole ambas direcciones y el umbral de retirada de ETH. Por último, el `owner` enlaza los contratos llamando a `setMinter` en `JoyfeToken` y a `setGameContract` en `JoyfeWhitelist` con la dirección de `JoyfeGame`.

## 3. Contratos inteligentes

### 3.1 JoyfeToken (`Contracts/JoyfeToken.sol`)
Es la moneda dentro del juego. Sigue el estándar ERC-20, con símbolo `JOY` y 18 decimales.

Se usa OpenZeppelin heredando de `ERC20` para no tener que reprogramar saldos ni transferencias, y de `Ownable` para gestionar al dueño del contrato.

El `owner` es el único que puede cambiar quién es el `minter` (`setMinter`, que usa `onlyOwner`) y el `minter` (`JoyfeGame`) es el único que puede llamar a `mint` gracias a `onlyMinter`.

Si una cuenta no autorizada intenta mintear o se pasa la dirección cero (`0x0`), la transacción se revierte usando errores personalizados. También se emiten eventos al actualizar el `minter` (`MinterActualizado`) y al mintear (`TokensMinteados`), dejando registro.

### 3.2 JoyfeWhitelist (`Contracts/JoyfeWhitelist.sol`)
Es el contrato que gestiona qué direcciones pueden entrar al juego y cuáles están baneadas. Se usa un `enum` con tres estados (`SinRegistrar`, `Permitida`, `Baneada`). El estado por defecto es `SinRegistrar`.

También se hereda de `Ownable` para que solo el dueño pueda enlazar el contrato `JoyfeGame`. Además, se añade un modificador propio (`onlyOwnerOrGame`) para que tanto el `owner` como `JoyfeGame` puedan usar `allowAddress` y `banAddress`.

Se usa una protección para que una cuenta baneada no pueda pasar a permitida directamente; primero debe ser desbaneada (`unbanAddress`) por el `owner`, pasándola al estado `SinRegistrar`.

El `mapping` que guarda los estados es `private`, para proteger los datos internos. Su estado se consulta desde fuera con las funciones `isAllowed` e `isBanned`.

### 3.3 JoyfeGame (`Contracts/JoyfeGame.sol`)
Es el contrato principal donde interactúan los jugadores y el `owner`. Hereda de `Ownable` y usa dos `struct`: `Jugador` (guarda el `nick`, la `fechaAlta`, los `itemsComprados` y si está `registrado`) e `Item` (guarda el `id`, `nombre`, `precio`, `stock` y si está `activo`).

El `owner` puede autorizar o banear direcciones desde aquí con `permitirJugador` y `banearJugador`. Las cuentas permitidas se registran una sola vez con `registrarJugador` eligiendo un `nick` sin datos personales. Además, se usa el modificador `onlyRegisteredPlayer` para comprobar en cada acción que el jugador está registrado, permitido y no baneado en `JoyfeWhitelist`.

Para conseguir tokens, el jugador llama a `swapEthPorJoy` enviando ETH y recibe `JOY` con un tipo de cambio fijo (`TASA_CAMBIO = 1000`, es decir, `1 ETH = 1.000 JOY`). Por su parte, el `owner` gestiona el catálogo con `crearItem` y `cambiarEstadoItem`.

Para comprar un ítem con `comprarItem`, primero el jugador debe autorizar el gasto en `JoyfeToken` usando `approve`. Después, `comprarItem` comprueba que el ítem exista, esté activo y tenga stock, resta una unidad, lo añade al inventario y cobra los `JOY` con `transferFrom`.

Igual que en la whitelist, los `mapping` de `jugadores` e `inventarios` son `private` y se consultan desde fuera con `obtenerPerfil` y `obtenerInventario`. Todas las validaciones usan errores personalizados y cada cambio emite su evento correspondiente.

## 4. Retirada automática de ETH
Todas las pruenas ent testnet se ha usado un umbral pequeño(0.002 ETH), en produccion debera ser 10 ETH. 
Como un smart contract no tiene temporizadores ni tareas programadas, la comprobación del saldo se dispara cada vez que `JoyfeGame` recibe ETH, tanto en `swapEthPorJoy` como en la función `receive`.

Ambas llaman a la función interna `_verificarYRetirarEth`, que comprueba si el balance del contrato (`address(this).balance`) ha llegado o superado `umbralRetirada`. Si se cumple, se transfiere todo el ETH acumulado al `owner` usando `.call{value: saldo}("")`, revierte con `ErrorEnvioEth` si falla el envío y emite el evento `FondosRetirados`.

## 5. Funcionalidad libre
Como funcionalidad extra se ha añadido `recompensarJugador`, una función restringida con `onlyOwner` que permite al dueño premiar con tokens `JOY` a un jugador por logros o eventos del juego.

Antes de entregar el premio, se comprueba que la cantidad sea mayor que cero, que el jugador esté registrado y que no esté baneado en `JoyfeWhitelist`. Si todo es correcto, se llama a `joyfeToken.mint` para darle los tokens y se emite el evento `RecompensaEntregada`.