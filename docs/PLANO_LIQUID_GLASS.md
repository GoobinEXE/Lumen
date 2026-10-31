# Plano — Liquid Glass no padrão Apple (iOS)

> Data: 2026-10-29 · Escopo: P03 (design system) e §10 do [GDD](GDD.md) · Android continua em Material 3.

## Contexto

- **O ajuste do sistema.** No iOS 26.1 ele era uma escolha binária em **Ajustes › Tela e Brilho › Liquid Glass** (Transparente ou Colorido). No **iOS 27** virou um **controle deslizante** em **Ajustes › Aparência › Liquid Glass**, de "Mais transparente" a "Mais colorido". Os iPhones de teste estão no iOS 27.2.
- **Leitura pelo app (verificado em 2026-10-30):** os headers do SDK `iPhoneOS27.1` (UIKit `UIAccessibility*.h`, `UITraitCollection.h`, interface Swift do SwiftUI) não têm propriedade, trait nem notificação com o valor do controle. O único vidro que acompanha o controle é o nativo (`UIGlassEffect` e os componentes UIKit/SwiftUI). O vidro do Lumen é desenhado pelo `liquid_glass_renderer` dentro do Flutter e não muda com ele.
- **O que o app consegue ler:** Reduzir Transparência (estendendo `ios/Runner/SystemSettingsBridge.swift`), Aumentar Contraste (`MediaQuery.highContrast`), Reduzir Movimento (já usado) e o modo escuro.
- **Vidro no conteúdo:** os cards (`GlassSurface`, papel `LumenGlassRole.surface`) são vidro. As diretrizes da Apple (HIG) reservam o Liquid Glass para a camada de navegação e controles, que flutua sobre o conteúdo — não para o próprio conteúdo. É a correção visual que mais pesa.
- **Antes de começar:** estabilizar e commitar as alterações de tema que ainda estão abertas.

## Etapas

| # | Etapa | Entrega | Modelo |
|---|---|---|---|
| 0 | **Base estável:** `flutter analyze` e `flutter test` sem erros sobre o que já está alterado; commit | ✅ Feito | Haiku 5.5 |
| 1 | **Teste técnico no aparelho (iOS 26.1+):** ver se dá para ler Transparente/Colorido por caminho público; confirmar a leitura de Reduzir Transparência e Aumentar Contraste em tempo real; medir o custo do `liquid_glass_renderer 0.2.0-dev.4`; confirmar build com SDK do Xcode 26 (Liquid Glass nativo no teclado, seletor de hora e folha de compartilhar) | ✅ Sem API pública para o controle no SDK 27.1 (headers conferidos); `accessibilityFlags` (Reduzir Transparência) + `highContrast` no código. Build release linka `sdk 27.1` (`otool`), então teclado, seletores, share e alertas já usam o vidro nativo. Pendente: medir GPU no iPhone 11 em `--profile` e confirmar Reduzir Transparência ao vivo no aparelho | Opus 5.5 (Fable 5.1 se a investigação nativa ficar funda) |
| 2 | **Auditoria HIG e direção de design:** prints das 4 abas e das gavetas, claro/escuro, texto grande. Regra: vidro só em tab bar, app bar, gavetas, FAB e chips; conteúdo em superfícies sólidas; tom de destaque só na ação principal (`#1FAF8A`); cantos concêntricos com o aparelho | ✅ `docs/DESIGN_LIQUID_GLASS.md` (prints no aparelho ainda pendentes) | Opus 5.5 (skills `impeccable`, `apple-design`) |
| 3 | **Nível de vidro como token:** `LumenGlassLevel { clear, tinted, solid }` + provider em `lib/core/theme`. Junta a escolha da pessoa com o que o sistema permite ler: Reduzir Transparência → `solid`; Aumentar Contraste → `tinted` com borda. `lumenGlassSettings` passa a ler o nível. Ponte nativa só estendida, sem canal novo | ✅ Feito (`LumenGlassScope` + provider) | Sonnet 5.5, revisão Opus 5.5 |
| 4 | **Navegação e controles no padrão iOS 26:** tab bar que encolhe ao rolar, efeito de borda de rolagem sob a app bar, gavetas e FAB coerentes com os três níveis | 🟡 Borda de rolagem + níveis no chrome; encolher tab ao rolar pendente | Sonnet 5.5 |
| 5 | **Revisão tela por tela:** Início, Dia, Remédios, Pasta clínica e gavetas. Cards sólidos, hierarquia, Dynamic Type, estados vazio/carregando/erro | ✅ `GlassSurface` sólido globalmente (telas herdaram) | Sonnet 5.5 (paralelo, uma sessão por feature); Haiku 5.5 para strings no `app_pt.arb` |
| 6 | **"Aparência do vidro" nas Configurações:** Seguir sistema · Transparente · Colorido · Sólido, com atalho para o ajuste do iOS. Chave `noa_glass_level_v1`. Só entra se a etapa 1 mostrar que não dá para ler o ajuste do sistema | ✅ Feito | Sonnet 5.5 |
| 7 | **Desempenho:** limitar camadas com refração, `RepaintBoundary`, medir no DevTools em iPhone 13 e XS | 🟡 Surface sem shader; medição no aparelho pendente | Opus 5.5 |
| 8 | **Verificação:** testes de imagem nível × tema × tamanho de texto, prints no simulador, `flutter analyze` e `flutter test` | 🟡 Unit/widget + analyze/test; golden/prints pendentes | Sonnet 5.5; Haiku 5.5 para testes repetitivos |
| 9 | **GDD (P03, §10) e versão `0.3.0`** | ✅ Feito | Haiku 5.5 |

