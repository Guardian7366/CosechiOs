# DesignAssets

Assets visuales finales de CosechiOs (estilo Frutiger Aero). Son la fuente para integrarlos en `CosechiOs/Assets.xcassets`.
Esta carpeta está fuera del target de Xcode: no se empaqueta en la app.

| Carpeta | Contenido | Formato |
|---|---|---|
| `AppIcon/` | `AppIcon-1024.png`, `-dark`, `-tinted` (1024², opacos, sin esquinas redondeadas) | RGB |
| `AppIcon/sizes/` | Reducciones del icono claro (20 a 180 px) | RGB |
| `Brand/` | `logo_cosechios` (1024²), `logo_cosechios_wordmark` (1600×600), `launch_background`, `launch_background_dark`, `welcome_background` (1290×2796) | logos RGBA, fondos RGB |
| `Crops/` | 10 cultivos + `crop_placeholder` (1024², <400 KB) | RGBA |
| `Icons/` | `tab_*` 1x/2x/3x (25/50/75 px), negro sobre transparente (template) | RGBA |
| `EmptyStates/` | 6 ilustraciones de pantallas vacías (1024²) | RGBA |

Para no duplicar archivos idénticos, estas reducciones se omiten y se reutilizan al integrar:
- `Icon-40.png` (40 px) = `Icon-20@2x.png`
- `Icon-60@2x.png` (120 px) = `Icon-40@3x.png`
- `Icon-1024.png` = `AppIcon/AppIcon-1024.png`

Integración (hecha): los assets ya están en `CosechiOs/Assets.xcassets` (icono con 3 variantes, 10 cultivos + `crop_placeholder`, `logo_cosechios`, `logo_cosechios_wordmark`, `welcome_background`, `launch_background` con variante oscura, 5 `tab_*` template y 6 `empty_*`). Los nombres usados en código viven en `CosechiOs/AppAssets.swift` y `scripts/check_assets.py` (corre en CI) comprueba que existan. Las reducciones de `AppIcon/sizes/` no se usan: el icono iOS es de tamaño único (1024).
