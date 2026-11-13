# Design — Liquid Glass no Lumen (iOS)

> Data: 2026-10-29 · Revisado em 2026-11-11 (vidro nativo do `cupertino_native_better`) · Par do [PLANO_LIQUID_GLASS.md](PLANO_LIQUID_GLASS.md) · Android permanece Material 3.

## Decisão da etapa 1

| Sinal do sistema | API pública | Uso no Lumen |
|---|---|---|
| Liquid Glass Transparente / Colorido (iOS 26.1) | **Não** (Apple DTS) | O vidro nativo segue o ajuste do sistema sozinho; o app não tem seletor |
| Reduzir Transparência | `UIAccessibility.isReduceTransparencyEnabled` via `SystemSettings.accessibilityFlags` | Nível `solid` |
| Aumentar Contraste | `MediaQuery.highContrast` | Nível `tinted` + borda |
| Reduzir Movimento | `MediaQuery.disableAnimations` | motion off no chrome desenhado pelo Flutter; o vidro nativo segue o sistema |
| Modo escuro | tema | Tint / fill |

## Regra HIG

Vidro só na camada que flutua sobre o conteúdo:

- tab bar (`GlassNavBar`): `CNTabBar`, a `UITabBar` do sistema
- botões circulares (`GlassIconButton`, inclusive os da `GlassAppBar`): `LiquidGlassContainer` circular
- FAB (`LumenFab`): `LiquidGlassContainer` tingido com `#1FAF8A`

Cards e painéis de conteúdo (`GlassSurface`), gavetas (`GlassSheet`), chips (`GlassChip`) e o toast são **sólidos** (`AppColors.cardLight` / `cardDark`). O vidro nativo é uma platform view: num formulário com dezenas de chips ou numa lista ele custa quadros, e uma gaveta translúcida deixaria a barra de abas aparecer através do texto.

## Níveis (`LumenGlassLevel`)

| Nível | iOS 26+ | iOS 17–25 | Borda do desenho Flutter |
|---|---|---|---|
| `clear` | vidro nativo `regular` | cápsula opaca | sutil |
| `tinted` | vidro nativo `regular` tingido com a cor do card (55%) | cápsula opaca | reforçada |
| `solid` | sem vidro: cápsula e botões opacos desenhados pelo Flutter | cápsula opaca | reforçada |

Resolução automática (sem preferência do app): Reduzir Transparência → `solid`; senão Aumentar Contraste → `tinted`; senão `clear`.

## Tipografia e espaço

- Tipografia do sistema, respeitando o `textScaler` que a pessoa escolheu no aparelho.
- Tokens: `AppSpacing`, `AppRadii` (card 24, sheet 36, nav cápsula).
- Cantos: a barra nativa e o vidro do sistema trazem a própria forma; o desenho Flutter usa `BorderRadius` com os raios de `lumenGlassRadius`.

## Cor

- Fundo sage-stone / carvão (`#F2F5F3` / `#141816`).
- Destaque só na ação principal `#1FAF8A`.
- Sem acento de vidro em cards de conteúdo.

## Estados

- Vazio / carregando / erro: mesmo envelope sólido (`GlassSurface` / placeholders).
- Health recusado: chrome e conteúdo usáveis sem inventar dado.

## Navegação (etapa 4)

- Chrome responde ao nível (tinta em `tinted`, desenho opaco em `solid`, borda em `tinted`/`solid`).
- `GlassScaffold`: gradiente curto sob a app bar (borda de rolagem).
- Encolher tab bar ao rolar: ainda fora deste corte — depende de listener de scroll por aba.

## Aparência do vidro (etapa 6, removida em 2026-11-11)

O seletor Seguir sistema · Transparente · Colorido · Sólido e o atalho "Abrir Ajustes do iPhone" saíram de Ajustes. A aparência do vidro é decidida no próprio iPhone (Tela e Brilho › Liquid Glass, Reduzir Transparência, Aumentar Contraste). A chave `noa_glass_level_v1` deixou de ser lida, então uma escolha antiga de "Sólido" não prende o app no desenho opaco.

## Vidro nativo do `cupertino_native_better` (2026-11-11)

O chrome iOS deixou o shader do `liquid_glass_renderer` e a view própria `NativeGlassView.swift`. O vidro agora é o do sistema, pelo pacote `cupertino_native_better` (`^2.6.0`), e só existe do iOS 26 em diante.

| Peça | iOS 26+ | iOS 17–25 ou Reduzir Transparência |
|---|---|---|
| Barra de abas | `CNTabBar` (UITabBar), SF Symbols `clock`, `sun.max`, `pills`, `heart.text.square` em 18 pt, teal na aba ativa | cápsula opaca com o indicador teal, ícones Material |
| Botão circular | `LiquidGlassContainer` circular, ícone Flutter por cima | círculo opaco com sombra |
| FAB | `LiquidGlassContainer` tingido com `#1FAF8A` | pílula teal opaca |
| Chips, cards, gavetas, toast | opacos | opacos |

Gate único: `lumenUsesNativeGlass(context)` em `lumen_glass_style.dart` (versão do iOS lida do aparelho, nunca do `defaultTargetPlatform` dos testes, e nível diferente de `solid`). Testes forçam a versão com `debugLumenIosMajorVersionOverride` e o desenho Flutter com `debugLumenForceFlutterGlass`.

O `CNTabBarRouteObserver` está no `navigatorObservers` do `CupertinoApp`. Ele mede gavetas, seletores e diálogos da rota raiz e tira de cena só o vidro nativo que fica atrás deles, sem o guard manual de antes (`lumenSheetsOpen`).

A barra nativa encosta na borda de baixo: a `UITabBar` já inclui a faixa do indicador de início, e somar essa faixa outra vez a deixava alta demais, por cima do conteúdo. Ela mede a própria altura (97 pt no iPhone 17, com a folga de 14 pt da pílula) em `GlassNavBar.nativeExtent`, e o shell reserva sob as abas essa altura menos a folga, mais 10 pt. A seleção segue a aba de destino (`selectedIndex`), não a posição animada do `PageView`; antes, um toque de Início para Remédios passava a pílula por Dia no meio da animação. O app deixou de pedir `FLTEnableFlutterGPU` no `Info.plist`; o Impeller continua ligado.
