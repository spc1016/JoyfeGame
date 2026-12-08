# Datos del despliegue

- **Red testnet:** Sepolia
- **EOA del despliegue (owner):** `0xa18AE754f2cE3ac831E2Ac74d817B88d3C10d04b`

## Contratos desplegados

| Contrato | Address | Verificado (enlace) |
| :--- | :--- | :--- |
| JoyfeToken | `0x8DE5C753ec132c0A236dE333A1A2424b0a0b8c16` | https://sepolia.etherscan.io/address/0x8DE5C753ec132c0A236dE333A1A2424b0a0b8c16#code |
| JoyfeWhitelist | `0xb84259812442758e2dB5918ffE5Cd75e9f322bF8` | https://sepolia.etherscan.io/address/0xb84259812442758e2dB5918ffE5Cd75e9f322bF8#code |
| JoyfeGame | `0x28A55eF10d0f4A51f6413B1b987BB83eFacffB78` | https://sepolia.etherscan.io/address/0x28A55eF10d0f4A51f6413B1b987BB83eFacffB78#code |

## Pruebas funcionales (Evidencias)

| Requisito | Prueba realizada | TX hash |
| :--- | :--- | :--- |
| **F-1** | Intento de `mint` en `JoyfeToken` desde una cuenta no autorizada (revertido) | `0x58188df024618bddffe41d8a3c02b1cc260f792fc3a902f8d6158b1d990ee58f` |
| **F-2** | Permitir y banear una dirección en `JoyfeWhitelist` + consulta de estado | Allow: `0x58f892873f44a27637afbf7d011795f70cbe72a39fda9a74c18e78e4a47109b0`,  Ban: `0x2ba2ea44f67cd2e16a4f41b7623760ea42467d30bbf078c0be754236589382d5`|
| **F-3** | Dar de alta (`permitirJugador`) y banear (`banearJugador`) desde `JoyfeGame` | Permitir: `0xffafc8650e0d1f65b171e34d79e6ab016b02bf59f58263a32dc269d8e2c9e5bb`, Banear: `0x0694ab8faabe6bf7213b3b71836260740bf32c6fdaacb07c8889c19a24a7303f` |
| **F-4** | Registro de jugador con alias (`registrarJugador`) y rechazo de cuenta no permitida/baneada | Registro aprovado: `0x1210eac7e8d2f2eb3c266ce7a6951be685cfe130b83945c6ca5b9840efcbcb23`, Resgistro rechazado: `0xcbc912a3137edb6bffde812730b53d258b43718ee01ccc71a13c09432135a18a` |
| **F-5** | Swap de ETH a JOY (`swapEthPorJoy`) aplicando el tipo de cambio fijo (1 ETH = 1.000 JOY) | `0xfbdf50439d7fb43f3ee95c590e547b4c1f98dd38cf12db028ac3ba8680554cb8` |
| **F-6** | Creación de ítem en el catálogo (`crearItem`) y cambio de estado (`cambiarEstadoItem`) | Creacion: `0x88f976bc74dee72ac9743496eb403391e34a9230343a423126d8afdb132d293c`, Cambio de estado: `0x8ef1d4082a3c1b3362483ba9795e3029b11544ce83dac36fd6143a5630d9da1e` |
| **F-7** | `approve` de JOY y compra de ítem (`comprarItem`) con descuento de stock | Approve: `0x9a937e7a3599d2f40233c08ae664745142c756046efc09d89b50bbde3071001f` Compra: `0x1e8a61f0ea39a8b36534633a13198bacaeb3e31318cedacbdcdf7975901cce7e` |
| **F-8** | Consulta de perfil (`obtenerPerfil`) e inventario (`obtenerInventario`) del jugador | *Llamada `view` (sin TX; ver captura en `Evidencias/`)* |
| **F-9** | Swap que alcanza el umbral y dispara la retirada automática de ETH al owner | `0xa6f9473e4a63c46dc8741b5ad9d2808cfc18be073318cc2092a49fecf7a078c2` |
| **F-10** | Funcionalidad libre: recompensa en JOY a un jugador activo (`recompensarJugador`) | `0x36a43751f524940c1beadfb554363beca7a40f334fa3bffadc108b0743eb6ef9` |