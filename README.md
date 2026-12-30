<p align="center">
  <img src="docs/game.gif" alt="Prisma en acción" width="720">
</p>

<h1 align="center">PRISMA</h1>

<p align="center">
  <em>Deriva de neón: un arcade roguelite para macOS, rápido de entender y difícil de soltar</em>
</p>

<p align="center">
  <a href="https://github.com/IngBenichi/Prisma/releases/latest"><img src="https://img.shields.io/github/v/release/IngBenichi/Prisma?color=3ef2ff&label=versi%C3%B3n" alt="Última versión"></a>
  <a href="https://github.com/IngBenichi/Prisma/releases/latest"><img src="https://img.shields.io/badge/macOS-13%2B-lightgrey?logo=apple" alt="macOS 13 o superior"></a>
  <a href="#compilar-desde-el-código"><img src="https://img.shields.io/badge/Swift-5-F05138?logo=swift&logoColor=white" alt="Swift 5"></a>
  <a href="#compilar-desde-el-código"><img src="https://img.shields.io/badge/SpriteKit-nativo-ff3d8b" alt="SpriteKit"></a>
  <a href="#compilar-desde-el-código"><img src="https://img.shields.io/badge/arm64%20%2B%20x86__64-universal-a45bff" alt="Universal"></a>
</p>

<p align="center">
  <a href="https://github.com/IngBenichi/Prisma/releases/latest"><strong>⬇ Descargar para Mac</strong></a>
  ·
  <a href="#capturas"><strong>Capturas</strong></a>
  ·
  <a href="#cómo-se-juega"><strong>Cómo se juega</strong></a>
  ·
  <a href="#compilar-desde-el-código"><strong>Compilar</strong></a>
</p>

---

**Prisma** es un juego de acción arcade original para macOS. Sos un núcleo de neón en una arena invadida por hordas geométricas. Disparás solo, así que tu trabajo es moverte, esquivar y aprovechar cada combo.

Todo el juego (gráficos, efectos de sonido y música) se genera por código. **No usa archivos externos**.

Las características principales son:

* **Liviano**: una app nativa con el zip de descarga de 1,4 MB, sin motores ni dependencias externas.
* **Universal**: corre de forma nativa en Macs con Apple Silicon e Intel.
* **Dash con eco**: esquivás, atravesás multitudes y dejás minas que explotan detrás tuyo.
* **Roguelite**: cada partida es distinta gracias a 12 mejoras, cartas épicas y premios al azar.
* **Progreso permanente**: el Taller convierte tus fragmentos en mejoras que duran para siempre.
* **Jefes y enjambres**: un enjambre cada 32 segundos y un jefe cada 2 minutos.

---

## Capturas

| En plena partida | Subida de nivel |
|---|---|
| ![Partida: el dash deja una estela de ecos que explotan](docs/game.jpg) | ![Elección de mejoras, con dos cartas épicas](docs/levelup.jpg) |
| El dash deja una estela de **ecos** que explotan detrás tuyo. | Elegís 1 de 3 mejoras; las doradas son **épicas** y valen doble. |

| Fin de la partida | Taller |
|---|---|
| ![Pantalla de fin de partida con récord y fragmentos](docs/over.jpg) | ![Taller de mejoras permanentes](docs/shop.jpg) |
| Puntaje, récord, estadísticas y fragmentos ganados. | Con los fragmentos comprás mejoras permanentes. |

---

## Instalación

Requiere **macOS 13 (Ventura) o superior**.

1. Bajá `Prisma-macOS.zip` desde [**Releases**](https://github.com/IngBenichi/Prisma/releases/latest).
2. Descomprimilo y arrastrá `Prisma.app` a la carpeta **Aplicaciones**.
3. La primera vez, hacé **clic derecho → Abrir**. La app no está firmada con una cuenta de desarrollador de Apple, así que macOS pide esta confirmación una sola vez.

## Cómo se juega

Disparás automáticamente al enemigo más cercano. Vos decidís **dónde** estar.

- **Subís de nivel** cada pocos segundos y elegís 1 de 3 mejoras. Hay 12 en total: más proyectiles, cuchillas orbitales, una onda expansiva periódica, críticos y más.
- **Cartas épicas** (doradas): dan el doble de efecto.
- **Combos**: cada eliminación seguida multiplica los puntos, hasta ×3,5. Recibir daño lo corta.
- **Enjambres** cada 32 segundos y **jefes** cada 2 minutos, cada vez más fuertes.
- **Premios** que caen al azar: un **imán** que atrae todos los cristales, una **vida** extra y una **bomba** que limpia la pantalla.
- Al morir ganás **fragmentos** según tu puntaje, nivel y jefes derrotados. Con ellos comprás mejoras permanentes en el **Taller**.

### Controles

| Tecla | Acción |
|---|---|
| `W` `A` `S` `D` / Flechas | Moverse |
| `Espacio` | Dash (invulnerable mientras dura) |
| `Esc` | Pausar |
| `1` `2` `3` / clic | Elegir mejora |
| `R` | Cambiar cartas (si tenés la mejora del Taller) |
| `T` | Abrir el Taller |
| `M` | Música sí/no |
| `⌃⌘F` | Pantalla completa |

## Compilar desde el código

Requiere Xcode o las Command Line Tools.

```bash
git clone https://github.com/IngBenichi/Prisma.git
cd Prisma
./build.sh
```

`build.sh` genera `Prisma.app` universal (arm64 + x86_64) con su ícono.

Para armar el zip distribuible:

```bash
ditto -c -k --sequesterRsrc --keepParent Prisma.app dist/Prisma-macOS.zip
```

## Estructura del proyecto

```
Prisma/
├── Sources/
│   ├── main.swift   # el juego completo: escena, entidades, sonido, música e interfaz
│   └── icon.swift   # genera el ícono de la app
├── docs/            # capturas y GIF de este README
├── dist/            # zip listo para distribuir
└── build.sh         # compila y empaqueta la app
```

## Preguntas frecuentes

**¿macOS dice que la app está dañada o no se puede abrir?**
Es por la firma. Hacé clic derecho sobre `Prisma.app` → **Abrir** → **Abrir**. Si todavía no aparece la opción, corré en Terminal `xattr -dr com.apple.quarantine /Applications/Prisma.app`.

**¿Dónde se guardan el récord y los fragmentos?**
En las preferencias del sistema de tu usuario (`com.benichi.prisma`). Para reiniciar todo, corré `defaults delete com.benichi.prisma`.

---

<p align="center">
  Hecho en Swift con SpriteKit · Sin assets externos · Creado con 🤖 <a href="https://claude.com/claude-code">Claude Code</a>
</p>
