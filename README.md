# PRISMA — Deriva de Neón

Juego arcade roguelite original para macOS, hecho en Swift con SpriteKit. Todos los gráficos, efectos de sonido y la música se generan por código: no usa archivos externos.

![Menú principal de Prisma](docs/menu.jpg)

## Capturas

| En plena partida | Subida de nivel |
|---|---|
| ![Partida: el dash deja una estela de ecos que explotan](docs/game.jpg) | ![Elección de mejoras, con dos cartas épicas](docs/levelup.jpg) |
| El dash deja una estela de **ecos** que explotan detrás tuyo. | Elegís 1 de 3 mejoras; las doradas son **épicas** y valen doble. |

| Fin de la partida | Taller |
|---|---|
| ![Pantalla de fin de partida con récord y fragmentos](docs/over.jpg) | ![Taller de mejoras permanentes](docs/shop.jpg) |
| Puntaje, récord, estadísticas y fragmentos ganados. | Con los fragmentos comprás mejoras permanentes. |

## Descargar y jugar

1. Bajá `Prisma-macOS.zip` desde la sección **Releases** (o desde la carpeta `dist/`).
2. Descomprimilo y arrastrá `Prisma.app` a Aplicaciones.
3. La primera vez: clic derecho sobre la app → **Abrir** (no está firmada con una cuenta de desarrollador de Apple).

Funciona en Macs con Apple Silicon e Intel, macOS 13 o posterior.

## Cómo se juega

Sos un núcleo de neón en una arena invadida por hordas geométricas. Disparás automáticamente al enemigo más cercano: vos te ocupás de moverte, esquivar y juntar cristales.

- **Dash con eco**: el impulso te hace invulnerable y deja minas que explotan detrás tuyo.
- **Subís de nivel** y elegís 1 de 3 mejoras (12 en total, a veces sale una carta **épica** con el doble de efecto).
- **Combos** que multiplican los puntos hasta ×3,5.
- **Enjambres** cada 32 segundos y un **jefe** cada 2 minutos.
- **Premios** que caen al azar: imán, vida extra y bomba.
- **Taller**: con los fragmentos de cada partida comprás mejoras permanentes.

### Controles

| Tecla | Acción |
|---|---|
| WASD / Flechas | Mover |
| Espacio | Dash |
| Esc | Pausa |
| M | Música sí/no |
| ⌃⌘F | Pantalla completa |
| 1 · 2 · 3 | Elegir mejora |
| R | Cambiar cartas (si tenés la mejora del Taller) |

## Compilar desde el código

Requiere Xcode o las Command Line Tools.

```bash
./build.sh
```

Genera `Prisma.app` (universal: arm64 + x86_64) con su ícono. Para armar el zip distribuible:

```bash
ditto -c -k --sequesterRsrc --keepParent Prisma.app dist/Prisma-macOS.zip
```

## Estructura

- `Sources/main.swift` — el juego completo (escena, entidades, sonido, música, interfaz).
- `Sources/icon.swift` — genera el ícono de la app.
- `build.sh` — compila y empaqueta la app.
