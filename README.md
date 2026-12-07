# JoyfeGame

## 1. Descripción del proyecto

## 2. Arquitectura y comunicación entre contratos

## 3. Contratos inteligentes

### 3.1 JoyfeToken (`Contracts/JoyfeToken.sol`)
Es la moneda dentro del juego. Sigue el estándar ERC-20, con símbolo `JOY` y 18 decimales.

Se usa OpenZeppelin heredando de `ERC20` para no tener que reprogramar saldos ni transferencias, y de `Ownable` para gestionar al dueño del contrato.

El `owner` es el único que puede cambiar quién es el `minter` (`setMinter`, que usa `onlyOwner`) y el `minter` (`JoyfeGame`) es el único que puede llamar a `mint` gracias a `onlyMinter`.

Si una cuenta no autorizada intenta mintear o se pasa la dirección cero (`0x0`), la transacción se revierte usando errores personalizados. También se emiten eventos al actualizar el `minter` (`MinterActualizado`) y al mintear (`TokensMinteados`), dejando registro.

### 3.2 JoyfeWhitelist (`Contracts/JoyfeWhitelist.sol`)

### 3.3 JoyfeGame (`Contracts/JoyfeGame.sol`)

## 4. Retirada automática de ETH

## 5. Funcionalidad libre