| 10 | **Teste técnico: chrome com vidro nativo.** Para o chrome seguir o controle do iOS 27, a tab bar (e depois a app bar) precisaria ser um `UIGlassEffect` real via `UiKitView` em `lib/core`, com o Flutter desenhando só ícones e rótulos. Medir no iPhone 11: se o efeito nativo amostra o conteúdo do `FlutterView` por baixo, o custo de composição dos platform views e a rolagem a 60 fps. Se falhar em qualquer um, fica o `LumenGlassLevel` com o seletor do app | 🟡 Protótipo pronto atrás de `--dart-define=LUMEN_NATIVE_GLASS=true`: `ios/Runner/NativeGlassView.swift` (`UIGlassEffect`, fallback `UIBlurEffect`), `lib/core/widgets/native_glass_backdrop.dart`, dock em `glass_nav_bar.dart`; `solid` continua no caminho atual. Build profile instalado no iPhone 11 (iOS 27.2) em 2026-10-30. Medido por USB, 45 s de rolagem e troca de aba, eventos `Flutter.Frame`. Nativo: 1.329 quadros, raster média 2,20 ms, p99 5,42, máx 15,9, nenhum acima de 16,7 ms. Shader atual: 1.962 quadros, raster média 3,52 ms, p99 7,81, máx 562, 3 acima de 16,7 ms. Os dois cabem em 60 Hz; o nativo gasta cerca de 37% menos raster no Flutter. O raster não inclui o custo de composição do UIKit, e a quantidade de rolagem variou entre as rodadas. No aparelho, a cápsula nativa refrata o conteúdo do Flutter por trás (confirmado pelo Marcelo em 2026-10-30). **Decisão: chrome nativo no iOS 26+**, com o `liquid_glass_renderer` como fallback no iOS 17–25 e `solid` no caminho opaco atual. Ainda não conferido: a cápsula mudar ao mover o controle Liquid Glass do iOS 27 | Opus 5.5 (Fable 5.1 se disponível) |
| 11 | **Promover o vidro nativo:** dock nativa por padrão no iOS 26+ (a flag `LUMEN_NATIVE_GLASS` sai); indicador de aba e `GlassAppBar` no mesmo material; depois `LumenFab` e `GlassChip`. `GlassSheet` fica no caminho atual, porque form longo precisa de fundo quase opaco. Teste de widget cobre a escolha por versão do iOS e o nível `solid` | 🟡 Dock e `GlassAppBar` nativas no iOS 26+ com "Seguir sistema" (`lumenNativeGlassEligible`, versão lida de `Platform.operatingSystemVersion`; flag removida). Transparente/Colorido escolhidos no app ficam no shader, que honra a escolha; `solid` no opaco. Indicador de aba pintado (posição anima a cada quadro, uma view nativa por quadro custaria). `LumenFab` fica no shader: é teal 82% opaco e o vidro quase não aparece. `GlassChip` fica no paint lite: dezenas por tela, cada vidro nativo é uma view de plataforma. `test/native_glass_backdrop_test.dart` cobre versão, preferência e `solid`. Pendente: conferir app bar e controle do iOS 27 no iPhone | Sonnet 5.5, revisão Opus 5.5 |

## Critério dos modelos

- **Opus 5.5:** arquitetura, design e desempenho, onde errar custa caro (1, 2, 7).
- **Sonnet 5.5:** implementação em volume seguindo regras já definidas (3–6, 8).
- **Haiku 5.5:** trabalho mecânico (commit, strings, testes repetitivos, documentação).
- **Fable 5.1:** opcional na etapa 1, se disponível no plano.

## Perguntar antes (AGENTS.md)

- Criar a chave de preferência `noa_glass_level_v1` (etapa 6).
- Adicionar qualquer dependência nova ao `pubspec.yaml`.

## Fontes

- [MacRumors — iOS 26.1 Liquid Glass toggle](https://www.macrumors.com/2025/10/20/ios-26-1-liquid-glass-toggle/)
- [MacRumors — how to reduce Liquid Glass effects](https://www.macrumors.com/how-to/ios-26-1-reduce-liquid-glass-effects/)
- [Daring Fireball — Clear or Tinted](https://daringfireball.net/linked/2025/10/21/ios-26-1-beta-4-liquid-glass-tinted-option)
- [MacRumors — iOS 27: tone down Liquid Glass transparency](https://www.macrumors.com/how-to/ios-27-tone-down-liquid-glass-transparency/)
- [MacStories — iOS and iPadOS 27 review](https://www.macstories.net/stories/ios-and-ipados-27-review/2/)
- [Apple Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/)
