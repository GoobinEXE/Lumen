# Lumen — Design Document (DD)

> Documento vivo de produto e desenvolvimento.  
> **App:** Lumen (package `noa`)  
> **Versão do doc:** 1.29 · **Data:** 2026-12-28  
> **Stack:** Flutter · Riverpod · SharedPreferences · Apple Health / Samsung Health / Health Connect  
> **Plataformas-alvo:** iOS (primário), Android, Web (parcial)  
> **Referências:** [PRD](PRD.md) (requisitos do protótipo) · telas em `Design/`

---

## Índice

1. [Visão do produto](#1-visão-do-produto)
2. [Identidade e posicionamento](#2-identidade-e-posicionamento)
3. [Público e personas](#3-público-e-personas)
4. [Princípios de design (UX TDAH)](#4-princípios-de-design-ux-tdah)
5. [Arquitetura técnica](#5-arquitetura-técnica)
6. [Mapa de features atuais](#6-mapa-de-features-atuais)
    - [Como ler os IDs e as siglas](#como-ler-os-ids-e-as-siglas)
7. [Modelos de dados](#7-modelos-de-dados)
8. [Fluxos de usuário](#8-fluxos-de-usuário)
9. [Integrações](#9-integrações)
10. [i18n, tema e design system](#10-i18n-tema-e-design-system)
11. [Tasks de desenvolvimento (estado atual)](#11-tasks-de-desenvolvimento-estado-atual)
12. [Roadmap](#12-roadmap)
    - [Pesquisar mais](#pesquisar-mais)
13. [Backlog / features futuras](#13-backlog--features-futuras)
14. [Critérios de aceite e qualidade](#14-critérios-de-aceite-e-qualidade)
15. [Glossário](#15-glossário)
16. [Como atualizar este DD](#16-como-atualizar-este-dd)

---

## 1. Visão do produto

### Elevator pitch

**Lumen** é um companion e prótese executiva offline-first para pessoas com TDAH: além de correlacionar sono, humor e medicação para a terapia, apoia ativamente o dia a dia do usuário com o Raio-X do dia no calendário, controle de gastos de hiperfoco, ferramentas visuais de ritmo e suporte anti-paralisia — tudo com múltiplos perfis de tom de voz 100% humanizados e sem culpa.

### Problema

Pessoas com TDAH enfrentam fricções centrais que o Lumen trata direto (detalhe em [PRD.md](PRD.md)):

- **Inércia e paralisia executiva:** começar uma tarefa custa mais do que a tarefa; uma lista longa piora isso.
- **Time blindness e janela do estimulante:** a queda do efeito chega sem aviso e vira crash de energia; falta percepção da linha do tempo.
- **Gastos impulsivos em hiperfoco:** novos hobbies e hiperfocos geram compras imediatas por dopamina, culminando em rombos no orçamento.
- **Culpa e rigidez de apps tradicionais:** tons professoral/robóticos, sequências quebradas e notificações agressivas levam ao abandono.
- **Amnésia de eventos e viés de recência na consulta:** a sessão resume as últimas 24 horas e perde os 15–30 dias anteriores.

### Solução

Dois pilares complementares no mesmo app:

| Pilar | Componente | O que faz |
|-------|------------|-----------|
| **Prótese Executiva (Dia a Dia)** | **Calendário & Raio-X do Dia** | Calendário do app integrado ao calendário do celular (EventKit no iOS, CalendarProvider no Android) e timeline de 24h. Entra na fase atual |
| | **Gastos impulsivos** | Registro com valor, dia e hora da compra, edição e total por mês. Cooldown e contador de economia ficam para depois |
| | **Acalmar agora** | Exercícios curtos de respiração, dos sentidos e de relaxamento muscular para crise de ansiedade ou estímulo demais |
| | **Ferramentas Visuais de Ritmo** | Curva contínua de energia/foco do dia (`fl_chart`) e checklist tátil de saída ("Cadê minhas coisas?"). Entram na fase atual |
| | **Central de Tarefas & Lembretes** | To-do com alarme persistente (5 min) e modo foco. Entra na fase atual |
| | **Primeiro passo Anti-Paralisia** | Assistente de 3 micro-passos + timer 60s com haptic |
| **Acompanhamento Clínico** | **Check-in** | Humor + foco + energia (gaveta aberta pela linha de humor do Dia) |
| | **Dia** | Linha de humor do Check-in, Foco do dia (tarefa fixada), água, fechamento e pauta; cada bloco grava sozinho |
| | **Medicação & Janela** | Agenda, estoque, tomada/snooze/pular/desfazer, janela de eficácia |
| | **Sono & recuperação** | Histórico Apple Health + correlações acionáveis |
| | **Hub clínico** | PDF, WhatsApp, card visual semanal e anatomia de dias atípicos |

### Não-objetivos (por enquanto)

- O Lumen não faz diagnóstico médico nem prescrição.
- O Lumen não é rede social e não tem feed.
- Coach de produtividade genérico (Pomodoro agressivo, streaks punitivos).
- Conta obrigatória ou login na nuvem: o aplicativo é **100% local, offline-first e privacy-first**. Nenhum dado pessoal, biométrico ou de saúde é enviado para servidores/nuvem do Lumen. Qualquer integração/sincronização ocorre estritamente no aparelho (on-device). A criação de conta não é trabalhada no momento e, se algum dia existir, será sempre 100% opcional.

---

## 2. Identidade e posicionamento

| Campo | Valor |
|-------|--------|
| Nome de produto | **Lumen** |
| Package / código | `noa` |
| Tom de voz | 100% humanizado, empático, sem clichês de IA (perfis selecionáveis) |
| TDAH na interface | Desde 2026-12-06 o texto geral do app não cita TDAH (boas-vindas, Sobre, grupos de remédio, nome do PDF, política de privacidade). A missão continua a mesma; a palavra aparece só onde a pessoa a escolhe: na lista de neurodivergências da ficha e no tipo de TDAH, mostrado só com TDAH marcado. O campo oculto de palavras-chave da loja pode manter o termo |
| Metáfora visual | **iOS:** Apple Liquid Glass do sistema no chrome (`cupertino_native_better`, iOS 26+; níveis `clear`/`tinted`/`solid`), chrome opaco no iOS 17–25; conteúdo em superfícies sólidas (HIG). **Android:** Material 3 nativo (`MaterialApp`, `NavigationBar`, `Card`, `FilterChip`, `AppBar`, `FAB`, `SnackBar`) com tokens Lumen (teal `#1FAF8A`), sem vidro no chrome |
| Cores-chave | Organic Biophilic: teal `#1FAF8A` (primária/CTA), sage/terra `#5F7A6C` (acento), coral `#FF8A5C` (Primeiro passo); fundo sage-stone `#F2F5F3` / carvão `#141816` |
| Ícone | Arte em `lumen.ai`. iOS é o `ios/Runner/Lumen.icon` do Icon Composer, com vidro e luz, sem raster chapado por cima. Android usa essa arte no adaptive icon: fundo `#F6F1DE` no claro e `#16161A` no escuro; o L fica `#3A3A40` no claro e `#F4F1EC` no escuro |
| Assinatura da marca-mãe | “from Prism” com o Monograma “P” V1 num ladrilho squircle Marfim `#F2ECE1` (`PrismSignature`). Aparece no rodapé de Configurações, nas boas-vindas da 1ª abertura e na abertura nativa (iOS `LaunchScreen.storyboard`; Android `windowSplashScreenBrandingImage` no 12+ e `launch_background` antes disso). O símbolo Master 3D não entra no app: o manual Prism o veta abaixo de 48 px e como ícone, e pede substrato Marfim. Cores do feixe pela tabela do manual, em `AppColors.prismSpectrum` |
| Locales | `pt` (fonte), `en`, `es`, `ja` |
| Versão do app | `MAJOR.MINOR.PATCH+BUILD` em `pubspec.yaml`, com pesos por item e MINOR pelo conjunto acumulado; regra e contagem em [CHANGELOG.md](CHANGELOG.md). Atual: `1.3.0 (25)`. A `1.0.0 (20)` foi o primeiro lançamento público, na App Store; a `1.0.2` é a primeira com APK para Android no site do Prism |

### Perfis de tom de voz (humanizados, zero dialeto de IA)

O Lumen elimina qualquer tom robótico, jargões terapêuticos engessados ou positividade tóxica. O app disponibiliza perfis de linguagem selecionáveis, todos com comunicação autêntica e humana:

1. **Despojado:** Super informal, leve, gírias naturais sem forçar (*"E aí, conseguiu ver isso ou tá na correria?", "Tranquilo, fica pra depois"*).
2. **Casual (Padrão):** Conversa próxima e clara, com a seriedade de um app de saúde. Frase completa, vocabulário de uso profissional, sem gíria (*"Dose pulada. O próximo horário continua agendado."*, *"Você pode marcar mais tarde."*).
3. **Não-formal / Neutro:** Direto ao ponto, acolhedor sem intimidade forçada, sem floreios (*"Registro salvo. Siga quando puder"*).
4. **Mais formal:** Sóbrio, respeitoso, claro e sem gírias, mas sem frieza mecânica (*"Atividade remarcada. Avisaremos no próximo ciclo"*).
5. **Voltado para mulheres:** Empático, acolhedor, conectado à vivência e sobrecarga da mulher adulta com TDAH.
6. **Voltado para meninas:** Jovem feminino, leve, dinâmico e acolhedor.
7. **Voltado para meninos:** Jovem masculino, direto, prático e motivador.

> **Regra de Ouro:** Nenhuma frase do app deve parecer gerada por IA ("Seu ritmo é seguro e acolhedor") ou professoral. Comunicação humana de par.

> **Casual, sério e informativo (2026-12-07):** o padrão do app é casual de conversa, sem cair no informal. Notificações, avisos na tela, tutoriais e textos que explicam uma função dizem o que acontece e o que a pessoa pode fazer, em frase completa. Fora do app: "pra", "tá", "bora", "E aí", "toca aqui", "dá pra", "a gente", "rolar". No lugar: "para", "está", "toque", "você pode". Continua sem culpa, sem jargão clínico e sem frase de IA.

> **Fase 0.2 (copy):** a referência é o guia `WP:AISIGNS` da Wikipédia. Aviso de ação (dose, tarefa, permissão) diz o que fazer, sem "respire fundo" nem "quando puder" (ex.: *"Tome agora."*, *"Faça agora ou adie."*). A copy não explica diferença entre plataformas nem detalhe de sistema: cada aparelho vê só o seu caso, e o seletor de nível de aviso mostra só os nomes (Notificação, Em destaque, Alarme), com texto extra apenas quando a permissão falta. Insight descreve o padrão encontrado e uma ação concreta, sem afirmação sobre dopamina ou receptor. Texto em pt-BR usa caixa de frase, não Title Case.

### Nome no código vs. produto

UI, l10n e docs de produto usam **Lumen**, e `pubspec.name` é **noa**. O identificador em iOS, Android e macOS é `dev.prism.lumen`, e o channel do HealthKit é `dev.prism.lumen/healthkit_bridge`.

---

## 3. Público e personas

### Persona A — Marcelo (usuário primário)

Persona de produto do PRD (nome dinâmico na UI via perfil local, `H14`):

- 31 anos, designer de produto, TDAH combinado em acompanhamento.
- iPhone + Apple Watch. Exemplo de estimulante: lisdexanfetamina 30 mg, janela longa (~10 h).
- Esquece a dose, sente a queda do platô no fim da tarde e trava diante de uma lista grande.
- Terapia quinzenal. Quer um resumo objetivo, sem escrever um diário longo.
- Evita campos obrigatórios e qualquer UI que cobre sequência.

### Persona B — Terapeuta / psiquiatra (indireto)

- No protótipo Stitch, a profissional de referência é a Dra. Camila Ramos. No app, nome e telefone ainda são preferência local (`T02`), sem data de consulta.
- Recebe PDF, texto WhatsApp ou card semanal.
- Precisa de padrões (sono REM × paralisia, adesão, sobrecarga sensorial, gatilhos de impulsividade), não de um despejo bruto.

### Persona C — Usuário Android (secundário)

- Mesma UX local; saúde via `HealthAppConnector`. A pessoa escolhe a fonte em Ajustes (Automático, Samsung Health ou Health Connect); o Samsung Health só é usado quando o SDK conecta. Apps OEM (Mi/Huawei/Garmin) → instrução para ligar no Health Connect. SoM / ambiente / meds no app de saúde = no-op ou vazio.

---

## 4. Princípios de design (UX TDAH)

1. **Baixa fricção** — ações principais em 1–2 toques; check-in cabível em bottom sheet.
2. **Sem culpa e 100% humanizado** — copy sem “você falhou”. Pular dose ou hábito cabe numa frase natural e leve (ex: *"Sem estresse, fica pra próxima"*). Sem vermelho de reprovação, sem sermão.
3. **Uma coisa por tela/seção** — home é hub; cada card leva a um job claro.
4. **Visual antes de numérico** — o cérebro com TDAH processa cores, linhas de tendência e gráficos (`fl_chart`) muito melhor do que números soltos e tabelas secas.
5. **Feedback imediato** — haptic no Primeiro passo; snackbars curtos; skeletons em vez de spinners longos.
6. **Offline-first** — SharedPreferences; Health e Calendário são enriquecimento, não bloqueio.
7. **Acessibilidade cognitiva** — contraste alto, tipografia legível, ícones Material consistentes (`AppIcons`).
8. **Glass com propósito** — sheets e CTAs secundários; fundo sólido (sem auras/ruído).

---

## 5. Arquitetura técnica

```
lib/
├── main.dart                 # bootstrap + LumenApp
├── core/                     # tema, i18n providers, widgets, ícones
├── features/
│   ├── home/                 # HomeFichaScreen (Início / painel de leitura)
│   ├── routine_mood/         # check-in, rotina diária, mood repo
│   ├── medications/          # meds + logs + lembretes + efficacy
│   ├── sleep_analytics/      # cards + PatternEngine e Seus padrões
│   ├── state_of_mind/        # modelo/labels/editor (clone Apple)
│   ├── health_sync/          # consent + mirror → Health
│   ├── therapist_export/     # PDF / WhatsApp / share card
│   └── unstuck_assistant/    # Primeiro passo
├── integrations/
│   ├── health/               # HealthService + AppleHealthService
│   └── healthkit_bridge/     # MethodChannel iOS extra
└── l10n/                     # ARB + gen-l10n
```

### Padrões

| Camada | Padrão |
|--------|--------|
| Estado | Riverpod (`Provider`, `StateNotifier`, `FutureProvider`) |
| Persistência | SharedPreferences (JSON maps) |
| Domínio | classes imutáveis + `toMap` / `fromMap` |
| Health | interface `HealthService` → `AppleHealthService` |
| UI | **iOS:** `CupertinoApp` + tema Material engine no `builder` + Liquid Glass no chrome (`GlassSheet` / `GlassNavBar` / `GlassAppBar` / `GlassChip` / `LumenFab`); `GlassSurface` sólido. **Android:** `MaterialApp` + Material 3 visível (mesmos wrappers resolvem para `Card` / `NavigationBar` / `AppBar` / `FilterChip` / `FAB` / `SnackBar`). 4 abas irmãs no `PageView` + `Navigator` aninhado (`LumenShell`). Sem `go_router` (FUT-52) |

### Dependências relevantes

`flutter_riverpod`, `health`, `fl_chart`, `pdf` + `printing`, `share_plus`, `shared_preferences`, `uuid`, `url_launcher`, `flutter_local_notifications`, `intl` / `flutter_localizations`, `cupertino_native_better` (Liquid Glass do sistema no iOS 26+).

---

## 6. Mapa de features atuais

### Como ler os IDs e as siglas

Cada linha das tabelas abaixo tem um **ID de feature**: uma ou mais letras (a área do app) + número com zero à esquerda (o item). Exemplo: **H03** = Home, item 03 → idioma pelo sistema.

Isso **não** é a mesma coisa que:

| Parece com… | Mas é… | Onde vive |
|-------------|--------|-----------|
| **H03** | Feature da Home (idioma do SO) | §6.1 |
| **H3** (sem zero) | Task do Epic H (timeline 24h) | §11 |
| **P01** | Feature de plataforma (i18n) | §6.10 |
| **P0** / **P1** / **P2** | Prioridade (ouro / prata / bronze) | §9 e §12 |
| **C01** | Feature do Check-in (valência) | §6.2 |
| **C1** (sem zero) | Task do Epic C (modelo Medication) | §11 |
| **FUT-21** | Ideia no backlog futuro | §13 |

**Regra prática:** número com dois dígitos (`H03`, `M04`) = feature da §6. Número sem zero (`H3`, `B7`, `J1`) = task de epic na §11. `FUT-*` = ainda não é fase atual. `P0`/`P1`/`P2` = prioridade, não plataforma.

#### Prefixos de feature (§6)

| Prefixo | Significa | Seção |
|---------|-----------|-------|
| **H** | **H**ome (hub principal) | §6.1 |
| **C** | **C**heck-in rápido (mood) | §6.2 |
| **R** | **R**otina do dia | §6.3 |
| **M** | **M**edicações | §6.4 |
| **S** | **S**ono & analytics | §6.5 |
| **SM** | **S**tate of **M**ind | §6.6 |
| **HS** | **H**ealth **S**ync | §6.7 |
| **T** | Hub **t**erapeuta / export | §6.8 |
| **U** | Primeiro passo (**U**nstuck) | §6.9 |
| **P** | **P**lataforma / infra | §6.10 |
| **CAL** | **Cal**endário & Raio-X do dia | §6.11 |
| **EXP** | Gastos impulsivos (**exp**enses) | §6.12 |
| **VIS** | Ferramentas **vis**uais de apoio executivo | §6.13 |
| **TSK** | **T**a**sk**s / lembretes unificados | §6.14 |
| **FUT-** | Backlog **fut**uro (ainda não shipped) | §13 |

#### Prefixo de epic / task (§11)

Na §11 o board usa outra numeração: letra do **epic** + número sequencial sem zero (`A1`, `B7`, `H3`, `J4`). Os epics atuais:

| Epic | Tema |
|------|------|
| **A** | Fundação |
| **B** | Humor & rotina |
| **C** | Medicações |
| **D** | Health & insights |
| **E** | Export clínico |
| **F** | Primeiro passo |
| **G** | Qualidade & release |
| **H** | Calendário e Raio-X |
| **I** | Prótese do dia |
| **J** | Itens desta fase (ciclo, cafeína, picos de FC, bateria mental) |
| **K** | Dia e sono: o dia vira no sono, fechamento e preparo para dormir (Fase 2) |

Cada task da §11 costuma apontar para uma feature da §6 (ex.: task `H3` → feature `CAL03`), mas o texto do ID é outro sistema.

#### Status nas tabelas

| Símbolo | Significado |
|---------|-------------|
| ✅ | Feito |
| 🟡 | Parcial ou nesta fase |
| ❌ | Ausente |
| 🔮 | Futuro (ver §13) |
| 🔎 | Pesquisar mais (método / limiar ainda em aberto) |

#### Outras siglas que aparecem no DD

| Sigla | Significado |
|-------|-------------|
| **PRD** | Product Requirements Document — recorte do protótipo em `docs/PRD.md` |
| **DD** | Design Document, este documento (produto + implementação). Até 2026-12-06 se chamava GDD; commits e planos antigos usam o nome velho |
| **CTA** | Call to action — botão / atalho principal na tela |
| **CRUD** | Create, Read, Update, Delete — cadastro completo |
| **SoM** | State of Mind — modelo emocional estilo Apple Health |
| **HK** | HealthKit (Apple); ex.: `HKStateOfMind` |
| **i18n** | Internationalization — textos em vários idiomas |
| **MVP** | Minimum Viable Product — recorte mínimo usável |
| **E2E** | End-to-end — ponta a ponta (ex.: sync multi-device) |
| **REM** | Rapid Eye Movement — estágio de sono ligado a humor/foco |
| **HRV** | Heart Rate Variability — variabilidade da frequência cardíaca |
| **SDNN** | Tipo de HRV no iOS (desvio padrão dos intervalos NN) |
| **RMSSD** | Tipo de HRV no Android / Health Connect (outra fórmula; não misturar com SDNN) |
| **RHR** | Resting Heart Rate — frequência cardíaca de repouso |
| **dB** | Decibel — intensidade sonora no card de ambiente |
| **PRN** | *Pro re nata* — medicação “quando necessário” |
| **TCC** | Terapia Cognitivo-Comportamental |
| **TEA** | Transtorno do Espectro Autista |
| **TDPM** | Transtorno Disfórico Pré-Menstrual |
| **ASRS** / **PHQ-9** | Escalas clínicas opcionais no backlog (não diagnóstico) |
| **GDPR** | Regulamento europeu de privacidade / exclusão de dados |
| **PDF** / **CSV** / **JSON** | Formatos de export |
| **UI** / **UX** | Interface / experiência do usuário |
| **FC** | Frequência cardíaca (ex.: picos depois da dose no Epic J) |

Termos de produto (Check-in, Primeiro passo, Mirror, Foco do dia…) estão no [§15 Glossário](#15-glossário).

### 6.1 Início (ficha viva / hub)

Shell: **Início · Dia · Remédios · Pasta clínica** (4 abas; sem quinta). O Início é o painel de leitura (`HomeFichaScreen`): mostra o dia, o sono, a bateria mental (VIS03), a curva de energia e foco (VIS01) e os últimos dias, e cada card leva ao lugar onde a coisa se faz. Meus dias abre na pilha do Início (`openRoutineCalendarScreen`); a Central de Tarefas abre na pilha do Dia (`openTasksHub`). Pasta clínica é a 4ª aba (`openClinicalFolderScreen`). As regras de pilha estão no §10. Protótipo: `Design/Stitch/new/in_cio_hub_pessoal_ficha_viva/`.

| ID | Feature | Status | Arquivo-chave |
|----|---------|--------|---------------|
| H01 | Saudação + subtítulo + avatar | ✅ | `home_ficha_screen.dart` |
| H02 | Tema claro/escuro/sistema | ✅ | `SettingsSections` em Ajustes |
| H03 | Idioma pelo sistema | ✅ | atalho em Ajustes abre o idioma do SO / do app |
| H04 | CTA Check-in | ✅ | única porta: linha de humor na aba **Dia**, que abre `CheckInSheet` |
| H05 | CTA Primeiro passo | ✅ | só na aba **Dia** (linha “Primeiro passo” → `UnstuckSheet`) |
| H06 | Atalho Rotina / Foco do dia | ✅ | card no Início com o Foco atual e X de Y tarefas → aba Dia na raiz |
| H07 | Card Medicações (resumo do dia) | ✅ | card no Início → aba Remédios |
| H08 | Card Sono | ✅ | `SleepDashboardCard` no Início |
| H09 | Card Recuperação | ✅ | `RecoveryDashboardCard` no Início; o estado vazio tem o botão de conectar |
| H10 | Pasta clínica (export) | ✅ | `ClinicalFolderScreen` — 4ª aba via `openClinicalFolderScreen`; período, notes, WhatsApp/card/PDF |
| H11 | Insights “Seus padrões” | ✅ | card no Início com o padrão mais forte, os dias comparados e a confiança; o toque abre Seus padrões (S12). Sem comparação feita, o card diz o que falta, sem afirmar que não há diferença |
| H12 | Lista entradas recentes (mood) | ✅ | seção Meus dias do Início, com Ver calendário; tap abre DayDigest; vazio tem o botão Fazer check-in |
| H13 | Pull-to-refresh | ✅ | Início (sono / recuperação / mood) |
| H14 | Perfil / nome dinâmico | ✅ | avatar no cabeçalho do Início → `ProfileScreen` (Perfil), por cima das abas e sem a barra de navegação. Ordem: cartão do perfil (toque edita), Seu acompanhamento (`CareContext`: neurodivergências declaradas, situação, tipo de TDAH informado pelo profissional só com TDAH marcado, desde, anotação; texto diz que o Lumen não diagnostica), Seu ritmo (`DailyRhythm`: acorda, dorme, sono previsto, dias de trabalho ou estudo) e, por último e discreta, a linha de tempo com o Lumen (`LumenUsage`: desde quando e dias com registro, sem meta nem sequência). Cada card abre a própria gaveta (`profile_sections.dart`). Foto do perfil (`profile_photo.dart`, `ProfilePhotoService`, pacote `image_picker`): tocar no avatar abre a gaveta com galeria (seletor do sistema, sem permissão), câmera (aviso do app antes do pedido do sistema, só na primeira vez) e remover; acesso negado mostra aviso com Abrir ajustes. O arquivo fica em `Documents/profile_photo/` e o perfil guarda só o nome (`photoFileName`); no Android, foto tirada com o app fechado pelo sistema é recuperada na abertura. Aparece no Perfil e no avatar do Início; não vai para PDF nem WhatsApp. Nenhum app de saúde expõe foto de perfil |
| H15 | Hub de configurações | ✅ | `SettingsScreen` (Ajustes), aberto pela engrenagem do Perfil, também sem a barra de navegação |
| H16 | Contatos profissionais (múltiplos) | ✅ | `CareContact` / `noa_care_contacts_v1`; papéis terapeuta/psicólogo/psiquiatra/outro; moram na Pasta clínica (`CareContactsSection`) |

### 6.2 Check-in (mood)

Nome único na UI: **Check-in**. Não existe "micro check-in" como produto. A única porta é a linha "Como você está agora?" da aba **Dia**: a carinha tocada abre `CheckInSheet` (`CheckInForm` numa `GlassSheet`) com o humor marcado, e nada grava até o botão "Salvar check-in". Abrir o Dia ou mexer em água e tarefas não cria `MoodEntry`. O check-in de fechamento (C12) usa a mesma gaveta e tem duas portas próprias: a linha "Fechar o dia", logo abaixo da linha de humor, e o aviso de fechamento.

O Salvar (`saveCheckIn`, `day_cards.dart`) marca a dose devida, grava o `MoodEntry` e abre um card do dia (`RoutineSnapshot`) com o SoM, a água, o Foco e as tarefas feitas, com o mesmo timestamp. O SoM do card é a fonte canônica: `DayDigest.latestStateOfMind` lê só dos cards, nunca deriva SoM de `MoodEntry`. Health recusado não bloqueia o save local. Antes da versão 0.6.0, o botão "Salvar o dia" criava um `MoodEntry` com valores padrão mesmo sem check-in; esses registros antigos continuam no histórico.

O registro mostra a palavra do botão tocado (Muito mal, Pesado, Neutro, Bem, Excelente) no card do Dia, em Meus dias e no PDF (`checkInValenceLabel`). Estado emocional vindo do app Saúde mantém a escala de lá.

| ID | Feature | Status | Notas |
|----|---------|--------|-------|
| C01 | Valência 1–5 | ✅ | |
| C02 | Estado de foco (4) | ✅ | focused / hyperfocus / scattered / paralyzed |
| C03 | Energia (5) | ✅ | drained → hyper |
| C04 | Toggle medicação tomada | ✅ | segue as doses de hoje: vem ligado quando alguma dose foi tomada; ligado sem dose tomada, o Salvar marca a dose devida (vencida ou que vence na próxima hora) em `MedicationLog` e a linha abaixo dos chips diz qual. `MoodEntry.tookMedication` guarda o valor do momento (Fase 1, etapa 1.5) |
| C05 | Toggle overload sensorial | ✅ | |
| C06 | Labels emocionais (State of Mind) | ✅ | busca + chips multilíngues |
| C07 | Nota livre opcional | ✅ | |
| C08 | Persistência local | ✅ | `MoodRepository` |
| C09 | Espelho automático no Apple SoM | ✅ | check-in e rotina espelham via `RoutineHealthMirror` (iOS 18+; Android só local); SoM canônico do dia = snapshot (ver nota acima) |
| C10 | Cafeína e álcool | ✅ | chips no Check-in, gravados em `MoodEntry.intakeTags` e mostrados no DayDigest (J2). Sem dose nem quantidade |
| C11 | Lembretes de check-in | ✅ | Ajustes › Lembretes (`CheckInRemindersSection`, `noa_checkin_reminders_v1`, desligado por padrão), em dois modos. **Ao longo do dia:** horários fixos (padrão 12:30 e 19:30, até 6) e 0 a 3 sorteados por dia entre 30 min depois de acordar e 1 h antes de dormir, pelo ritmo do Perfil (sem ritmo, 09:00–21:00), com 1 h ou mais entre um e outro; o sorteio usa a data como semente. **Uma vez por dia:** só o aviso de fechamento. Nos dois modos chega o aviso de fechamento do dia (C12) no horário escolhido: Ao acordar (30 min depois da hora de acordar, fecha o dia anterior), Depois do jantar (20:30), Antes de dormir (30 min antes da hora de dormir, padrão) ou Outro horário. Aviso comum que cairia depois do fechamento não é agendado; dia já fechado não recebe aviso. Nível Notificação ou Em destaque. Planeja 3 dias e replaneja na abertura, na volta ao app e ao salvar um fechamento. O toque abre o Dia, na linha de humor ou, no aviso de fechamento, na gaveta do fechamento. Lembrete comum a menos de 1h30 do último check-in é pulado; salvar um check-in replaneja a fila |
| C12 | Check-in de fechamento do dia | ✅ | o mesmo `CheckInForm` com a pergunta "Como foi o dia no geral?" e sem o chip de remédio. Grava `MoodEntry.isDayClosing` com o dia do Lumen (P14) e, quando o dia é hoje, um card com o SoM do tipo humor do dia (`dailyMood`), espelhado no app Saúde; o fechamento de ontem fica só no Lumen. No Dia, abaixo da linha de humor, "Fechar o dia" aparece a partir das 18:00 (ou 3 h antes da hora de dormir, se for mais cedo) e de madrugada; de manhã, se a noite passou sem fechamento e houve check-in no dia anterior, a linha vira "Fechar ontem". Dia fechado mostra a hora do fechamento. O fechamento aparece no resumo do dia, em Meus dias e no PDF com o rótulo Fechamento do dia (`day_closing.dart`, `day_closing_line.dart`) |
### 6.3 Rotina do dia

| ID | Feature | Status | Notas |
|----|---------|--------|-------|
| R01 | **Foco do dia** (nome de UI; “âncora” = sinônimo técnico) | ✅ | título da tarefa **fixada** no Dia, gravado no toque no registro do dia (`mainFocusAnchor`; sem TextField livre). Tarefa renomeada, apagada ou fora de hoje deixa de ser o Foco. Copy: “Foco do dia” com F maiúsculo, dica `dayFocusEmptyHint` no Dia, “Sem Foco do dia” no export |
| R02 | Check-in na aba Dia | ✅ | linha de humor abre `CheckInSheet`; grava MoodEntry + card do dia com SoM (ver §6.2) |
| R03 | Checklist do dia | ✅ | aba Dia mostra só tarefas do período vigente; CRUD na Central de Tarefas (pilha do Dia) |
| R04 | Água (copos) | ✅ | − e + gravam no toque no registro do dia (`mergeTodayDayState`, sem card); zera só na virada do dia |
| R05 | Toggle medicação prescrita | ❌ | saiu na versão 0.6.0: a adesão vem de `MedicationLog`. O campo `tookPrescribedMedication` fica no modelo, e a linha saiu do card, do export e do evento |
| R06 | Notas para o terapeuta | ✅ | gaveta `RoutineNotesSheet`, com Salvar nota próprio |
| R07 | Reflexão noturna | ✅ | gaveta `RoutineNotesSheet`, junto com a pauta |
| R08 | Cards do dia + toast | ✅ | Salvar check-in e Salvar nota gravam um card com hora cada; água, tarefa e Foco gravam no toque, sem card |
| R09 | Mirror Health (água, mindfulness, SoM) | ✅ | se sync habilitado; a água vai ao app de saúde pelo contador do dia, cerca de 3 s depois do último toque, sem repetir copo. A API só escreve: um − não apaga copo já enviado. Volta (Fase 2): abaixo do contador, a linha "Outros apps hoje" mostra litros de água e minutos de atenção plena gravados por outros apps; recarrega na volta ao app |
| R10 | Preferências de micro-hábitos default | ✅ | `micro_habits_prefs.dart` |
| R11 | Linha do tempo do dia | ✅ | cards por hora no Dia e no DayDigest |

### 6.4 Medicações

| ID | Feature | Status | Notas |
|----|---------|--------|-------|
| M01 | CRUD medicamento | ✅ | qualquer remédio pode ser cadastrado. Catálogo (`medication_catalog.dart`): Venvanse, Ritalina, Ritalina LA, Concerta, Melatonina, Circadin, Zolpidem, Clonazepam, Escitalopram, Sertralina, Fluoxetina, Atentah e Bupropiona, cada número conferido na fonte citada (bula FDA/EMA, MHRA ou estudo publicado) e um tipo de efeito: por dose (um ou dois picos e, só quando a fonte informa, início, duração e atraso com comida) ou contínuo (o que a fonte diz sobre o tempo de resposta). Dado que a fonte não dá fica vazio e a tela diz isso. O app não sugere dose nem instrução própria; lembrete de remédio de dormir começa às 22:00. Outra liberação do mesmo princípio ("Stilnox CR") fica como remédio livre. Instrução de uso da bula quando existe (Circadin, zolpidem). Os atalhos do cadastro filtram pelo nome digitado. Nome digitado liga ao catálogo; "Cadastrar como remédio livre" desliga. Remédio livre não mostra efeito e tem grupo opcional (TDAH, humor e ansiedade, sono, outro). A duração da bula pode ser ajustada por pessoa e os picos escalam junto. Remédio salvo antes do campo liga pelo nome. Editar na lista; vários horários; dias seguem a semana toda. O estoque fala em cápsulas, comprimidos ou doses conforme a forma (`medicationUnitsLabel`) |
| M02 | Logs do dia (gerar a partir da agenda) | ✅ | cria a dose que falta e tira o log do remédio apagado; tomada, pulada e adiada continuam após `_alignDayLogs` e resume. Fase 0.6 (multi-dose por slot): editor de `scheduledTimes` (adicionar/remover/editar com seletor do sistema, ordem cronológica, horário repetido recusado com aviso); um card e um log por ocorrência do dia; copy de pular cita o horário (“Pular a dose das {time}”) e diz que só aquela dose fica pulada; curva de eficácia por dose tomada; adesão por slot independente (tomar/pular/adiar não mexe nas outras doses do mesmo remédio), coberta por `test/medication_multi_dose_test.dart` e `test/next_dose_occurrence_test.dart` |
| M03 | Marcar tomado / pular / snooze | ✅ | dose tomada ou pulada por engano tem Desfazer no card: volta a pendente e devolve o estoque; dose vinda do app Saúde não. Dose tomada ou pulada antes da hora cancela o aviso, o alarme do iPhone, o adiamento e a pergunta "Já tomou?" daquele horário no dia, e o card diz isso; desfazer traz o aviso de volta. As outras doses e as semanas seguintes continuam |
| M04 | Janela de eficácia (pico / crash) | ✅ | só para remédio do catálogo que age por dose (`EfficacyWindow.fromProfile`; Ritalina LA mostra os dois picos e o trecho entre eles). Remédio contínuo mostra a constância dos últimos 7 dias e a semana de uso (`continuousUseOf`); remédio livre não mostra efeito. No card da dose tomada: uma frase com a fase e a hora que importa (começando, no pico até, diminuindo, acabou) e uma linha fina com a faixa do pico e o ponto de agora (`EfficacyWindow.phaseAt`). O topo de Remédios mostra o resumo do dia (tomadas de quantas, próxima dose, um trecho por dose) no lugar da curva desenhada. Pico fica dentro da janela, inclusive em 4 h. Na última hora da duração cadastrada, a barra diz o horário do fim e sugere lanche leve e água (`EfficacyWindow.isEnding`, sem notificação; Fase 1, etapa 1.8) |
| M05 | Alerta de refil | ✅ | threshold; o aviso tem o botão Pedir receita, que abre o WhatsApp do psiquiatra (ou o seletor de contatos, ou o compartilhar do sistema sem contato) com nome, dosagem e doses restantes (Fase 1, etapa 1.7) |
| M06 | Importar meds do Apple Health | ✅ | bridge `readMedications` |
| M07 | Doses do app Saúde → Lumen | ✅ | só leitura: a API de Medicamentos não aceita escrita de terceiros. `mergeHealthDoses` encaixa a dose no horário agendado do Saúde, não muda dose marcada no Lumen, atualiza dose pendente ou adiada e desconta estoque uma vez; card e DayDigest mostram a origem (Fase 1, etapa 1.3) |
| M08 | Notificações locais | ✅ | um aviso por horário na semana; Tomar e Adiar, inclusive com o app fechado; o toque abre Remédios. Nível por remédio (`ReminderLevel`, padrão **Alarme**; ver §9.6) |
| M10 | Confirmar a dose | ✅ | opção por remédio (`Medication.confirmDose`, padrão ligado no nível Alarme). O aviso mostra **Vou tomar** e Adiar: o toque silencia sem marcar e grava `MedicationLog.acknowledgedAt`. Depois de 10, 20 e 30 minutos chega "Já tomou {nome}?", com Tomei e Ainda não; Ainda não recomeça a série, sem resposta ela para. Tomar no app ou pular cancela as perguntas. No iOS 26+ o botão de parar do alarme do sistema também vira Vou tomar. Card e Início mostram a dose esperando confirmação; a adesão do export só conta dose confirmada |
| M09 | Vincular med local ↔ concept Apple | ✅ | seção App Saúde no editor (iOS 26+): lista os remédios liberados para o Lumen (`requestPerObjectReadAuthorization` só por toque), um conceito por remédio local, desvincular limpa os campos. O import da aba Remédios usa a mesma leitura (Fase 1, etapa 1.2) |
| M11 | Remédio de dormir segue a hora de dormir | ✅ | no editor, só para remédio do grupo sono: "Seguir a hora de dormir", com quando tomar (na hora, 15, 30 ou 90 min, 1 h ou 2 h antes). O remédio fica com um horário só, que muda junto com a hora de dormir do Perfil (ao salvar o ritmo, em Ajustes e na abertura do app). Ponto de partida pela bula: Circadin 1 h antes (a fonte diz 1 a 2 h), zolpidem na hora; sem instrução da fonte, na hora. Remédio novo do grupo sono já nasce seguindo quando o Perfil tem hora de dormir; sem ela, o lembrete começa às 22:00 como antes. Campo opcional `Medication.bedtimeOffsetMinutes`: remédio salvo antes do campo continua com horário fixo Se a hora de dormir muda depois de a dose ser tomada, o registro acompanha a noite, inclusive cruzando a meia-noite |

### 6.5 Sono & analytics

| ID | Feature | Status | Notas |
|----|---------|--------|-------|
| S01 | Histórico sono 14 dias | ✅ | a noite que cruza a meia-noite conta no dia em que a pessoa acorda |
| S02 | Card última noite (estágios, score) | ✅ | REM/deep/light |
| S03 | Déficit sono / REM flags | ✅ | domínio `SleepRecord` |
| S04 | Recuperação (HRV, RHR, passos, exercício) | ✅ | |
| S05 | Ambiente (luz, dB ambiental/fones) | ✅ | iOS bridge |
| S06 | Gráficos (`fl_chart`) | ✅ | nos cards |
| S07 | Comparação de dias com e sem um fator | ✅ | `PatternEngine` ([FASE_3.md](FASE_3.md)): 12 regras sobre sono, HRV, passos, luz, som, exercício, dias de trabalho, álcool e cafeína. Cada dia do Lumen conta uma vez; padrão exige 10 dias, 3 de cada lado, 20 pontos de diferença e o teste exato de Fisher corrigido pelas outras comparações do período |
| S08 | Insights acionáveis na home | ✅ | uma ação por padrão; textos no ARB, nos quatro idiomas |
| S09 | Preparo para dormir | ✅ | Ajustes › Lembretes › Preparo para dormir (`BedtimeSection`, `noa_bedtime_v1`, desligado por padrão): hora de dormir do Perfil (editável ali; é o mesmo campo), começo do preparo 30, 45, 60 (padrão) ou 90 min antes e nível Notificação ou Em destaque. O aviso (`BedtimeReminderService`, canais `bedtime_reminders` / `bedtime_reminders_alert`) planeja 3 dias e abre o Dia. Do começo do preparo até o dia do Lumen virar, o Dia mostra o bloco "Preparar para dormir" (`WindDownCard`) acima do check-in: luz baixa, telas de lado e despertador ligado marcados no toque (`noa_wind_down_v1`, zera no dia seguinte); remédio de dormir marcado pela dose tomada (o toque abre Remédios) e Fechar o dia pelo check-in de fechamento (C12). Nenhum aviso depois da hora de dormir |
| S10 | Hora planejada e hora real | ✅ | no card de Sono (`BedtimePlanSummary`), com hora de dormir no Perfil: a hora em que a pessoa dormiu na última noite ao lado da planejada e, com 3 noites ou mais nos últimos 7 dias, quantas ficaram até 30 min do planejado. A noite conta no dia em que começou |
| S11 | Sinais de sono do aparelho | 🟡 | dizem ao dia do Lumen (P14) quando a pessoa dormiu e acordou, também sem relógio. iPhone: tempo "Na cama" do app Saúde (`HealthService.getInBedIntervals`, mesma permissão de sono), Filtro de Foco "Sono no Lumen" no Foco Sono e os atalhos Preparar para dormir, Fechar o dia e Fui dormir, para o Relaxar e o app Atalhos (App Intents em `ios/Runner/SleepSignalsBridge.swift`). Android: detecção de sono do Google Play Services (`play-services-location` 21.4.0, permissão Atividade física; `SleepDetection.kt`, `SleepSegmentReceiver.kt`) e, no Android 15 ou mais novo, o modo "Hora de dormir do Lumen" (API de Modos, acesso Não perturbe; `BedtimeMode.kt`), que liga Não perturbe, tons de cinza e tema escuro da hora de dormir à de acordar. Os sinais chegam pelo canal `dev.prism.lumen/sleep_signals` (sem leitura de app de saúde), ficam em `noa_sleep_signals_v1` por 14 dias, e a noite mais recente de 3 h ou mais vira o último sono (`noa_last_sleep_v1`). Ajustes › Lembretes › Sinais de sono do aparelho mostra só o caso do aparelho. Builds de iOS e Android passam; falta o teste num celular |
| S12 | Tela Seus padrões | ✅ | na pilha do Início (`openPatternsScreen`): período de 14, 30 ou 90 dias (`noa_patterns_period_v1`, padrão 30), um card por padrão com a frase, as barras com e sem o fator, dias comparados, confiança (Sinal inicial ou Padrão consistente) e uma ação; abaixo, as comparações ainda sem padrão. "Como o Lumen compara" explica o método |

**Regras de comparação:** pouco REM, noite curta, dormir depois do planejado, HRV baixa e poucos passos contra dias difíceis; pouca luz do dia contra humor baixo; som alto e dia de trabalho contra sobrecarga sensorial; noite de 7 horas e exercício contra dias bons; álcool contra REM; cafeína à tarde contra noite curta. Noite em que o aparelho não mede REM não conta como déficit, nem nos padrões nem no resto do app.

### 6.6 State of Mind

| ID | Feature | Status | Notas |
|----|---------|--------|-------|
| SM01 | Modelo alinhado HKStateOfMind | ✅ | kind, valence −1…1, labels, associations |
| SM02 | Labels + associations localizados | ✅ | `state_of_mind_*.dart` |
| SM03 | Editor na rotina | ✅ | |
| SM04 | Leitura histórico Apple | ✅ | bridge |
| SM05 | Escrita Apple | ✅ | mirror + bridge |
| SM06 | Merge “mais recente vence” | ✅ | |

### 6.7 Health Sync

| ID | Feature | Status | Notas |
|----|---------|--------|-------|
| HS01 | Consent sheet explicativo | ✅ | |
| HS02 | Request permissions | ✅ | iOS: um pedido só pela `HealthKitBridge` (tipos do plugin `health` + estado emocional, luz do dia e som), resposta na thread principal; dois pedidos seguidos travavam o Conectar numa instalação nova (2026-10-31). Erro do SDK fecha a gaveta como recusa. Android: plugin / Samsung |
| HS03 | Flag sync enabled (prefs) | ✅ | |
| HS04 | Mirror água / mindfulness / SoM | ✅ | |
| HS05 | Health Connect Android completo | ✅ | connector genérico + exercício/mindfulness workout + rationale |
| HS06 | Onboarding sync no primeiro uso | ✅ | intro 1ª abertura + consent Health |
| HS07 | Samsung Health Data SDK + seletor | 🟡 | Data SDK 1.1.0 (`android/app/libs/samsung-health-data-api-1.1.0.aar`, gson, coroutines, parcelize; `tools:overrideLibrary` mantém o minSdk 26 e a ponte só roda no Android 10+). `SamsungHealthBridge.kt` lê sono com estágios, passos, exercício e perfil; FC de repouso e HRV não existem no SDK e vêm do HC. Escrita fica no HC (gravar no Samsung Health pede parceria). Ajustes › Fonte dos dados de saúde (`HealthSourceSection`, card com `GlassChip` no padrão do Tema; todo Android, porque o Samsung Health instalado por fora da loja num celular de outra marca pode não aparecer para o sistema): Automático / Samsung Health / Health Connect em `noa_android_health_source_v1`. Automático só tenta o Samsung com o app visível, uma vez, 4 s. Samsung Health escolhido à mão tenta o SDK mesmo sem o pacote visível (o SDK diz se o app falta), em até três tentativas de 6, 10 e 15 s; só repete quando a falha é falta de resposta, não quando falta liberação, versão ou configuração (`SamsungConnectPolicy`). Sem conexão, os dados vêm do Health Connect e o Lumen tenta o Samsung de novo na próxima leitura depois de 1 minuto, no Tentar de novo e na volta de Abrir Samsung Health. O card mostra o motivo, inclusive "não respondeu a tempo" com a dica de liberar a inicialização automática, e Copiar detalhes técnicos (aparelho, versões, código de erro do SDK). O card diz a fonte lida agora e por que o Samsung não conectou (sem liberação, versão antiga, cadastro pendente, desativado, sem resposta), com Abrir Samsung Health quando abrir resolve. Trocar de fonte com a sincronização ligada pede a permissão da fonte nova e recarrega sono e recuperação. O Dart espera cada tentativa mais 2 s de folga; passou disso, conta como falta de resposta. A noite do Samsung é montada no Dart (`SamsungSleepMapper`, com teste). Sem o Samsung, a gaveta de consentimento ensina a ligar Samsung Health › Configurações › Health Connect. Falta: parceria Samsung (package + SHA-256 do certificado de assinatura do Play) para a leitura sair do developer mode, e teste em aparelho real |

### 6.8 Pasta clínica (export)

4ª aba do shell: **Pasta clínica** (`ClinicalFolderScreen`, via `openClinicalFolderScreen`): o que se leva para a sessão, com os profissionais no topo (`CareContactsSection`, fora do carregamento dos dados de saúde) e o material exportável abaixo. O perfil biométrico fica em `ProfileScreen` (avatar do Início).

| ID | Feature | Status | Notas |
|----|---------|--------|-------|
| T01 | Hub com preview card semanal | ✅ | `ClinicalFolderScreen` |
| T02 | Contatos profissionais (prefs) | ✅ | `CareContact` multi; Escolher dos contatos abre o seletor do sistema (sem permissão de agenda; no iPhone pela ponte `ContactPickerBridge.swift`, canal `dev.prism.lumen/contact_picker`, onde contato com um número volta no primeiro toque e com vários abre a ficha para tocar no número; no Android pelo pacote `flutter_native_contact_picker`) e salva o número com o código do país; migra `noa_therapist_phone_v1`; editáveis na Pasta clínica, ordenados pela próxima consulta. Data da próxima consulta opcional (`nextAppointment`), escolhida com os seletores do sistema; aparece no contato e, a mais próxima, no topo da Pasta clínica (Fase 1, etapa 1.6). Com repetição (T10), a data guardada é a primeira da série e a tela mostra a próxima |
| T03 | Enviar resumo WhatsApp | ✅ | picker de contato + fallback clipboard |
| T04 | Compartilhar card imagem | ✅ | `ShareCardExporter` |
| T05 | Relatório PDF (preview + print/share) | ✅ | `TherapistPdfGenerator` — estilos Clínico/Lumen (`noa_pdf_style_v1`); share na Pasta clínica e no preview (`Printing.sharePdf`); Noto Sans embutida |
| T06 | Incluir sono, mood, recovery, insights | ✅ | PDF, WhatsApp e card. Os padrões vão com os dias, a confiança e o período da comparação (30 dias quando o resumo é de 7 ou 14); álcool e cafeína ficam só no aparelho. Sem noite lida do app de saúde, os três dizem "Sem dados de sono", sem média zero nem alerta de REM; horas usam o separador decimal do idioma |
| T07 | Nome do paciente configurável | ✅ | `UserProfile.name` |
| T08 | Período custom (7/14/30) | ✅ | chips na Pasta clínica; sono e recuperação leem o período inteiro (30 dias pede de novo ao app de saúde) |
| T10 | Avisos de consulta | ✅ | no editor do profissional, abaixo da data: Repete (não repete, todo dia, toda semana, a cada 2 semanas, todo mês; `CareContact.appointmentRepeat`) e Avisos (`appointmentReminder`: na véspera, no mesmo horário; no dia 15 min, 30 min, 1 h ou 2 h antes, ou sem aviso; nível do `ReminderLevelPicker`). Padrão da avulsa: véspera e 30 min; da fixa: só 15 min. Mensal no dia 31 cai no último dia do mês curto. `AppointmentReminderService` agenda as duas próximas ocorrências de cada contato e replaneja ao salvar, na abertura e na volta ao app; Alarme no iOS 26+ usa o AlarmKit (grupo `appointment`). O toque abre a Pasta clínica. Uma consulta por profissional: exame avulso entra como contato Outro |
| T09 | Adesão real de dose no export | ✅ | `doseAdherenceForPeriod` conta tomadas, puladas e sem registro por remédio a partir de `MedicationLog`; dose futura e dia sem log não entram. WhatsApp e PDF ganham a seção Doses, o card mostra o total; com dose registrada, a contagem do Check-in sai do export (Fase 1, etapa 1.1) |
| T11 | Detalhe de cada bloco do card | ✅ | na Pasta clínica, tocar num bloco do card abre `ClinicalDetailScreen` na pilha da aba (`openClinicalDetail`): sono, check-ins, travou, bom foco, sobrecarga sensorial, doses, medicação do check-in, HRV, padrão e rotina, com gráfico e tabela. Período de 7, 14 ou 30 dias compartilhado com a pasta (`clinicalPeriodDataProvider`), com os mesmos números do bloco. Dia sem leitura é lacuna; o toque num dia abre o resumo dele. Notas seguem "Ocultar notas íntimas". A imagem compartilhada não muda |

### 6.9 Primeiro passo (Unstuck) e Acalmar agora

Até a versão 1.2 a ferramenta se chamava Des-Trava. O nome mudou em 2026-12-28 porque dava a entender que era para crise de ansiedade, que agora tem ferramenta própria (U08). O código, as chaves salvas e os ids mantêm `unstuck`.

Entrada só na aba Dia (linha discreta). Protótipo: `Design/Stitch/new/des_trava_resgate_anti_paralisia/`.

| ID | Feature | Status | Notas |
|----|---------|--------|-------|
| U01 | Bottom sheet glass | ✅ | badge “Modo resgate” |
| U02 | 3 micro-passos sequenciais | ✅ | |
| U03 | Timer 60s + orb animada | ✅ | a contagem segue o relógio, então sair do app e voltar não atrasa o minuto; a sessão conta como concluída quando chega a zero |
| U04 | Haptic + snack de conclusão | ✅ | |
| U05 | Passos por situação e passos da pessoa | ✅ | quatro situações (Não consigo começar, Perdi o foco, Estímulo demais, Estou sem energia), cada uma com dois passos e o minuto. O check-in das últimas 4 horas sugere a situação e a pessoa troca com um toque. Os passos 2 e 3 citam a tarefa em foco e o próximo micro-passo, menos em Estímulo demais. Em Ajustes › Primeiro passo a pessoa escreve os próprios passos 1 e 2 (`noa_unstuck_steps_v1`) |
| U06 | Histórico da semana e aviso de inércia | ✅ | cada abertura vira `UnstuckSession` (`noa_unstuck_sessions_v1`); a linha do Dia diz quantas vezes foi usado nos últimos 7 dias. Depois das 14 h, com menos de 2.000 passos lidos hoje, a mesma linha sugere uma volta curta (sem notificação; sem passos lidos, sem aviso) |
| U07 | Passo que vira tarefa diária | ✅ | no fim do minuto, "Repetir um passo todo dia" cria uma tarefa diária sem horário na Central de Tarefas, sem duplicar |
| U08 | Acalmar agora | ✅ | tela cheia no navegador raiz (`CalmScreen`), aberta pela linha do Dia abaixo de Primeiro passo e pela situação "Estímulo demais". Respiração com expiração longa de 4 e 6 s (padrão), suspiro, respiração quadrada, 5-4-3-2-1 e relaxamento muscular; 1, 3 ou 5 minutos, com a contagem pelo relógio e versão parada em reduzir movimento. "Preciso de ajuda" mostra os sinais de alerta e liga para 192 e 188. Pergunta final, técnica que abre primeiro, vibração e registro são opcionais; as fontes ficam na tela. A sessão tem linha própria na linha do dia e não vai a PDF, WhatsApp nem card |

### 6.10 Plataforma / infra

| ID | Feature | Status | Notas |
|----|---------|--------|-------|
| P01 | i18n pt/en/es/ja + doloc | ✅ | locale 100% do sistema; ver `docs/i18n.md` |
| P02 | Tema claro/escuro/sistema | ✅ | |
| P03 | Design system (cores, spacing, glass/M3) | ✅ | Organic Biophilic; iOS: Liquid Glass só no chrome (`LumenGlassLevel` + `LumenGlassScope`); conteúdo sólido; Android: M3 (`lumenUsesMaterialChrome`); ver `docs/DESIGN_LIQUID_GLASS.md` |
| P04 | Skeletons / FadeSwap | ✅ | |
| P05 | Widget tests básicos | 🟡 | `test/widget_test.dart` |
| P06 | Auth / cloud backup | ❌ | |
| P07 | Analytics de produto | ❌ | |
| P08 | Perfis de tom de voz humanizados | 🔮 | sem fase nesta rodada; continua só no backlog |
| P09 | Onboarding & Perfil Local (opcional) | ✅ | Wizard de 1ª abertura + `ProfileScreen` (avatar do Início); sem tipo sanguíneo e sem aba própria no shell |
| P10 | Hub de Configurações | ✅ | Ajustes (engrenagem do Perfil); `SystemSettings`; export `noa_*`; horário silencioso mora na Central de Tarefas; Sobre: “Sobre o Lumen” (`AboutScreen`) mostra versão e build (`AppVersion`, travado no `pubspec.yaml` por teste; toque copia), o que o app é, aviso de que não é dispositivo médico com CVV 188 e SAMU 192, dados e LGPD, Termos de uso (gaveta), Privacidade, Licenças de código aberto (`showLicensePage`, com a OFL da Noto Sans), marcas de terceiros e copyright Prism; “Mandar feedback” abre formulário externo (`FeedbackFormConfig`, só maintainers); sem analytics SDK |
| P11 | Navegação: um papel por aba | ✅ | 4 abas (Início · Dia · Remédios · Pasta clínica). Início olha, Dia faz. Meus dias na pilha do Início; Central de Tarefas na pilha do Dia; Pasta clínica por `openClinicalFolderScreen`. Cada aba guarda a própria pilha na troca pela barra; atalho e notificação abrem o destino na raiz. Sem `go_router` (FUT-52). Regras no §10. Stitch em `Design/Stitch/new/` |
| P12 | Assinatura “from Prism” | ✅ | `lib/core/widgets/prism_signature.dart`; regra de uso na §2. PNGs da abertura nativa gerados do mesmo vetor, claro e escuro |
| P13 | APK no site do Prism + aviso de versão nova | ✅ | Android fora da Play: APK assinado com a chave de upload (`android/key.properties`), publicado nos Releases de `GoobinEXE/lumen-android` e baixado em `goobinexe.github.io/prism-site/lumen/android`. Só esse APK é gerado com `--dart-define=LUMEN_SIDELOAD=true` (`tool/release.sh`); o AAB da Play e o iPhone ficam sem. Com a flag, `AppUpdateRepository` (`lib/features/app_update/`) lê `…/prism-site/lumen/latest.json` (contrato `schema: 1`: version, build, minSupportedBuild, apkUrl, pageUrl, notas) no máximo uma vez por dia, sem enviar dado da pessoa, e guarda a resposta em `noa_app_update_latest_v1`. Versão nova vira a faixa `AppUpdateBanner` no topo do Início (Baixar abre a página no navegador; Agora não dispensa aquela versão). A mesma versão nova vira uma notificação na hora em que o Lumen a encontra, uma vez por build, e lembretes às 10:00, 3 e 7 dias depois (abaixo do mínimo, nos três dias seguintes), no canal `app_update` (`AppUpdateNotificationService`, `noa_app_update_notified_v1`). Atualizar, desligar o aviso ou tocar em Agora não cancela os lembretes; o toque abre a página de download. A busca acontece com o app aberto: sem trabalho em segundo plano. Abaixo de `minSupportedBuild` a faixa não tem Agora não. Ajustes › Atualizações: interruptor (`noa_app_update_enabled_v1`, ligado por padrão) e Procurar versão nova. Sem rede ou JSON inválido, nada aparece. A chave de assinatura não pode mudar: APK com outra chave não instala por cima |
| P14 | Dia do Lumen | ✅ | o dia da pessoa vai do despertar até ela dormir, a qualquer hora (`LumenDayClock`, `lib/core/time/lumen_day.dart`). Com o despertar desta madrugada lido do app de saúde ou dos sinais (S11), antes dele o momento é do dia anterior; sem essa leitura, vale o corte do relógio 2 h antes da hora de acordar do Perfil, entre 04:00 e 07:00 (05:00 sem ritmo). Cada registro guarda o dia na hora em que é salvo (`day` em `MoodEntry`, `RoutineSnapshot`, `TaskCompletion`, `UnstuckSession` e `HyperfocusExpense`); JSON antigo lê o dia civil, sem migração. Água, Foco, tarefas do dia, checklist de saída, Primeiro passo, gastos, ciclo, curva de energia, Meus dias e o resumo do dia seguem esse dia. Em Remédios o dia vai de um corte ao outro: a dose das 00:30 aparece com as do dia anterior. Decisões e etapas em [DIA_E_SONO.md](DIA_E_SONO.md) |

### 6.11 Calendário & Raio-X do Dia (Timeline Diária)

| ID | Feature | Status | Notas |
|----|---------|--------|-------|
| CAL01 | Ponte com o calendário do celular | ✅ | nos dois sentidos. Escrita: cada card salvo (check-in ou nota) cria um evento (EventKit / CalendarContract) com água e tarefas do dia, sem reflexão nem pauta. Leitura (Fase 1.5): `listEvents` nas duas pontes nativas, chamado só com o acesso já dado (`DeviceCalendar.eventsBetween`), sem pedido novo; os compromissos aparecem na linha do dia e na semana, sem cópia local e fora do export. O evento que o próprio Lumen criou não aparece duas vezes |
| CAL02 | Visão de Calendário (Mês / Semana) | ✅ | Meus dias alterna Mês e Semana (`GlassChip`). O mês marca dias com card e/ou check-in; a semana lista um dia por linha com o registro e até 3 compromissos do aparelho. Toque abre o DayDigest |
| CAL03 | Timeline do Raio-X do Dia (24h) | ✅ | "Linha do dia" no topo do DayDigest (`buildDayTimeline`, `day_timeline_view.dart`): acordar, doses tomadas, check-ins, compromissos do aparelho, aberturas do Primeiro passo, sessões do Acalmar agora e gastos, por hora; compromisso de dia inteiro fica no topo. Embaixo seguem os blocos de antes |
| CAL04 | Inspeção de anatomia de dias atípicos no Hub Clínico | ✅ | "Dias fora da curva" no fim da Pasta clínica (`findAtypicalDays`): humor 1–2, foco travado, sobrecarga sensorial, Primeiro passo aberto 2 vezes ou mais, gasto impulsivo. Segue o período escolhido; o toque abre a linha do dia. Não vai ao PDF nem ao WhatsApp |

### 6.12 Gastos impulsivos

Até a versão 1.2 o texto dizia "gasto de hiperfoco". O código e a chave salva mantêm o nome antigo.

| ID | Feature | Status | Notas |
|----|---------|--------|-------|
| EXP01 | Registro de gasto impulsivo | ✅ | bloco no Dia: total do mês, últimas 3 compras (o toque edita ou apaga) e Ver todos. Gaveta com valor, dia da compra (hoje, ontem ou outro dia, sem futuro), hora opcional e descrição (`noa_hyperfocus_expenses_v1`). A compra conta no dia do Lumen em que foi feita, também na linha do dia e nos dias fora da curva; sem hora informada, fica no topo da linha do dia. Moeda do idioma; fora do export |
| EXP02 | Timer de Cooldown de 48h | 🔮 | Fica para depois, junto com o pacote completo |
| EXP03 | Notificação casual pós-cooldown | 🔮 | |
| EXP04 | Contador de "Dinheiro Salvo do Hiperfoco" | 🔮 | |
| EXP05 | Gráficos visuais de gastos (`fl_chart`) | 🟡 | barras por trecho de 7 dias na tela do mês (EXP06); por categoria fica para depois |
| EXP06 | Tela Gastos impulsivos | ✅ | na pilha do Dia: mês com setas, total, comparação com o mês anterior (até o mesmo dia, no mês em andamento), barras e lista por dia da compra |

### 6.13 Ferramentas Visuais de Apoio Executivo

| ID | Feature | Status | Notas |
|----|---------|--------|-------|
| VIS01 | Curva Visual de Energia & Foco do Dia | ✅ | card no Início (`EnergyCurveCard`, `fl_chart`): energia e foco de cada check-in de hoje ligados por linha, faixa da janela do remédio (tomada até a duração cadastrada) e faixa do sono, com a hora atual marcada. Nada é estimado entre dois check-ins |
| VIS02 | Checklist Visual de Saída ("Cadê Minhas Coisas?") | ✅ | grade de 1 toque no Dia: chave, carteira, celular, fone, remédio, óculos, com `Semantics` de marcado e haptic. Zera na virada do dia (`noa_exit_checklist_v1`) |
| VIS03 | Medidor Adaptativo de Bateria Mental | ✅ tela / 🔎 cálculo | card no Início (`MentalBatteryCard`): REM da última noite contra 75 min e HRV mais recente contra 40 ms, cada um na sua barra, com SDNN ou RMSSD no rótulo. Sem nota única: o cálculo combinado segue em [Pesquisar mais](#pesquisar-mais) |
| VIS04 | Tela Energia e foco | ✅ | na pilha do Início (`openEnergyFocusScreen`), aberta pelo card VIS01: dia, semana, mês ou intervalo de até 90 dias. Energia e foco em painéis separados, com sono e janela do remédio; filtros de série, parte do dia, sobrecarga e remédio valem para a tela toda. Seis blocos que a pessoa esconde e reordena (`noa_energy_view_v1`). Lista de check-ins com detalhes, edição de energia, foco, sobrecarga e nota, e apagar com confirmação. O fechamento do dia não entra; nada é estimado |
| VIS05 | Widget "Cadê minhas coisas?" | 🟡 | tela de início do iPhone (WidgetKit, extensão `LumenWidgets`: pequeno, médio e grande) e do Android (redimensionável, três layouts). Marca sem abrir o app; o toque fora dos itens abre o Dia; zera na virada do dia do Lumen. Itens e ordem na gaveta "Widget da tela de início". App e extensão trocam o estado por um grupo de Keychain (`dev.prism.lumen.shared`), que não pede App Group no portal da Apple; o toque entra numa fila que o Dart confirma depois de gravar. Falta o teste num celular |

### 6.14 Central Unificada de Tarefas & Lembretes

> Entra na fase atual. O pacote é uma lista só, sem fragmentar a interface.

| ID | Feature | Status | Notas |
|----|---------|--------|-------|
| TSK01 | Pacote único integrado de tarefas | ✅ | Central de Tarefas via `openTasksHub` (pilha do Dia: Recorrentes / Pontuais); o checklist do período vigente mora no Dia. Avisos locais do app; sem ponte com o app Lembretes nativo (`EKReminder` fora) |
| TSK02 | Alarme Persistente (Nagging) | ✅ | toca no horário; repete no intervalo escolhido (padrão 5 min) até concluir ou adiar. Nível (`ReminderLevel`, o mesmo do remédio; ver §9.6): Notificação, Em destaque, Alarme. Horário silencioso (padrão 22:00–07:00) vale **só para tarefas** — remédios ficam no canal próprio. Permissão negada / exact alarm ausente: CTA via `SystemSettings` (notificações / ficha do app). App fechado: o SO entrega o aviso já agendado; Foco, DND e bateria podem segurar ou atrasar |
| TSK03 | Recorrência flexível | ✅ | pontual, diária, semanal, quinzenal ou mensal — só a janela vigente, sem empilhar períodos |
| TSK04 | Modo Foco ("Uma Coisa Só") | ✅ | `TaskFocusScreen` no navegador raiz, sem a barra de abas (`openTaskFocus`): título, micro-passos para marcar, Concluir e atalho para o Primeiro passo. Abre pelo alvo na Central de Tarefas e no Foco do dia |
| TSK05 | Fatiador de Tarefas em micro-passos | ✅ | até 3 micro-passos no editor (`TaskItem.microSteps`, campo novo e opcional, sem migração). A marcação dos passos fica na tela do modo foco |
| TSK06 | Gráfico visual de conclusão semanal | ✅ | barras dos últimos 7 dias no topo da Central (`TaskWeekChart`), a partir do histórico `noa_task_completions_v1` (120 dias), gravado pelo repositório no Concluir do app e do aviso |

---

## 7. Modelos de dados

### MoodEntry

| Campo | Tipo | Descrição |
|-------|------|-----------|
| id | String (uuid) | |
| timestamp | DateTime | |
| valence | int 1–5 | |
| energy | EnergyLevel | |
| focus | FocusState | |
| tookMedication | bool | |
| sensoryOverload | bool | |
| note | String? | |
| emotionLabels | Set\<String\> | IDs Apple-like |
| emotionSource | StateOfMindSource | lumen / appleHealth |
| intakeTags | Set\<IntakeTag\> | `caffeine` / `alcohol` marcados no check-in (J2); ausente no JSON antigo = vazio |
| assignedDay | DateTime? | dia do Lumen em que o check-in foi salvo (JSON `day`, `yyyy-mm-dd`); ausente = dia civil do `timestamp` (P14) |
| isDayClosing | bool | check-in de fechamento do dia (C12); ausente = falso |

### DailyRoutineState

| Campo | Tipo | Descrição |
|-------|------|-----------|
| date | DateTime | dia civil |
| mainFocusAnchor | String | título da tarefa fixada como **Foco do dia** (evento/calendário/export); nome técnico do campo, sem migração |
| stateOfMind | StateOfMindEntry? | |
| eveningReflection | String | |
| microHabits | List\<String\> | |
| completedHabits | Set\<String\> | |
| waterGlasses | int | |
| tookPrescribedMedication | bool | |
| therapistNotes | String? | |

### RoutineSnapshot: cards e registro do dia

Cada `RoutineSnapshot` é um card do dia (check-in ou nota salva). O registro do dia é um `RoutineSnapshot` sem SoM, nota nem evento (`isDayState`): guarda água e Foco do dia na mesma chave `noa_daily_routine_*`, sem campo novo. Ele fica fora da linha do tempo, do DayDigest, dos dias marcados e do export. Dias gravados antes dele reidratam a água pelo maior total e o Foco pelo último card (`dayStateFrom`). `tookPrescribedMedication` continua no JSON e não aparece mais em card, export nem evento.

### Medication

| Campo | Tipo | Descrição |
|-------|------|-----------|
| id, name, dosage | | |
| shapeIcon | capsule/tablet/liquid/drop | |
| scheduledTimes | List\<String\> | HH:mm |
| daysOfWeek | List\<int\> | 1–7 |
| totalStock / remainingStock | int | |
| refillWarningThreshold | int | default 5 |
| durationHours | int | janela eficácia |
| instructions | String | |
| active | bool | |
| appleConceptId / rxNormCode | String? | conceito Apple (`HKHealthConceptIdentifier` arquivado em base64) e código RxNorm do remédio vinculado no app Saúde |
| source | local / appleHealth / linked | |
| reminderLevel | ReminderLevel | `notification` / `alarm` (Em destaque) / `insistent` (Alarme); ausente no JSON antigo = Alarme |
| confirmDose | bool? | pedir confirmação depois do aviso; ausente = segue o nível (ligado no Alarme) |
| catalogId | String? | remédio do catálogo; ausente = liga pelo nome; vazio = remédio livre escolhido pela pessoa |
| category | MedicationCategory? | grupo do remédio livre (`adhd`, `mood`, `sleep`, `other`); o do catálogo vem da entrada |
| bedtimeOffsetMinutes | int? | remédio de dormir que segue a hora de dormir: minutos antes dela (M11); ausente = horário fixo |

### MedicationLog

takenAt · skipped · skipReason · snoozedUntil · source (lumen / appleHealth) · acknowledgedAt (hora do "Vou tomar"; a dose segue sem `takenAt` até a confirmação)

### SleepRecord / DailyRecoverySnapshot / DailyEnvironmentSnapshot

Ver `lib/integrations/health/models/`.

| Threshold de insight | Valor |
|----------------------|-------|
| Sono déficit | `< 6h` |
| REM déficit | `< 75 min` |
| HRV baixa | `< 40 ms` |
| Passos baixos | `< 4000` |
| Luz baixa | `< 20 min` |
| Ruído alto | ambiental `≥ 70 dB` ou fones `≥ 80 dB` |

### HyperfocusExpense (gasto impulsivo)

| Campo | Tipo | Descrição |
|-------|------|-----------|
| id | String (uuid) | |
| title | String | Nome do item desejado |
| estimatedCost | double | Valor monetário em reais |
| hyperfocusCategory | String | Categoria do interesse (ex: "Tecnologia", "Pintura", "Ciclismo") |
| createdAt | DateTime | Momento em que o impulso bateu |
| cooldownEndsAt | DateTime | Momento em que as 48h completam |
| status | ExpenseStatus | `cooldown`, `purchased`, `dismissedSaved` |
| savedAmount | double | Valor contabilizado como poupado se descartado |
| assignedDay | DateTime? | dia do Lumen da compra (JSON `day`) |
| purchasedAt | DateTime? | hora informada da compra; ausente = `createdAt` |
| timeUnknown | bool | compra sem hora; ausente = falso |

### TaskItem (Central de Tarefas)

Persistido em `noa_tasks_v1`. Horário silencioso global em `noa_task_quiet_hours_v1` (padrão 22:00–07:00); vale **só para tarefas**. Remédios usam `medication_reminder_service` e não entram na janela.

| Campo | Tipo | Descrição |
|-------|------|-----------|
| id | String (uuid) | |
| title | String | Descrição da tarefa |
| timeOfDay | String? | HH:mm do aviso; sem horário = só checklist |
| recurrence | TaskRecurrence | `once`, `daily`, `weekly`, `biweekly`, `monthly` |
| naggingIntervalMinutes | int | Default 5; intervalo até marcar feito ou adiar |
| alertStyle | ReminderLevel | `notification` (Notificação), `alarm` (Em destaque), `insistent` (Alarme); valores JSON de antes |
| weekdays | List\<int\> | Dias (1–7) para weekly/biweekly |
| dayOfMonth | int | Dia do mês para monthly |
| onceDate | DateTime? | Dia civil da tarefa pontual |
| completedPeriodKey | String? | Chave da janela concluída (sem dívida do período anterior) |
| snoozedUntil | DateTime? | Adiamento temporário |
| active | bool | |
| microSteps | List\<String\> | Até 3 micro-passos (TSK05); ausente no JSON antigo = lista vazia |

O Concluir grava também uma linha em `noa_task_completions_v1` (`TaskCompletion`: taskId, title, at), base do gráfico da semana; desmarcar no mesmo dia tira a linha. Guarda 120 dias.

### DayTimelineEvent (Raio-X do Dia no Calendário)

| Campo | Tipo | Descrição |
|-------|------|-----------|
| id | String | Identificador único do evento na timeline |
| timestamp | DateTime | Hora do acontecimento no dia civil |
| eventType | TimelineEventType | `sleepWake`, `medicationDose`, `calendarEvent`, `taskCompleted`, `moodCheckin`, `unstuckTriggered`, `impulseExpense` |
| title | String | Título / resumo do evento |
| detail | String? | Metadados extras (ex: dose tomada, valor gasto, duração) |
| icon | String | Ícone temático para o feed do dia |

Montado na hora por `buildDayTimeline` (`lib/features/calendar/domain/day_timeline.dart`), sem chave própria: lê o DayDigest, o sono, os compromissos do aparelho, as aberturas do Primeiro passo e os gastos. `title` e `detail` são dados crus; a tela monta a frase pelo tipo.

### Prótese do dia (Fase 1.5)

| Modelo | Chave | Campos |
|--------|-------|--------|
| `HyperfocusExpense` | `noa_hyperfocus_expenses_v1` | a tabela acima; nesta fase só `purchased` |
| `UnstuckSession` | `noa_unstuck_sessions_v1` | id, startedAt, completed (os 60 s chegaram a zero), context (situação; opcional, ausente no JSON antigo); até 400 |
| `ExitChecklistState` | `noa_exit_checklist_v1` | day, checked (`ExitItem`: keys, wallet, phone, headphones, medication, glasses); outro dia lê vazio |
| Ciclo | `noa_cycle_enabled_v1`, `noa_cycle_starts_v1`, `noa_cycle_prompt_answered_v1` | opt-in desligado por padrão; lista de datas de início; resposta à pergunta do Dia (sim ou agora não). `CycleReading.toMap` dá dia, média, fase e a origem `lumen_calendar_estimate`, para export e para o contexto de um assistente no futuro. Fase estimada por `cycleReadingOn` (média dos ciclos de 15 a 60 dias, padrão 28; menstruação 1–5, folicular, perto da ovulação em média − 14 ± 1, lútea, fim da lútea nos 5 últimos dias) |
| `DeviceCalendarEvent` | nenhuma | id, title, start, end, allDay, calendarName; lido do aparelho a cada tela, sem cópia |
| `HeartRateSample` / `HeartRateSummary` | nenhuma | lido do app de saúde (`HealthService.getHeartRateSamples`); pico = máxima 40 bpm ou mais acima da FC de repouso do dia |

### Dia e sono (Fase 2)

| Modelo | Chave | Campos |
|--------|-------|--------|
| `SleepBoundary` | `noa_last_sleep_v1` | onset e wake do último sono principal (3 h ou mais), do app de saúde ou dos sinais do aparelho; base do `LumenDayClock` também com o app fechado |
| `CheckInReminderSettings` | `noa_checkin_reminders_v1` | campos de antes mais `mode` (`throughoutDay` / `oncePerDay`), `closingPreset` (`onWaking`, `afterDinner`, `beforeBed`, `custom`) e `closingTime` (HH:mm do Outro horário); JSON antigo lê ao longo do dia e antes de dormir |
| `BedtimeSettings` | `noa_bedtime_v1` | enabled, leadMinutes (30, 45, 60 ou 90), level |
| `WindDownState` | `noa_wind_down_v1` | day, checked (`WindDownItem`: dimLights, screensAway, alarmSet); outro dia lê vazio |
| `SleepSignal` | `noa_sleep_signals_v1` | source (`iphoneInBed`, `sleepFocus`, `shortcut`, `androidSleepDetection`), kind (`asleep`, `awake`, `segment`), start, end; até 14 dias |

### Padrões e Primeiro passo por situação (Fase 3)

| Modelo | Chave | Campos |
|--------|-------|--------|
| `PatternFinding` | nenhuma | rule, outcome, hits e dias de cada lado, pValue e status (`tooFewDays`, `noDifference`, `emerging`, `consistent`); calculado na hora, sem cópia |
| Período de Seus padrões | `noa_patterns_period_v1` | 14, 30 ou 90 dias |
| `UnstuckOwnSteps` | `noa_unstuck_steps_v1` | textos dos passos 1 e 2 por situação (até 120 caracteres); texto ilegível vai para `noa_unstuck_steps_v1_unreadable` antes de gravar por cima |
| `EnergyView` | `noa_energy_view_v1` | order, hidden, period, customStart e customEnd da tela Energia e foco |
| `CalmSession` | `noa_calm_sessions_v1` | técnica, início, duração, resposta final e dia do Lumen; até 400 |
| `CalmSettings` | `noa_calm_settings_v1` | first, minutes (1, 3 ou 5; padrão 3), haptics, record |
| `ExitWidgetConfig` | `noa_exit_widget_v1` | order e hidden dos itens do widget; `ExitChecklistState` ganhou `changedAt` por item, opcional |

### VoiceToneProfile (Perfis de Voz)

Enum: `relaxed` (despojado), `casual` (padrão), `neutral` (não-formal), `formal`, `femaleAdult` (mulheres), `girlYouth` (meninas), `boyYouth` (meninos).

### UserProfile (Perfil do Usuário — 100% Local & Opcional)

Mapeamento de contexto pessoal para calibragem do app e contexto da futura LLM. No onboarding da 1ª abertura, nome, nascimento, tom de voz, altura, peso e sexo biológico são obrigatórios (decisão de 2026-11-11); o que o app de saúde já trouxe não é pedido de novo. Podem ser preenchidos manualmente ou importados em 1 toque do Apple Health / Google Health Connect. Sem conta na nuvem, sem login.

| Campo | Tipo | Descrição |
|-------|------|-----------|
| id | String (uuid) | Identificador local único |
| name | String? | Nome ou apelido de preferência |
| birthDate | DateTime? | Data de nascimento (para cálculo de idade) |
| weightKg | double? | Peso corporal em kg (para calibração fisiológica) |
| heightCm | double? | Altura em cm |
| biologicalSex | String? | Sexo biológico (para correlações hormonais/fase lútea) |
| voiceToneProfile | VoiceToneProfile | Perfil de tom de voz selecionado |
| careContext | CareContext | Resposta à pergunta de neurodivergência (`NeurodivergenceAnswer`: sim, ainda não sei, não, prefiro não dizer) e lista marcada (`Neurodivergence`: TDAH, autismo, dislexia, discalculia, dispraxia, Tourette, altas habilidades, outra; vale só com sim ou ainda não sei), situação (com diagnóstico / em avaliação), tipo de TDAH informado pelo profissional, ano de início e anotação. Tudo opcional e declarado pela pessoa; JSON sem os campos novos lê sem resposta e mantém o tipo salvo |
| rhythm | DailyRhythm | Horário habitual de acordar e de dormir (HH:mm) e dias de trabalho ou estudo (1–7) |
| photoFileName | String? | Nome do arquivo da foto em `Documents/profile_photo/` (só o nome, porque a pasta muda entre atualizações no iOS) |
| importedFromHealth | bool | Flag indicando se dados foram importados do Health |
| updatedAt | DateTime | Data da última alteração local |

> **Sem aba própria no shell:** o perfil biométrico vive em `ProfileScreen` (avatar do Início), não numa 5ª aba. Tipo sanguíneo ficou de fora da implementação — decisão de produto, não lacuna técnica. **Sem conta, sem login, sem nuvem do Lumen:** tudo grava em `noa_user_profile_v1`, só no aparelho; o import de altura/peso/nascimento/sexo via `HealthService.readDemographics()` também é 100% on-device (ver §9.1).

### Persistência (chaves conceituais)

Tudo via SharedPreferences + JSON (`noa_user_profile_v1`, `noa_hyperfocus_expenses_v1`, `noa_tasks_v1`, `noa_voice_tone_profile_v1`, etc.). Preferências extras: sync Health, sync Calendário nativo, telefone terapeuta, tema, locale, micro-hábitos. Armazenamento 100% local no aparelho, sem tráfego de dados para nuvem do Lumen. Mutações de medicação, tarefas, humor, rotina, ledger e contatos passam por `PersistenceLocks` (fila process-wide) para UI e handlers de notificação não se sobrescreverem; JSON ilegível não é trocado por lista vazia.

Uma atualização na loja mantém esse armazenamento: o identificador continua `dev.prism.lumen` e as chaves `noa_*` não são apagadas na abertura. Se um JSON antigo não puder ser lido, o app não grava uma lista vazia por cima. Sono e batimentos continuam no Apple Health ou no Health Connect, fora do arquivo do Lumen.

A mesma atualização não espelha de novo o que já foi escrito. Água, atenção plena, State of Mind e o evento da rotina no calendário ficam marcados no aparelho; a dose vinda do Saúde entra uma vez por minuto do mesmo remédio. Um segundo passe, na abertura ou num novo build, não cria outra cópia nem substitui o registro local.

---

## 8. Fluxos de usuário

### F1 — Check-in matinal (caminho feliz)

```
Aba Dia → "Como você está agora?" → carinha → gaveta do Check-in → Salvar check-in
  → dose devida (se o chip pediu) + MoodEntry local + card do dia com SoM + espelho HealthKit se ligado
  → Início atualiza a seção Meus dias + insights (se dados suficientes)
```

### F2 — Rotina com mirror Health

```
Aba Dia (ou Início → card Foco do dia)
  → água (− / +) ou âncora de uma tarefa → grava no toque no registro do dia
      → writeWater cerca de 3 s depois do último toque (se HS enabled)
  → caixa de uma tarefa → grava no toque
  → Fechamento e pauta → gaveta → Salvar nota → card do dia + evento no calendário
```

### F3 — Tomar medicação

```
Aba Remédios (ou Início → card Remédios de hoje) → card dose pendente → Tomar
  → log.takenAt = now; estoque--; EfficacyWindowBar
  → (opcional) writeDoseEvent Apple
```

### F4 — Paralisia executiva

```
Aba Dia (ou modo "Uma coisa só") → Primeiro passo com a situação do último check-in
  → passo 1 → passo 2, com a tarefa em foco → passo 3, timer 60s
  → Concluir, ou Repetir um passo todo dia → tarefa diária
```

### F5 — Preparar sessão clínica

```
Aba Pasta clínica (`openClinicalFolderScreen`)
  → período / ocultar notas → escolher contato → WhatsApp | Share card | PDF
```

### F6 — Conectar Apple Health

```
Consent sheet → permissions plugin + bridge → syncEnabled=true
  → invalidate sleep/recovery providers
```

### F6b — Onboarding na 1ª abertura

```
Primeira abertura, sem dado local ainda → FirstLaunchOnboarding
  (tela cheia, 4 passos; saúde e acessos são puláveis, o perfil é obrigatório)
  1. Boas-vindas + nota de privacidade ("sem conta, sem login, sem nuvem do Lumen")
  2. Saúde: HealthSyncConsentSheet → readDemographics() preenche nascimento/altura/
     peso/sexo biológico quando o SDK já tem o dado (iOS: os 4; Android: altura/peso)
  3. Acessos do sistema: notificações de dose + calendário do aparelho
  4. Sua ficha: nome, data de nascimento, tom de voz + o que a Saúde não preencheu;
     pergunta opcional de neurodivergência (múltipla escolha), que vai para CareContext
  → aplica o rascunho em UserProfile (importedFromHealth quando houve import)
  → grava noa_user_profile_v1 e marca noa_onboarding_done_v1
```

### F7 — Editar o perfil depois da 1ª abertura

```
Início (avatar) → Perfil (ProfileScreen, sem a barra de abas)
  → toque no cartão → OnboardingProfileForm → noa_user_profile_v1
```

### F7b — Ajustes

```
Início (avatar) → Perfil → engrenagem → Ajustes (SettingsScreen, sem a barra de abas)
  → Tema · Idioma/SO · notificações · Saúde · calendário · export JSON
  → Sobre → Mandar feedback → formulário externo (URL só em `FeedbackFormConfig` / dart-define; sem dado de saúde)
```

### F7c — Contatos profissionais

```
Pasta clínica → Meus profissionais → adicionar/editar CareContact (papel + nome + telefone)
  → noa_care_contacts_v1 (migra telefone legado)
```

### F8 — Navegar pelo Raio-X do Dia no Calendário

```
Início (Meus dias → Ver calendário) → openRoutineCalendarScreen (pilha do Início)
  → Selecionar data
  → DayDigest local: check-ins (palavras + nota), SoM, rotina (reflexão/pauta), doses, tarefas
  → Ainda fora: compromissos nativos (EventKit), Primeiro passo e impulsos numa linha 24h
```

### F9 — Fechar o dia

```
Aviso de fechamento (C11) ou linha "Fechar o dia" / "Fechar ontem" no Dia
  → gaveta do Check-in com a data no topo e "Como foi o dia no geral?"
  → MoodEntry com isDayClosing e o dia do Lumen; card com SoM dailyMood se o dia é hoje
  → avisos de check-in replanejados (o dia fechado não recebe outro aviso)
```

### F10 — Preparar para dormir

```
Aviso do preparo (S09), atalho Preparar para dormir (iPhone) ou Dia à noite
  → bloco "Preparar para dormir": luz baixa, telas de lado, despertador, remédio de dormir, Fechar o dia
  → Foco Sono, "Fui dormir", Na cama ou detecção de sono anotam a hora (S11)
  → no despertar o dia do Lumen vira (P14)
```

---

## 9. Integrações

### 9.0 Regra de paridade entre os SDKs de saúde

O Lumen é o meio-termo entre Apple HealthKit e Android Health Connect. A função existe no app nas duas plataformas. A sincronia com o app de saúde do aparelho é o extra, não a condição da função.

- **Os dois SDKs têm o tipo.** Ponte mútua: o app lê o que o SDK gravou e grava de volta o que a pessoa registrou no Lumen, com o consentimento que já existe. Água e mindfulness ganharam a volta em 2026-12-07 (Fase 2): o Dia mostra o que outros apps gravaram hoje, sem somar o que veio do Lumen. Sono e recuperação seguem de mão única, porque o Lumen não produz esses dados.
- **Só um SDK tem o tipo.** A função continua no outro aparelho. A única diferença é a ausência de espelho no app de saúde. Hoje isso vale para State of Mind, agenda e eventos de dose, luz do dia, áudio ambiental e áudio de fones (só no HealthKit). Se um tipo existir só no Health Connect, a mesma regra vale para o iPhone.
- **Nenhum SDK tem o tipo.** A função é só do Lumen (rotina, Primeiro passo, gasto simples, calendário do produto). Fora desta regra.

Sem permissão do SDK, o app mostra o que a pessoa registrou localmente, ou vazio se não houver registro. Não inventar dado de saúde. Não amostrar microfone nem sensor de luz para imitar o Apple Watch: luz e áudio no Android, enquanto essa permissão não for pedida, são registro local. HRV continua SDNN no iOS e RMSSD no Android, com a unidade no domínio.

A matriz abaixo é o catálogo dessa regra (ponte mútua, função local com sync só de um lado, ou só do app). A paridade de função não espera a Fase 2.

### 9.1 Integrações atuais do Lumen (iOS primário)

Android: a pessoa escolhe em Ajustes entre **Samsung Health** (Data SDK 1.1.0; leitura só com o SDK conectado, o que exige a parceria Samsung fora do developer mode) e **Health Connect**. Automático usa o Samsung quando conecta e o HC no resto. Outros apps OEM → UX instruindo sync com Health Connect. Contrato: `HealthAppConnector` + `FacadeHealthService`.

| Dado | Direção | Via |
|------|---------|-----|
| Sono (estágios) | ← | plugin `health` / Samsung Data SDK (noite mais longa por dia de despertar) |
| HRV, RHR, passos, exercício | ← | plugin `health` (HC) / Samsung só passos e exercício; HRV e RHR sempre do HC |
| Perfil (altura, peso, nascimento, sexo) | ← | plugin / Samsung profile (`readDemographics`; iOS os 4, Android HC altura/peso) |
| Time in daylight, áudio | ← | `HealthKitBridge` |
| State of Mind | ↔ | bridge |
| Medicamentos / dose events | ← | bridge (iOS 26+; a API não aceita escrita de terceiros) |
| Água / mindfulness | ↔ | plugin (HC no Android; mindfulness = workout meditação). Escrita no Samsung Health espera a parceria. Volta (`HealthService.getExternalDayIntake`, `ExternalDayIntake`): soma o dia de outros apps e pula a fonte `dev.prism.lumen`; no Android conta água e exercício de respiração guiada, ioga fica de fora. Lê na hora, sem cópia local e fora do export. As permissões já eram pedidas (leitura e escrita no iOS; `READ_HYDRATION` e `READ_EXERCISE` no Android) |

### 9.2 Matriz completa de paridade: Apple HealthKit ↔ Android Health Connect

Mapeamento dos tipos do **Apple HealthKit** e do **Health Connect**. **Total** ou **Parcial** com equivalente nos dois lados é ponte mútua. **Inexistente** ou **Alternativa** de um lado só é função no app nas duas plataformas, com sync só onde o SDK existe.

#### 1. Sono e Repouso (Sleep Analytics)

| Função / Tipo no Apple HealthKit | Equivalente Android (Health Connect / Framework) | Paridade | Observações Técnicas & Diferenças |
| :--- | :--- | :--- | :--- |
| `HKCategoryTypeIdentifierSleepAnalysis`<br>`HKCategoryValueSleepAnalysis.asleepCore` | `SleepSessionRecord`<br>`Stage.STAGE_TYPE_LIGHT` | **Total** | Sono leve ("Core" no iOS, "Light" no Android). |
| `HKCategoryValueSleepAnalysis.asleepDeep` | `SleepSessionRecord`<br>`Stage.STAGE_TYPE_DEEP` | **Total** | Sono profundo (delta/slow-wave). |
| `HKCategoryValueSleepAnalysis.asleepREM` | `SleepSessionRecord`<br>`Stage.STAGE_TYPE_REM` | **Total** | Sono REM (crítico para foco/TDAH). |
| `HKCategoryValueSleepAnalysis.awake` | `SleepSessionRecord`<br>`Stage.STAGE_TYPE_AWAKE` | **Total** | Períodos acordados durante a janela de sono. |
| `HKCategoryValueSleepAnalysis.inBed` | `SleepSessionRecord`<br>`Stage.STAGE_TYPE_OUT_OF_BED` / Sessão | **Parcial** | O iOS separa "tempo na cama" de "tempo dormindo". O Android usa o início/fim da sessão principal. |

#### 2. Sinais Vitais e Biometria Cardíaca (Vitals & Cardiac)

| Função / Tipo no Apple HealthKit | Equivalente Android (Health Connect / Framework) | Paridade | Observações Técnicas & Diferenças |
| :--- | :--- | :--- | :--- |
| `HKQuantityTypeIdentifierHeartRate` (BPM) | `HeartRateRecord` | **Total** | Amostras pontuais de batimentos cardíacos ao longo do dia. |
| `HKQuantityTypeIdentifierRestingHeartRate` | `RestingHeartRateRecord` | **Total** | Frequência cardíaca de repouso (RHR). |
| `HKQuantityTypeIdentifierHeartRateVariabilitySDNN` | `HeartRateVariabilityRmssdRecord` | **Parcial** | ⚠️ **Diferença Matemática Crítica:** O Apple Health usa **SDNN** (desvio padrão em ms), enquanto o Health Connect usa **RMSSD** (raiz quadrada da média das diferenças). Exigem normalizações diferentes para score de recuperação. |
| `HKQuantityTypeIdentifierOxygenSaturation` (SpO2) | `OxygenSaturationRecord` | **Total** | Percentual de oxigenação no sangue. |
| `HKQuantityTypeIdentifierRespiratoryRate` | `RespiratoryRateRecord` | **Total** | Frequência respiratória (respirações por minuto). |
| `HKQuantityTypeIdentifierBloodPressure` | `BloodPressureRecord` | **Total** | Agrupamento de pressão sistólica e diastólica. |
| `HKQuantityTypeIdentifierBodyTemperature` | `BodyTemperatureRecord` | **Total** | Temperatura corporal periférica ou central. |
| `HKQuantityTypeIdentifierBasalBodyTemperature` | `BasalBodyTemperatureRecord` | **Total** | Temperatura basal ao acordar. |
| `HKElectrocardiogram` (ECG) | *Não disponível no Health Connect* | **Inexistente** | ECG bruto só é acessível via SDKs proprietários OEM (Samsung Privileged Health SDK, Fitbit, Withings). |

#### 3. Bem-Estar Mental, Humor e Mindfulness

| Função / Tipo no Apple HealthKit | Equivalente Android (Health Connect / Framework) | Paridade | Observações Técnicas & Diferenças |
| :--- | :--- | :--- | :--- |
| `HKStateOfMind` (iOS 17+)<br>• Valência (−1.0 a +1.0)<br>• Rótulos emocionais<br>• Associações de contexto | *Não disponível no Health Connect* | **Inexistente** | O Health Connect ainda não possui schema para saúde mental/humor. Deve ser armazenado **localmente** no app (SharedPreferences / SQLite / Room). |
| `HKCategoryTypeIdentifierMindfulSession` | `ExerciseSessionRecord`<br>`(EXERCISE_TYPE_MEDITATION)` | **Alternativa** | O Health Connect não tem um `MindfulnessRecord` dedicado; a convenção recomendada pela Google é registrar como uma sessão de exercício com tipo "Meditação" ou gerenciar via app. |

#### 4. Medicamentos e Adesão (Medications)

| Função / Tipo no Apple HealthKit | Equivalente Android (Health Connect / Framework) | Paridade | Observações Técnicas & Diferenças |
| :--- | :--- | :--- | :--- |
| Apple Health Medications (Agenda, doses tomadas, puladas, snoozed) | *Não disponível no Health Connect estável* | **Inexistente** | O Health Connect não possui API de rotina/dispensação de medicamentos. Android requer `AlarmManager` + banco de dados local. |
| `HKClinicalType` / FHIR Records (Prescrições, alergias, laudos) | Health Connect FHIR / Clinical Records (Android 14+ / Preview) | **Parcial** | O Google iniciou o suporte a prontuários FHIR em preview restrito, mas ainda não é uma API de consumidor ampla como no iOS. |

#### 5. Ambiente, Luz e Exposição Sonora (Environment & Audio)

| Função / Tipo no Apple HealthKit | Equivalente Android (Health Connect / Framework) | Paridade | Observações Técnicas & Diferenças |
| :--- | :--- | :--- | :--- |
| `HKQuantityTypeIdentifierTimeInDaylight` (iOS 17+) | *Não disponível no Health Connect* | **Alternativa (SensorManager)** | O iOS calcula a exposição à luz natural via Apple Watch. No Android, exige leitura do sensor físico de luz ambiente (`Sensor.TYPE_LIGHT`) no aparelho ou inferência via clima/geolocalização. |
| `HKQuantityTypeIdentifierEnvironmentalAudioExposure` (dB) | *Não disponível no Health Connect* | **Alternativa (AudioRecord)** | Decibéis do ambiente. No Android, requer amostragem manual de áudio com permissão de microfone (`RECORD_AUDIO`). |
| `HKQuantityTypeIdentifierHeadphoneAudioExposure` (dB) | *Não disponível no Health Connect* | **Alternativa (AudioManager)** | Exposição de fones. No Android, o SO gerencia alertas de volume seguro, mas não disponibiliza série histórica centralizada em API pública. |

#### 6. Atividade, Passos e Exercício (Activity & Fitness)

| Função / Tipo no Apple HealthKit | Equivalente Android (Health Connect / Framework) | Paridade | Observações Técnicas & Diferenças |
| :--- | :--- | :--- | :--- |
| `HKQuantityTypeIdentifierStepCount` | `StepsRecord` | **Total** | Contagem de passos por intervalo. |
| `HKQuantityTypeIdentifierDistanceWalkingRunning` | `DistanceRecord` | **Total** | Distância percorrida em metros. |
| `HKQuantityTypeIdentifierActiveEnergyBurned` | `ActiveCaloriesBurnedRecord` | **Total** | Calorias ativas gastas em movimento. |
| `HKQuantityTypeIdentifierBasalEnergyBurned` | `BasalMetabolicRateRecord` / `TotalCaloriesBurnedRecord` | **Total** | Gasto calórico basal em repouso. |
| `HKQuantityTypeIdentifierFlightsClimbed` | `FloorsClimbedRecord` | **Total** | Andares de escada subidos. |
| `HKWorkout` / `HKWorkoutType` | `ExerciseSessionRecord` | **Total** | Treinos estruturados com modalidade, duração e dados associados. |
| `HKQuantityTypeIdentifierVO2Max` | `Vo2MaxRecord` | **Total** | Capacidade cardiorrespiratória máxima. |
| `HKQuantityTypeIdentifierAppleExerciseTime` | `ExerciseSessionRecord.duration` | **Parcial** | No iOS existe uma métrica independente de "minutos de exercício" do anel de atividade; no Android deriva-se das sessões ativas. |
| `HKQuantityTypeIdentifierAppleStandTime` | *Não disponível diretamente* | **Inexistente** | Métrica fechada do "Anel Ficar em Pé" do Apple Watch. |

#### 7. Nutrição e Hidratação (Nutrition & Hydration)

| Função / Tipo no Apple HealthKit | Equivalente Android (Health Connect / Framework) | Paridade | Observações Técnicas & Diferenças |
| :--- | :--- | :--- | :--- |
| `HKQuantityTypeIdentifierDietaryWater` | `HydrationRecord` | **Total** | Volume de água consumido (em mililitros/litros). |
| `HKQuantityTypeIdentifierDietaryEnergyConsumed` | `NutritionRecord.energy` | **Total** | Calorias consumidas. |
| Macronutrientes (Carboidratos, Proteínas, Gorduras, Fibras) | `NutritionRecord`<br>(campos específicos: `totalCarbohydrate`, `protein`, `totalFat`, etc.) | **Total** | Ambos utilizam schemas consolidados de macronutrientes. |
| Micronutrientes (Cafeína, Vitaminas, Minerais) | `NutritionRecord`<br>(campos: `caffeine`, `dietaryFiber`, `sodium`, etc.) | **Total** | Registrados como propriedades dentro do objeto de nutrição. |

#### 8. Medições Corporais (Body Measurements)

| Função / Tipo no Apple HealthKit | Equivalente Android (Health Connect / Framework) | Paridade | Observações Técnicas & Diferenças |
| :--- | :--- | :--- | :--- |
| `HKQuantityTypeIdentifierBodyMass` (Peso) | `WeightRecord` | **Total** | Peso corporal em kg. |
| `HKQuantityTypeIdentifierHeight` (Altura) | `HeightRecord` | **Total** | Altura em metros/centímetros. |
| `HKQuantityTypeIdentifierBodyMassIndex` (IMC) | *Calculado* | **Total** | Geralmente calculado dinamicamente em ambas as plataformas. |
| `HKQuantityTypeIdentifierBodyFatPercentage` | `BodyFatRecord` | **Total** | Percentual de gordura corporal. |
| `HKQuantityTypeIdentifierLeanBodyMass` | `LeanBodyMassRecord` | **Total** | Massa magra em kg. |
| `HKQuantityTypeIdentifierWaistCircumference` | `BoneMassRecord` / Circunferências | **Parcial** | Medições antropométricas corporais. |

#### 9. Saúde Reprodutiva e Ciclo (Cycle Tracking)

| Função / Tipo no Apple HealthKit | Equivalente Android (Health Connect / Framework) | Paridade | Observações Técnicas & Diferenças |
| :--- | :--- | :--- | :--- |
| `HKCategoryTypeIdentifierMenstrualFlow` | `MenstruationPeriodRecord`<br>`MenstruationFlowRecord` | **Total** | Registro de período e intensidade do fluxo. |
| `HKCategoryTypeIdentifierOvulationTestResult` | `OvulationTestRecord` | **Total** | Resultados de testes de LH/ovulação. |
| `HKCategoryTypeIdentifierCervicalMucusQuality` | `CervicalMucusRecord` | **Total** | Qualidade do muco cervical. |
| `HKCategoryTypeIdentifierSexualActivity` | `SexualActivityRecord` | **Total** | Registro de atividade sexual e proteção. |
| `HKCategoryTypeIdentifierIntermenstrualBleeding` | `IntermenstrualBleedingRecord` | **Total** | Sangramento fora do período menstrual. |

#### 10. Mobilidade e Detecção de Incidentes

| Função / Tipo no Apple HealthKit | Equivalente Android (Health Connect / Framework) | Paridade | Observações Técnicas & Diferenças |
| :--- | :--- | :--- | :--- |
| `Apple Walking Steadiness` (Estabilidade de caminhada) | *Não disponível no Health Connect* | **Inexistente** | Métrica proprietária dos acelerômetros/giroscópios do iPhone/Watch via CoreMotion. |
| `Walking Speed` / `Step Length` / `Asymmetry` | *Não disponível no Health Connect* | **Inexistente** | Métricas exclusivas de locomoção do HealthKit. |
| `HKCategoryTypeIdentifierFallEvent` (Queda) | *APIs OEM (Wear OS Safety)* | **Inexistente no HC** | Disponível apenas via serviços de segurança do fabricante (ex: Samsung / Pixel Watch Emergency). |

#### 11. Arquitetura de Sistema, Queries e Sincronização

| Recurso / API no Apple HealthKit | Equivalente no Android Health Connect | Paridade | Observações de Engenharia |
| :--- | :--- | :--- | :--- |
| `HKHealthStore.requestAuthorization()` | `PermissionController.createRequestPermissionResultContract()` | **Total** | Fluxo declarativo padrão de permissões em tempo de execução. |
| `HKStatisticsQuery` (Soma, Média, Mín, Máx) | `HealthConnectClient.aggregate(AggregateRequest)` | **Total** | Agregação nativa de dados (ex: soma de passos, média de FC). |
| `HKAnchoredObjectQuery` (Apenas novos registros pós-âncora) | `HealthConnectClient.getChangesToken()` + `getChanges()` | **Total** | Essencial para sincronização diferencial offline-first eficiente. |
| `HKObserverQuery` + `enableBackgroundDelivery()` | Background Read Permission (`PERMISSION_READ_HEALTH_DATA_IN_BACKGROUND` - Android 14+) | **Parcial** | O iOS acorda o app silenciosamente via SO. No Android, a leitura em segundo plano exige permissão especial concedida pelo usuário nas configurações do sistema. |
| Deduplicação de Múltiplas Fontes (Apple Watch vs iPhone vs Apps) | Prioridade de Fontes e `DataOrigin` | **Total** | Ambos permitem filtrar por dispositivo de origem ou priorizar fontes confiáveis para evitar duplicidade de passos/sono. |

### 9.3 Onde a função existe e a sincronia não

1. **State of Mind:** existe nas duas plataformas. No iPhone espelha o HealthKit. No Android fica no registro local, sem Health Connect.
2. **Medicações e janela de eficácia:** a agenda, a dose e a barra existem nas duas plataformas. No iPhone, o Lumen lê os remédios e as doses do app Saúde; a API da Apple não deixa apps de terceiros gravarem dose, então a dose marcada no Lumen fica no Lumen.
3. **Luz do dia e áudio:** o card existe nas duas plataformas. No iPhone a leitura vem do HealthKit. No Android o registro é local, feito pela pessoa. Sem amostrar microfone ou sensor de luz para imitar o relógio.
4. **HRV:** SDNN no iOS e RMSSD no Android. A unidade fica no domínio. Sem fundir as duas numa métrica falsa.

### 9.4 Priorização Clínica para Neurodivergência & Saúde Mental (TDAH, TEA, Transtornos de Humor)

Em contextos de neurodivergência e saúde mental, o valor dos dados de saúde não é registrar métricas passivas, mas **detectar precocemente sinais de desregulação neuroquímica, sobrecarga do sistema autônomo e fadiga executiva** para prevenir paralisia (*ADHD paralysis*), sobrecarga sensorial (*meltdown/shutdown*) e *burnout*.

Abaixo, os dados biométricos e contextuais são classificados por nível de impacto e prioridade de produto no Lumen:

| Prioridade | Métrica / Recurso | Relevância Neurobiológica & Clínica | Status no Lumen | Aplicação Prática no App |
| :---: | :--- | :--- | :---: | :--- |
| 🥇 **P0** | **Sono REM & Latência/Despertares** | Regulação afetiva e consolidação de memória. Déficit de REM gera desregulação emocional severa, impulsividade e névoa mental (*brain fog*). Despertares frequentes refletem atraso circadiano (DSPS). | ✅ Implementado (`S01`–`S03`) | Alertar quando REM < 75 min e correlacionar com dias paralisados ou esgotados. |
| 🥇 **P0** | **Variabilidade Cardíaca (HRV — SDNN / RMSSD)** | Biomarcador de ouro do tônus vagal parassimpático. Quedas abruptas sinalizam hiperexcitação simpática ("luta ou fuga"), esgotamento pré-burnout ou crise de pânico iminente. | ✅ Implementado (`S04`, `S07`) | Indicador matinal de resiliência ao estresse ("bateria biológica"). |
| 🥇 **P0** | **Valência Rápida & State of Mind** | Combate à alexitimia (dificuldade de nomear emoções, comum em ~50% dos neurodivergentes). Micro-registro em ~5s remove a fricção do diário longo. | ✅ Implementado (`C01`–`C06`, `SM01`) | Cruzamento direto de estados emocionais com fatores ambientais e sono. |
| 🥈 **P1** | **Medicação & Janela de Eficácia (Crash)** | Estimulantes têm janela terapêutica estreita. O término da ação gera um "crash dopaminérgico" transitório com disforia e irritabilidade. | ✅ Barra / 🔎 aviso (`M04` ✅, `FUT-21`) | A barra existe. O aviso ~1h antes fica em Pesquisar mais. |
| 🥈 **P1** | **Exposição Sonora (dB Ambiental & Fones)** | Hipersensibilidade a processamento sensorial em TEA/TDAH. Estímulos sonoros acumulados (>70 dB) drenam energia executiva sem percepção consciente. | ✅ Card / 🔮 alerta (`S05` ✅, `FUT-37`) | O card existe. O alerta proativo fica para depois e não é prioridade. |
| 🥈 **P1** | **Tempo em Luz Natural (Daylight)** | Luz solar matinal ativa o núcleo supraquiasmático, disparando dopamina e sincronizando o ritmo circadiano. Pessoas com TDAH em hiperfoco tendem ao isolamento escuro. | ✅ Implementado (`S05`, `S07`) | Insight: correlaciona pouca luz solar com humor deprimido e insônia à noite. |
| 🥈 **P1** | **Ciclo Menstrual & Modulação Hormonal** | O estrogênio potencializa a dopamina; na fase lútea tardia (queda de estrogênio), estimulantes perdem eficácia e sintomas de TDAH/TDPM disparam. | ✅ local (`J1`) | Opt-in no Perfil: a pessoa marca o início da menstruação, o Lumen estima a fase pela média e compara o foco disperso/travado da lútea tardia com o resto do ciclo. Sem leitura do app de saúde nesta fase (decisão de 2026-11-27; a leitura e o uso como contexto da LLM estão no FUT-38). No Dia, perfil feminino recebe a pergunta uma vez e, com o ciclo ligado, vê o dia e a fase com o atalho Começou hoje. |
| 🥉 **P2** | **Frequência Cardíaca de Repouso (RHR)** | Monitoramento de efeitos colaterais de psicoestimulantes e somatização de ansiedade (distinguir procrastinação por falta de dopamina vs. paralisia por ansiedade). | ✅ (`S04`, `J3`) | RHR diário nos cards; no DayDigest, cada dose tomada mostra a FC máxima e a média até o fim da duração cadastrada, em destaque quando a máxima passa 40 bpm acima do repouso. |
| 🥉 **P2** | **Passos & Inércia Motora** | O movimento aeróbico estimula a liberação de dopamina e BDNF, atuando como "resgate" da inércia. Dias com <2.000 passos coincidem com paralisia executiva. | ✅ (`S04`, `I6`) | Passos diários nos cards; abaixo de 2.000 depois das 14 h, a linha do Primeiro passo no Dia sugere uma volta curta. |
| 🥉 **P2** | **Hidratação & Cafeína** | Estimulantes inibem a sede e aumentam diurese. Cafeína excessiva combinada a estimulantes dispara taquicardia e ataques de pânico. | ✅ (`R04`, `J2`) | Água na rotina; chips de cafeína e álcool no Check-in (`MoodEntry.intakeTags`), mostrados no DayDigest. |

### 9.5 WhatsApp

`url_launcher` com deep link; fallback clipboard.

### 9.6 Notificações

`flutter_local_notifications` com init única (`LocalNotificationsHost`). Sem `Timer` periódico. Permissão negada não inventa aviso: a UI mostra o estado real e o CTA abre `SystemSettings` (sem WebView, sem `MethodChannel` na tela).

**Níveis de aviso** (`ReminderLevel` em `lib/core/notifications/reminder_level.dart`), iguais para remédio e tarefa e escolhidos no `ReminderLevelPicker` da gaveta de cada um. O JSON guarda os valores antigos de `TaskAlertStyle` (`notification` / `alarm` / `insistent`), então tarefa salva não migra; remédio sem o campo lê Alarme. O seletor mostra só os nomes dos níveis; texto extra aparece apenas quando a permissão de alarmes foi negada.

- **Notificação** — aviso comum do sistema. Foco ou Não Perturbe mandam.
- **Em destaque** — Android: canal de alarme, importância máxima, volume de alarme. iPhone: `.timeSensitive` (sem o entitlement Time Sensitive, quem decide é o sistema).
- **Alarme** — iPhone com iOS 26+: alarme do sistema (AlarmKit, `ios/Runner/SystemAlarmBridge.swift`, canal `dev.prism.lumen/system_alarm`, `lib/integrations/system/system_alarm.dart`). Tela cheia, toca no silencioso e no Foco, botões Tomar/Concluir e Adiar. A notificação local continua agendada, sem som, para guardar as ações na Central. iOS 17–25 ou permissão negada: chega como Em destaque, e o seletor mostra o aviso com atalho para Ajustes (`NSAlarmKitUsageDescription` no `Info.plist`). Android: alarme exato, tela cheia e som repetindo (`FLAG_INSISTENT`) até a resposta.

Alarme do sistema no iPhone: remédio vira um alarme semanal por horário (`weekly` nos dias do remédio); tarefa vira um alarme único no primeiro aviso da janela, e a insistência segue nas notificações. Os botões rodam no processo do app sem o Dart: Adiar reagenda um alarme único na hora (15 min no remédio, o intervalo da tarefa) e os dois botões deixam o toque numa fila que o Dart aplica na abertura e no resume (`LocalNotificationsHost.consumeSystemAlarmTaps`), pelo mesmo caminho da ação da notificação. O toque vale pela hora em que a pessoa tocou, mesmo que o app só abra no dia seguinte: a dose e a tarefa marcadas são as daquele momento. O Dart é a fonte da verdade: cada sync troca o grupo inteiro (`med` / `task`).

O aviso de dose leva o dia da semana. Respondido depois da meia-noite, no dia seguinte ou em outro fuso, ele marca a dose que pedia (`doseSlotFor`). Os botões de "Já tomou?" funcionam com o app fechado.

**Remédios** — canal por nível (`medication_reminders` = Alarme, `medication_reminders_highlight`, `medication_reminders_quiet`): cada horário ativo vira um aviso semanal no fuso do aparelho; Tomar grava a dose, Adiar empurra 15 minutos, toque no corpo abre Remédios. Fora do horário silencioso de tarefas.

Uma dose já resolvida antes da hora troca o aviso semanal daquele horário por avisos únicos nas semanas seguintes (até 4, com teto de 48 avisos de dose, porque o iPhone aceita 64 pendentes) e volta ao semanal na primeira sincronização depois do horário. O plugin ignora a data do primeiro aviso repetido, então adiar o semanal não bastaria. Marcar a dose também tira da Central o aviso já entregue e não pede permissão.

**Tarefas** — canais `task_reminders` / `task_reminders_alarm`: aviso no horário, nagging no intervalo escolhido, Concluir/Adiar; o toque no corpo abre a aba Dia na raiz, onde a tarefa está no checklist.

**Consultas** — canais `appointment_reminders` / `appointment_reminders_alarm` (T10): aviso sem botão na véspera e antes da consulta; o toque abre a Pasta clínica. **Check-in** — canais `checkin_reminders` / `checkin_reminders_alert` (C11): o toque abre o Dia. Os dois usam `PassiveReminderScheduler` (`lib/core/notifications/`), que troca o grupo inteiro e só reagenda quando a lista muda; o toque passa por `ReminderNotificationBus` até o `ShellNotificationRouter`. Nenhum dos dois entra no horário silencioso de tarefas.

**Preparo para dormir** — canais `bedtime_reminders` / `bedtime_reminders_alert` (S09): um aviso sem botão no começo do preparo, pelo mesmo `PassiveReminderScheduler`; o toque abre o Dia. Nada é agendado depois da hora de dormir. O aviso de fechamento do dia sai pelos canais do check-in.

Horário silencioso (`noa_task_quiet_hours_v1`, padrão 22:00–07:00) empurra só o aviso de **tarefa** para depois da janela. Remédio continua no horário.

Permissão de notificação desligada: CTA `SystemSettingsTarget.notifications`. Exact alarm ausente no Android: CTA `SystemSettingsTarget.app` (ficha do app; o bridge não tem destino dedicado à tela “Alarmes e lembretes”).

Com o app fechado, o aviso já está agendado no SO (`AlarmManager` / `UNUserNotificationCenter`) e não depende do processo do Lumen. Isso **não** promete furar Foco, Não Perturbe, economia de bateria nem horário exato sem a permissão de alarmes do Android.

### 9.7 Tradução

doloc.io a partir de `app_pt.arb` → en/es/ja. Ver [i18n.md](./i18n.md).

---

## 10. i18n, tema e design system

### i18n

A fonte das strings é `lib/l10n/app_pt.arb`, lida por `AppLocalizations.of(context)` ou `appLocalizationsProvider`. O locale segue a preferência do **sistema**, sem seletor no app; o atalho em Ajustes abre o SO. Labels de SoM usam mapas por `languageCode`, fora do ARB.

### Tema

- Gate: `lumenUsesLiquidGlass()` (iOS) / `lumenUsesMaterialChrome()` (Android e demais)
- **iOS:** `CupertinoApp` + `AppTheme.iosEngineTheme` no `builder` (Material transparente) + Liquid Glass **só no chrome** (HIG)
- **Android:** `MaterialApp` + `AppTheme.androidTheme` (M3 visível: ripple/`InkSparkle`, `NavigationBarTheme`, `Card`, elevação FAB, predictive back)
- Direção visual: **Organic Biophilic** (wellness, cantos orgânicos, sage/teal, motion suave; tipografia do sistema recalibrada — sem fonte custom na UI). No iOS o texto corrido usa o tracking do SF Pro por tamanho; no Android fica o padrão do Material
- Tokens compartilhados: `AppColors`, `AppSpacing`, `AppRadii`, `LumenGlassLevel` (`clear` / `tinted` / `solid`)
  - Primária/CTA `#1FAF8A`, soft `#E3F4EE`; acento sage `#5F7A6C` / soft `#E8EEEA`; Primeiro passo coral `#FF8A5C`
  - Fundo claro sage-stone `#F2F5F3` (sem lilás); escuro `#141816`; cards `#FFFFFF` / `#1C211E`
  - `AppSpacing.section` 24; raios `card` 24, `sheet` 36, `input` 18 (`button` / `buttonMaterial` inalterados)
  - Nível de vidro: vem só do sistema (desde 2026-11-11 o app não tem seletor nem atalho para isso). Reduzir Transparência → `solid`; Aumentar Contraste → `tinted` + borda; padrão `clear`. A chave antiga `noa_glass_level_v1` deixou de ser lida. Spec: `docs/DESIGN_LIQUID_GLASS.md`
- Wrappers: `GlassSurface`, `GlassSheet`, `GlassChip` e o toast são sólidos no iOS; `GlassNavBar`, `GlassIconButton` (inclusive os da `GlassAppBar`) e `LumenFab` usam o vidro do sistema no iOS 26+; Android resolve para M3
- Vidro nativo (`cupertino_native_better ^2.6.0`, desde 2026-11-11): no iOS 26+ a `GlassNavBar` é o `CNTabBar` (a `UITabBar` do sistema, com SF Symbols) e os botões circulares e o FAB usam `LiquidGlassContainer`. O vidro é sempre o `regular`: o Liquid Glass de Ajustes do iPhone decide o resto. Com Aumentar Contraste ganha a tinta da cor do card; com Reduzir Transparência o Flutter desenha tudo opaco. No iOS 17–25 o chrome é opaco. A barra nativa encosta na borda de baixo (a `UITabBar` já guarda o indicador de início), mede a própria altura (`GlassNavBar.nativeExtent`) e o shell reserva esse espaço sob as abas; a seleção segue a aba de destino, sem passar pelas do meio. Gate: `lumenUsesNativeGlass`. O `CNTabBarRouteObserver` no `CupertinoApp` tira o vidro de trás de gavetas e diálogos. Detalhe em `docs/DESIGN_LIQUID_GLASS.md`
- Nav ativa usa primary (não acento); empty states com ícone + copy humana em `GlassSurface` sólido
- iOS: Impeller ligado, sem `FLTEnableFlutterGPU` (só o shader antigo pedia); `LumenGlassScope` no `CupertinoApp.builder`
- Os limites responsivos ficam em `responsive.dart` (`kMinBodySecondary` e outros).

### Linha-base de hardware (glass iOS + Material Android)

Referência de QA — não é listing de loja. `minSdk` 26 / iOS deploy 17; glass pleno no iOS exige Impeller.

| Faixa | Aparelhos | Visual |
|-------|-----------|--------|
| Alvo confortável | iPhone 13+ / SE 3ª; Pixel 7+ ou S22+ (≥6 GB, Android 12+) | iOS: vidro pleno no chrome; Android: M3 60 fps |
| Mínimo usável | iPhone XS–11 (iOS 17); mid-range API 29+ (A54 / ~4–6 GB) | iOS 17–25: chrome opaco, sem vidro; Android: M3 |
| Fora do foco | Emulador sem GPU, Web, Windows/Linux | Material / sem refração |

Smoke: iPhone 14/15, Pixel 7/8 (ou S23), um mid-range Android. No iOS o glass puxa GPU; no Android o custo é o de Material 3 padrão.

### Navegação atual

Quatro abas no `LumenShell` (`PageView` + `GlassNavBar`), cada uma com `Navigator` aninhado. Sem `go_router` (FUT-52). Sem quinta aba. **iOS:** dock flutuante liquid glass; conteúdo full-bleed atrás da cápsula; inset em `MediaQuery.padding`. **Android:** `Scaffold.bottomNavigationBar` + `NavigationBar` M3 (`extendBody: false`) — body empurrado, sem overlap; `reservedBottom`/`fabClearance` viram folga mínima. O shell e as abas usam `resizeToAvoidBottomInset: false`: teclado **não** sobe a tab bar nem as páginas; só gavetas via `showLumenSheet` / `LumenKeyboardInset` redimensionam. Telas empilhadas usam `GlassScaffold` + `GlassAppBar` (iOS: body abaixo de `reservedTop`; Android: `AppBar` no slot do `Scaffold`). No iOS a `GlassAppBar` não tem cápsula: voltar e ações são `GlassIconButton` circulares e o título fica centralizado, fora do vidro, no mesmo padrão do cabeçalho de Remédios. Tela sem ação não mostra botão de vidro além do voltar. As raízes das abas **não** usam `GlassAppBar`; ações ficam no cabeçalho do corpo via `GlassIconButton`. Bottom sheets: `showLumenSheet` + `useRootNavigator: true` + `GlassSheet` (glass no iOS / superfície M3 no Android).

| Aba | Raiz |
|-----|------|
| Início | `HomeFichaScreen` (painel de leitura) |
| Dia | `DailyRoutineScreen` |
| Remédios | `MedicationsScreen` |
| Pasta clínica | `ClinicalFolderScreen` |

Regras da navegação:

- **Início olha, Dia faz.** Cards do Início são atalhos de leitura. Toda edição mora no Dia, em Remédios ou na Pasta clínica.
- **Cada tela empilhada tem uma pilha dona.** Uma porta pode trocar de aba, mas nunca empilha tela em outra aba.
- **Cada aba guarda onde parou.** Trocar pela barra (`_onNavSelected`) preserva as duas pilhas, e tocar de novo na aba ativa volta à raiz. Atalho e notificação (`_openTab`) abrem a aba de destino na raiz sem mexer na de origem.
- **Um lugar canônico por dado editável.** Fora dele o dado aparece só como resumo que leva até lá.
- **Uma porta por ação em cada tela.** Adicionar é o FAB; estado vazio tem o próprio botão.
- **Profundidade máxima:** raiz da aba → uma tela → gaveta.

O arrasto lateral entre abas continua, travado quando a aba tem tela empilhada. A aba Início não consome o back do aparelho (`PopScope` / gesto iOS).

Portas canônicas (helpers em `lib/app/lumen_shell.dart`; o toque na notificação passa por `ShellNotificationRouter`, em `lib/app/shell_notification_router.dart`, que abre a aba uma vez a cada 2 s):

- **Tarefas:** `openTasksHub` empilha `TasksHubScreen` na pilha do Dia, a partir de “Ver todas as tarefas”.
- **Meus dias:** `openRoutineCalendarScreen` empilha na pilha do Início, a partir de “Ver calendário”.
- **Energia e foco:** `openEnergyFocusScreen` empilha na pilha do Início, a partir do card da curva.
- **Detalhe do card semanal:** `openClinicalDetail` empilha na pilha da Pasta clínica.
- **Seus padrões:** `openPatternsScreen` empilha na pilha do Início, a partir do card de padrões.
- **Perfil:** `openProfileScreen` abre no navegador raiz, por cima das abas e sem a barra, a partir do avatar. A engrenagem do Perfil abre os Ajustes (`openSettingsScreen`) na mesma pilha raiz; volta-se pelo botão ou pelo gesto.
- **Pasta clínica, Dia, Remédios:** `openClinicalFolderScreen`, `openRoutineScreen` e `openMedicationsScreen` abrem a aba na raiz.

Check-in, Primeiro passo e Acalmar agora moram só na aba Dia. O toque na notificação de remédio abre Remédios; o de tarefa abre o Dia.

### Protótipo visual (Stitch, 2026-09-24)

Requisitos em [PRD.md](PRD.md). Arquivos em `Design/`:

| Pasta | Tela |
|-------|------|
| `lumen_in_cio_home_hub` | Home |
| `lumen_check_in_r_pido` | Check-in |
| `lumen_rotina_foco` | Rotina |
| `lumen_medica_es_janela` | Medicação |
| `lumen_des_trava_anti_paralisia` | Des-Trava |
| `lumen_hub_cl_nico` | Hub clínico |
| `lumen_minimalist_mark` | Marca (SVG) |
| `soft_liquid_glass/DESIGN.md` | Tokens exportados |

O YAML do Stitch marca `primary` como `#006c53` e `#1FAF8A` como `primary-container`. No app, o preenchimento dos CTAs continua `#1FAF8A`. Fundo do app permanece sólido, sem orbes. O protótipo mede água em mililitros; a rotina atual conta copos (`R04`). O título “Sessão Descongelar” do HTML não substitui o nome de produto Des-Trava.

---

## 11. Tasks de desenvolvimento (estado atual)

Use esta lista como board. Tasks usam letra do epic + número sem zero (`H3`, `B7`). Features da §6 usam prefixo + dois dígitos (`CAL03`, `H03`). Não confundir os dois sistemas — ver [Como ler os IDs e as siglas](#como-ler-os-ids-e-as-siglas).

### Epic A — Fundação (concluído)

- [x] A1 Bootstrap Flutter + Riverpod + SharedPreferences
- [x] A2 Design system Soft Liquid Glass
- [x] A3 Home hub com CTAs principais
- [x] A4 i18n 4 locales + pipeline doloc
- [x] A5 Tema claro/escuro/sistema

### Epic B — Humor & rotina (concluído / polish)

- [x] B1 MoodEntry + repository
- [x] B2 Quick check-in modal completo
- [x] B3 Daily routine screen + save
- [x] B4 State of Mind editor + labels
- [x] B5 Unificar flag “med tomada” (check-in × rotina × MedicationLog): o chip do Check-in segue as doses de hoje e, ligado sem dose tomada, o Salvar marca a dose devida em `MedicationLog` (Fase 1, etapa 1.5; ver C04)
- [x] B6 Nome do usuário dinâmico: vem de `UserProfile.name` (`profileDisplayName`); nenhum nome fixo em `lib/` (auditoria da Fase 1, 2026-10-31)
- [x] B7 Check-in grava State of Mind sozinho (espelho HealthKit iOS 18+; cópia local sempre). Fase 0.4: nome único Check-in; o caminho rápido grava `MoodEntry` e funde o SoM no snapshot do dia (`mergeTodayStateOfMind`, sem N snapshots); `DayDigest` lê SoM só dos snapshots

### Epic C — Medicações

- [x] C1 Modelo Medication + MedicationLog
- [x] C2 UI lista + add sheet + card ações
- [x] C3 Efficacy window
- [x] C4 Import Apple meds
- [x] C5 Agendar notificações recorrentes por horário
- [x] C6 Deep link notificação → tela meds / ação tomada
- [x] C7 Dose events no Health: a API de Medicamentos do HealthKit é só leitura para apps de terceiros; o item virou leitura e merge consistentes das doses do Saúde (Fase 1, etapa 1.3; ver M07)
- [x] C8 UI de vincular med local ↔ Apple concept (Fase 1, etapa 1.2; ver M09)
- [ ] C9 Histórico multi-dia de adesão (gráficos)
- [x] C10 Aviso gentil de rebote perto do fim da janela (lanche leve e água), só dentro do app (Fase 1, etapa 1.8; ver M04)
- [x] C11 Atalho de mensagem para renovar a receita quando o estoque está baixo (Fase 1, etapa 1.7; ver M05)

### Epic D — Health & insights

- [x] D1 HealthService abstrato + AppleHealthService
- [x] D2 Sleep + recovery cards
- [x] D3 CorrelationEngine (vários insights), trocado pelo `PatternEngine` na Fase 3
- [x] D4 Consent + mirror rotina
- [x] D5 Bridge luz/áudio/SoM/meds
- [x] D6 Implementação sólida Health Connect (Android)
- [ ] D7 Cache local de snapshots Health (offline resiliente)
- [x] D8 Onboarding guiado na 1ª abertura (intro + permissões já usadas; FUT-01 narrativo continua no backlog)
- [x] D9 Insights com período configurável e confiança estatística (Fase 3, etapas 3.1 e 3.2; ver S07 e S12)

### Epic E — Export clínico

- [x] E1 Hub + WhatsApp formatter
- [x] E2 Share card PNG
- [x] E3 PDF generator rico
- [x] E4 Perfil paciente: nome, e o acompanhamento informado pela pessoa no cabeçalho do PDF e do WhatsApp (`careContextExportLines`, marcado como informado por ela; a anotação segue "Ocultar notas íntimas"). O card visual não leva
- [x] E5 Seletor de período 7/14/30 na UI: chips na Pasta clínica (T08)
- [x] E6 Export mais completo no primeiro teste: PDF, WhatsApp e card levam os salvamentos da rotina (hora, Foco do dia, água, hábitos, medicação, reflexão e notas; o toggle esconde reflexão e pauta). A Fase 1 (etapa 1.1) fechou a adesão real de dose e o sono do período inteiro. Fase 0.3 (feedback) entregou o resto do item:

  | Ponto | Estado |
  |-------|--------|
  | Pauta e fechamento (`therapistNotes` / `eveningReflection`) | ✅ WhatsApp e PDF levam quando `hideIntimateNotes` está desligado |
  | Tarefas do período | ✅ bloco "Lista de tarefas" (feita / aberta) em WhatsApp e PDF, via `taskExportLines` |
  | Humor / SoM | ✅ `MoodEntry` e/ou labels SoM do snapshot contam no estado emocional; legível com uma fonte só |
  | Card visual | ✅ nunca leva pauta nem fechamento, mesmo com o toggle desligado |
  | Adesão real de dose, sono do período inteiro | ✅ Fase 1, etapa 1.1: seção Doses (T09), sono e recuperação do período escolhido, tabela de sono sem corte em 7 noites; a pré-visualização do PDF passou a usar o mesmo recorte de período e o Check-in sem nota livre, como o envio da Pasta clínica |
- [x] E7 Export JSON das chaves locais (`noa_*`) em Configurações; CSV clínico ainda fora
- [x] E8 Toggle para ocultar notas íntimas na exportação (PRD §4.6)

  | Ponto | Estado |
  |-------|--------|
  | Onde | `ClinicalFolderScreen` (4ª aba), `SwitchListTile` "Ocultar notas íntimas" com `Semantics` e ajuda |
  | Padrão | `hideIntimateNotes` ligado (seguro); estado local da tela, sem chave de prefs nova |
  | Desligado | WhatsApp, PDF e `TherapistReportScreen` incluem pauta e fechamento; a seção "Para a terapia" mostra o período na pasta |
  | Ligado | pauta e fechamento ficam fora de todos os formatos |
  | Card | sempre sem notas íntimas, independente do toggle |
- [x] E9 Data da próxima consulta no perfil do profissional (Fase 1, etapa 1.6; ver T02)

### Epic F — Des-Trava

- [x] F1 Fluxo 3 passos + timer
- [x] F2 Variantes por contexto: quatro situações, sugeridas pelo check-in (U05)
- [x] F3 Histórico “quantas vezes usei esta semana”
- [x] F4 Integração opcional: o passo vira tarefa diária na Central de Tarefas (U07)

### Epic G — Qualidade & release

- [ ] G1 Cobertura de testes unitários (domínio + engine). Em 2026-12-07 todo arquivo de `domain/` e `data/` das features tem teste, exceto prefs de poucas linhas; entraram `period_export_stats_test`, `passive_reminder_plans_test` (avisos de consulta e de check-in) e `cycle_day_tool_test`. Em 2026-12-28 entraram os serviços de lembrete de remédio e de tarefa (`medication_reminder_service_test`, `task_reminder_service_test`), contra um aparelho simulado
- [ ] G2 Testes de widget por feature crítica
- [ ] G3 CI (analyze + test + gen-l10n check)
- [x] G4 Política de privacidade revisada em 2026-10-31 (alarme do iPhone, remédios e doses do app Saúde, próxima consulta, pedido de receita). A Nutrition Label no App Store Connect é passo da pessoa
- [ ] G5 Screenshots App Store / Play
- [x] G6 Primeiro TestFlight: build 0.5.0 (11) enviado pelo Organizer do Xcode em 2026-10-31 e aceito pelo App Store Connect (processamento da Apple em seguida). O envio pela linha de comando (`xcodebuild -exportArchive`) falhou na conta; o Organizer passou

### Epic H — Calendário e Raio-X (agora)

- [x] H1 Calendário do app (mês e semana) com badges de rotina/check-in + DayDigest
- [x] H2 Ponte com o calendário do celular, nos dois sentidos
- [x] H3 Timeline de 24h com EventKit / compromissos nativos
- [x] H4 Anatomia do dia no hub clínico

### Epic I — Prótese do dia (agora)

- [x] I1 Curva de energia e foco
- [x] I2 Checklist de saída
- [x] I3 Perfil local: `FirstLaunchOnboarding` + `ProfileScreen` (idade, peso, altura, sexo biológico, tom de voz, importar do app de saúde); sem tipo sanguíneo, sem aba própria no shell
- [x] I4 Central de tarefas na Ficha (Hoje / Recorrentes / Pontuais); Dia só checklist. Modo foco e fatiador continuam de fora. Fase 0.7: estilos de alerta honestos na UI (`alarm` = “Em destaque”); horário silencioso só de tarefas; permissão negada com CTA `SystemSettings`; app fechado = entrega agendada no SO, sem prometer Foco/DND
- [x] I5 Gasto de hiperfoco: botão e valor, sem gráfico
- [x] I6 Aviso de inércia: poucos passos abrem o Des-Trava
- [x] I7 Hub de configurações no Perfil (tema, idioma/SO, acessos, export local)
- [x] I8 Início = ficha viva + Pasta clínica + contatos múltiplos (Stitch `Design/Stitch/new/`). Fase 0.8: 4 abas; Tarefas/Meus dias na pilha da Início; Pasta via `openClinicalFolderScreen`; pop-to-root na troca de aba; sem `go_router`. Substituído pela I9
- [x] I9 Navegação 2 (versão 0.6.0): Início vira painel de leitura, Dia grava bloco a bloco com gavetas de Check-in e de notas, pilhas por aba, profissionais na Pasta clínica, Perfil e ajustes numa tela, uma porta por ação

### Epic J — Saúde que saiu do futuro (Fase 1.5)

- [x] J1 Ciclo menstrual, opt-in. Desde 2026-12-07 o Dia tem o bloco do ciclo (`CycleDayTool`): perfil feminino sem resposta vê uma pergunta de uma vez só (Acompanhar / Agora não); com o ciclo ligado, o bloco mostra o dia e a fase estimada, com Começou hoje, Desfazer o de hoje e Outro dia. O Perfil esconde a seção para quem marcou sexo masculino, salvo se já estiver ligada
- [x] J2 Cafeína e álcool no check-in
- [x] J3 Picos de FC depois da dose
- [x] J4 Medidor de bateria mental na tela; o cálculo espera a seção Pesquisar mais

### Epic K — Dia e sono (Fase 2)

Plano e decisões em [DIA_E_SONO.md](DIA_E_SONO.md).

- [x] K1 Dia do Lumen: o app vira no sono (P14)
- [x] K2 Modos dos lembretes de check-in e check-in de fechamento (C11, C12)
- [x] K3 Preparo para dormir, remédio de dormir na hora de dormir e hora planejada contra a real (S09, M11, S10)
- [ ] K4 Sinais de sono do iPhone e do Android (S11): no código, falta o teste num celular

---

## 12. Roadmap

### Fase 0 — MVP interno ✅ (concluída em 2026-10-31)

App usável localmente no iPhone do usuário-alvo: check-in, rotina, meds, sono, insights, export. O protótipo visual desta fase está em `Design/` e o recorte de requisitos em [PRD.md](PRD.md).

**Critério de saída:** uso diário real por ≥1 semana sem crash bloqueante. Cumprido: a semana de uso começou em 2026-10-08 e a fase fechou no commit `998b8c7` (chrome com botões circulares de vidro, níveis de aviso Notificação / Em destaque / Alarme, AlarmKit no iOS 26+, assinatura "from Prism").

### Fase Feedback (subfase da Fase 0)

Correções e melhorias da análise de uso real (confiança do dia, export clínico, check-in, navegação), com canal de feedback primeiro. Plano detalhado por etapas **0.1–0.8:** [FASE_0_FEEDBACK.md](FASE_0_FEEDBACK.md). Princípio: ferramentas de funcionamento pessoal locais antes de trabalho novo de SDK.

**Status (2026-10-31):** 0.1–0.8 **feitas**, semana de uso cumprida. O gate escolheu o **híbrido**: os ajustes da semana (chrome iOS, níveis de aviso, copy pelo guia `WP:AISIGNS`) entraram como hotfix da Fase 0, sem abrir uma Feedback 2, e o restante segue na Fase 1. Detalhe do gate: [FASE_0_FEEDBACK.md](FASE_0_FEEDBACK.md) § “Semana de uso”.

### Primeiro teste — TestFlight

O primeiro uso prático é um TestFlight. O build sobe depois do check-in espelhar o State of Mind sozinho, do material exportado ficar mais completo do que o de hoje, do texto de privacidade dizer o que o app lê e grava, e do lembrete de dose funcionar com o app fechado.

| Item | Prioridade | Epic |
|------|------------|------|
| Check-in grava State of Mind sozinho | P0 | B7 |
| Export mais completo (PDF, WhatsApp e card) | P0 | E6, E8 |
| Texto de privacidade alinhado ao que o app lê e grava | P0 | G4 |
| Escrita consistente do evento de dose | P0 | C7 |
| Vincular medicamento local ao conceito da Apple | P0 | C8 |
| Upload do TestFlight | P0 | G6 |
| Notificações recorrentes de dose | P0 | C5–C6 |

O export cobre sono, humor, recuperação, insights e os salvamentos da rotina (hora, Foco do dia, água, hábitos, medicação do toggle, reflexão e notas). Com "Ocultar notas íntimas", reflexão e pauta ficam de fora. Desde a Fase 1 (etapa 1.1), a dose entra pela adesão real de `MedicationLog` (tomadas, puladas, sem registro por remédio) e a tabela de sono lista todas as noites do período.

C7 e C8 entram nesse build porque a ponte e os campos já existem. Subir o teste com a dose pela metade é o tipo de furo que aparece no primeiro uso. O lembrete também entra: um aviso por horário, Tomar e Adiar, inclusive com o app fechado, e o toque no corpo abre Remédios.

**Estado em 2026-10-31:** B7, C5 e C6 feitos. E6 (adesão real e sono do período), C8, C7 (agora leitura e merge, porque a API de Medicamentos não aceita escrita de terceiros), G4 e G6 viraram o Bloco A da Fase 1 ([FASE_1.md](FASE_1.md), etapas 1.1–1.4). O build sobe no fim desse bloco.

**No mesmo período, sem travar o upload:** histórico semanal do Des-Trava (F3), micro-hábito criado a partir de um passo (F4), teste só do que esse build toca (G1, G2) e CI quando o upload for repetível (G3).

**Depois do primeiro uso real:** gráfico de adesão em vários dias (C9), período e confiança dos insights (D9), exportação CSV/JSON (E7) e screenshots de loja (G5), quando as telas novas existirem.

### Fase 1 — Polish clínico & meds ✅ (concluída em 2026-11-27)

**Objetivo:** adesão e export “prontos para sessão”. **Concluída em 2026-11-27** (etapas 1.1 a 1.8 e a subfase Feedback). Plano por etapas, auditoria de partida e decisões pendentes em [FASE_1.md](FASE_1.md). Não bloqueia a prótese da fase 1.5.

| Item | Prioridade | Epic | Estado |
|------|------------|------|--------|
| Perfil paciente (nome) | P0 | B6, E4 | ✅ já entregue (auditoria) |
| Período no export | P1 | E5 | ✅ já entregue (T08) |
| Onboarding Health + permissões | P1 | D8 | ✅ já entregue |
| Adesão real e sono do período no export | P0 | E6 | ✅ etapa 1.1 |
| Vincular remédio ao Saúde | P0 | C8 | ✅ etapa 1.2 |
| Doses do Saúde sem duplicar | P0 | C7 | ✅ etapa 1.3 |
| Privacidade + TestFlight | P0 | G4, G6 | ✅ etapa 1.4: política, versão 0.5.0 e build 11 enviado ao TestFlight |
| Unificar medicação tomada | P2 | B5 | ✅ etapa 1.5 |
| Próxima consulta no perfil do profissional | P2 | E9 | ✅ etapa 1.6 |
| Mensagem de renovação | P2 | C11 | ✅ etapa 1.7 |
| Aviso de rebote | P2 | C10 | ✅ etapa 1.8 |

### Fase 1 Feedback (subfase da Fase 1)

Teste no iPhone de tudo que a Fase 1 entregou, no build 0.5.0 (11). Roteiro de 35 itens (V01 a V35), triagem dos achados e critério de saída em [FASE_1_FEEDBACK.md](FASE_1_FEEDBACK.md); a lista "Lumen 0.5.0 · Fase 1" do app Lembretes espelha o roteiro. Sem função nova: achado vira correção na série `0.5.x` ou pedido no §13.

**Status (2026-11-27):** subfase fechada. A pessoa deu o roteiro por realizado e abriu a Fase 1.5; o build em uso é o `0.7.6 (17)`.

**Navegação 2 (2026-11-02):** a pessoa pediu para repaginar a navegação, que virava um labirinto com redundância. A mudança entrou como `0.6.0`, fora da regra de correções `0.5.x` da subfase, porque altera telas e fluxo. O roteiro ganhou os itens N01 a N10.

### Fase 1.5 — Prótese executiva (agora)

**Em andamento desde 2026-11-27.** Plano por etapas em [FASE_1_5.md](FASE_1_5.md). Todos os itens da tabela foram entregues no código em 2026-11-27 (etapas 1.5.1 a 1.5.6); falta o teste no aparelho, que vira a subfase Feedback da 1.5.

**Objetivo:** calendário do app ligado ao calendário do celular, timeline do dia e as ferramentas que saíram do futuro.

| Item | Prioridade | Epic |
|------|------------|------|
| Calendário do app (mês e semana) | P0 | H1, CAL02 |
| Ponte com o calendário do celular, nos dois sentidos | P0 | H2, CAL01 |
| Timeline de 24h | P0 | H3, CAL03 |
| Anatomia do dia no hub clínico | P1 | H4, CAL04 |
| Checklist de saída | P0 | I2, VIS02 |
| Curva de energia e foco | P0 | I1, VIS01 |
| Perfil local opcional | P0 | I3, P09 |
| Configurações no Perfil | P0 | I7, H15, P10 |
| Central de tarefas | P0 | I4, TSK01–TSK06 |
| Gasto de hiperfoco: botão e valor | P1 | I5, EXP01 |
| Aviso de inércia (Des-Trava) | P0 | I6 |
| Ciclo menstrual, opt-in | P1 | J1 |
| Cafeína e álcool no check-in | P1 | J2 |
| Picos de FC depois da dose | P1 | J3 |
| Medidor de bateria mental na tela | P1 | J4 |

O cálculo da bateria mental e o aviso de crash não entram nesta tabela. Estão em [Pesquisar mais](#pesquisar-mais). Cooldown, contador de dinheiro salvo e gráficos de hiperfoco continuam no §13. Tom de voz (P08 / FUT-76) também: nesta rodada não teve decisão.

**Meta:** companion diário com calendário, timeline e tarefas.

### Fase 2 — Ponte de saúde e resiliência (aberta em 2026-12-07)

A função já existe nas duas plataformas (§9.0). Esta fase é a sincronia onde os dois SDKs têm o tipo, mais cache e notificações no Android. Não é “a tela espera o SDK”.

| Item | Prioridade | Estado |
|------|------------|--------|
| Ponte mútua onde os dois SDKs têm o tipo (sono, recuperação, água, mindfulness) | P0 | 🟡 água e mindfulness ✅ (2026-12-07); sono e recuperação não têm dado do Lumen para gravar |
| Cache Health offline | P1 | 🔎 o plugin devolve lista vazia no erro, então o cache não separa falha de permissão retirada; espera decisão |
| Notificações Android estáveis | P0 | pendente de teste em aparelho |
| Testes engine + repos | P1 | ✅ domínio, repositórios e serviços de lembrete cobertos |
| Dia e sono: o dia vira no sono, fechamento do dia, preparo para dormir e sinais do aparelho ([DIA_E_SONO.md](DIA_E_SONO.md)) | P0 | 🟡 no código em 2026-12-11 (K1–K4); falta o teste num celular |

**Meta:** v1.2 dual-platform.

### Fase 3 — Inteligência & personalização (aberta em 2026-12-28)

Plano, decisões e etapas em [FASE_3.md](FASE_3.md). As três linhas estão no código; falta o teste num celular.

| Item | Prioridade | Estado |
|------|------------|--------|
| Des-Trava contextual | P1 | ✅ U05, U07 |
| Mais regras de correlação + transparência (“com base em N dias”) | P1 | ✅ S07, S12 |
| Lembretes suaves de check-in (não spam) | P2 | ✅ C11 |
| Pedidos de uso da pessoa (2026-12-28): dose antes da hora sem aviso, tela Energia e foco, Primeiro passo e Acalmar agora, widget, gasto impulsivo e detalhe do card clínico | P0 | ✅ no código (M03, VIS04, U08, VIS05, EXP06, T11) |

Crash predictor e bateria biológica foram para Pesquisar mais. O alerta sonoro ficou no backlog, sem pressa. A inércia foi para a fase 1.5. Os gráficos de adesão ficam para depois do primeiro uso.

**Meta:** v1.3 “padrões confiáveis”.

### Fase 4 — Conta opcional & sync (futuro)

Ver §13. Só após validar retenção local.

```
Fase 0 ✅ (2026-10-31)
        │
        ▼
Fase 1: Bloco A = TestFlight (E6 + C8 + C7 leitura + G4 + G6)
        Bloco B = B5 + E9 + C11 + C10
        │
        ▼
Fase 1.5 (calendário, timeline, tarefas)
        │
        ▼
Fase 2 (ponte de saúde) ──► Fase 3 (insights) ──► Fase 4 (conta)
```

### Pesquisar mais

Ideias que ficam fora da implementação até a pergunta ter resposta. Não são backlog solto e não são fase.

| Tema | O que já existe | O que falta decidir |
|------|-----------------|---------------------|
| Crash predictor (FUT-21) | Horário da dose, duração da janela e a barra de eficácia | Se o aviso é só o fim da duração cadastrada, cerca de 1h antes, ou se espera um modelo. Sem inventar farmacocinética. |
| Bateria biológica (FUT-36) | REM da noite e HRV do dia, já nos cards | Pré-implementação: um bloco que junta esses dois números, sem nota única e sem recalibrar a lista de tarefas. Estudar como cruzar SDNN e RMSSD sem métrica falsa, qual limiar vira dia curto, e se o resultado muda a carga do dia ou só informa. O medidor VIS03 / J4 usa este estudo. |

---

## 13. Backlog / features futuras

> Área reservada para ideias **não comprometidas**. Mova para o roadmap (§12) só com prioridade e epic.

### 13.1 Produto / UX

| ID | Ideia | Notas |
|----|-------|-------|
| FUT-01 | Onboarding narrativo opcional | Boas-vindas, valores Lumen e consentimento local (100% pulável) |
| FUT-03 | Widgets de check-in e de próxima dose | O widget "Cadê minhas coisas?" saiu em 2026-12-28 (VIS05); estes dois continuam aqui |
| FUT-04 | Shortcuts / App Intents “check-in” | Os atalhos de sono (Preparar para dormir, Fechar o dia, Fui dormir) entraram em 2026-12-11 (S11); o atalho de check-in rápido continua aqui |
| FUT-05 | Modo “dia difícil” (UI reduzida) | menos estímulos |
| FUT-06 | Rotina com templates (dias úteis / fds) | |
| FUT-07 | Reflexão noturna com prompt guiado | |
| FUT-08 | Streaks **não punitivos** (opcional, off by default) | |
| FUT-09 | Dark mode automático por horário de sono | |
| FUT-10 | Acessibilidade: Dynamic Type + Reduce Motion | |
| FUT-11 | Nota de voz no check-in e nas notas de terapia | PRD pede; hoje só texto |
| FUT-12 | Bloqueio biométrico (Face ID / Touch ID) | fora do MVP local |

### 13.2 Medicação

| ID | Ideia | Notas |
|----|-------|-------|
| FUT-20 | Protocolo multi-dose complexo | PRN, efervescente |
| FUT-22 | Interação med × sono no insight | |
| FUT-23 | Inventário / foto da caixa | |
| FUT-24 | Compartilhar plano de meds com prescritor (PDF dedicado) | |

### 13.3 Saúde & dados

| ID | Ideia | Notas |
|----|-------|-------|
| FUT-32 | Localização aproximada / clima (opt-in) | Correlacionar luz solar/pressão com humor |
| FUT-33 | Import CSV histórico | |
| FUT-34 | Export GDPR / exclusão total com 1 toque | |
| FUT-35 | Watch complication / app watchOS | Ações rápidas de check-in / tomar dose |
| FUT-37 | Alerta proativo de sobrecarga sensorial acústica | Adiado, sem prioridade. O card de ambiente continua |
| FUT-38 | Ciclo pelo app de saúde e como contexto da LLM | Ler os inícios de `HKCategoryTypeIdentifierMenstrualFlow` (iOS) e `MenstruationPeriodRecord` / `MenstruationFlowRecord` (Health Connect), paridade Total na §9.2, como segunda fonte ao lado da marcação manual, sem duplicar o mesmo dia. Pede permissão nova de leitura nos dois sistemas, então só entra com decisão da pessoa. A leitura do ciclo (`CycleReading.toMap`) já sai em formato estável para virar contexto de um assistente, marcada como estimativa de calendário, nunca como diagnóstico |

### 13.4 Clínico / B2B

| ID | Ideia | Notas |
|----|-------|-------|
| FUT-40 | Portal web somente-leitura para terapeuta | auth + consent |
| FUT-41 | Código de vínculo paciente↔clínica | |
| FUT-42 | Templates de relatório por especialidade | psiq / TCC |
| FUT-43 | Escalas validadas (ASRS, PHQ-9) opcionais | não diagnóstico |

### 13.5 Plataforma

| ID | Ideia | Notas |
|----|-------|-------|
| FUT-50 | Conta Apple/Google opcional + backup iCloud/Drive | |
| FUT-51 | Sync multi-device E2E | |
| FUT-52 | go_router + deep links | |
| FUT-53 | Feature flags remotas | |
| FUT-54 | Crashlytics / analytics privacy-first | |
| FUT-55 | Monetização: freemium clínico / família | TBD ética |
| FUT-56 | Criptografia em repouso e backup E2E | o PRD cita AES-256 e nuvem; o MVP segue SharedPreferences local |
| ~~FUT-57~~ | ~~Migrar wrappers glass para `liquid_glass_renderer`~~ | ✅ Feito e substituído em 2026-11-11 pelo vidro do sistema (`cupertino_native_better`) |
| ~~FUT-58~~ | ~~Migrar para `CupertinoApp`~~ | ✅ Feito — iOS: `CupertinoApp` + Material engine; Android voltou a `MaterialApp` + M3 (P03) |

### 13.6 Primeiro passo & bem-estar

| ID | Ideia | Notas |
|----|-------|-------|
| FUT-60 | Biblioteca de protocolos (body double, body scan) | Respiração, 5-4-3-2-1 e relaxamento muscular saíram em 2026-12-28 (U08) |
| FUT-61 | Áudio guiado curto (local) | |
| FUT-62 | Modo “body doubling” timer com check silencioso | |
| ~~FUT-63~~ | ~~Integração Focus modes iOS~~ | ✅ Feito em 2026-12-11 pelo Filtro de Foco do Foco Sono (S11). Outros Focos seguem sem integração |

### 13.7 Prótese Executiva, Calendário & Vida Real TDAH

| ID | Ideia | Notas |
|----|-------|-------|
| FUT-72 | Gestor completo de gastos impulsivos | Registro, edição e tela por mês já existem (EXP01, EXP06). Aqui ficam cooldown de 48h, aviso depois do cooldown e contador de dinheiro salvo |
| FUT-76 | Seletor de Perfis de Tom de Voz Humanizado | Sem fase nesta rodada. Despojado, casual, não-formal, formal, feminino, meninas, meninos |

### 13.8 Caixa livre (rascunhos)

_Use esta lista em brainstorms. Não priorizar aqui._

- [ ] …
- [ ] …
- [ ] …

---

## 14. Critérios de aceite e qualidade

### Aceite por feature (checklist genérico)

1. Funciona offline (exceto dados Health).
2. Strings em `app_pt.arb` + doloc rodado se novas chaves.
3. Light + dark sem overflow / contraste ilegível.
4. Empty / loading / error states cobertos.
5. Não bloqueia UX se Health negar permissão.
6. Sem emojis decorativos novos (preferir `AppIcons`); exceção legado efficacy ⚡ — migrar quando possível.

### Definition of Done (release)

- [ ] `flutter analyze` limpo
- [ ] Testes críticos passando
- [ ] Privacy copy alinhada ao que o app realmente lê/escreve
- [ ] README + este DD atualizados se mudou escopo

### Métricas de produto (sugeridas — ainda não instrumentadas)

| Métrica | Meta inicial |
|---------|--------------|
| Check-ins / semana | ≥ 5 |
| Tempo médio de check-in | < 12 s |
| Sessões de Primeiro passo que completam os 60 s | > 65% |
| Retenção no dia 30 | > 45% |
| Export usado antes de consulta | ≥ 1× / 2 semanas |
| Crash-free sessions | ≥ 99% |

---

## 15. Glossário

IDs de feature (`H03`, `M04`), epics (`H3`, `B7`), prioridades (`P0`) e siglas técnicas (HRV, SoM, i18n…) estão detalhados em [§6 — Como ler os IDs e as siglas](#como-ler-os-ids-e-as-siglas).

| Termo | Significado |
|-------|-------------|
| Check-in | Registro rápido de humor/foco/energia |
| Primeiro passo | Assistente para quando a pessoa não consegue começar ou perdeu o foco (Unstuck; antes Des-Trava) |
| Acalmar agora | Exercícios curtos de respiração, sentidos e músculos para ansiedade ou estímulo demais |
| Janela de eficácia | Período estimado pós-dose (pico → crash) |
| Insight | Comparação entre dias com e sem um fator, com uma ação (tela Seus padrões) |
| Mirror | Escrita de dados locais no Apple Health |
| State of Mind (SoM) | Modelo emocional estilo Apple Health |
| Foco do dia | Nome de UI da tarefa principal do dia (fixada no checklist da aba Dia); grava o título em `mainFocusAnchor`. Escrito sempre com F maiúsculo para não confundir com o foco do Check-in |
| Âncora | Sinônimo técnico de Foco do dia (campo `mainFocusAnchor`, ícone `AppIcons.anchor`, chaves arb `*Anchor*`). Não aparece como nome na UI. Não confundir com a âncora do HealthKit (`HKAnchoredObjectQuery`) |
| Check-in | Formulário único de humor/foco/energia (`CheckInForm`), na gaveta aberta pela linha de humor do Dia |
| Registro do dia | `RoutineSnapshot` sem SoM nem nota que guarda água e Foco do dia entre os cards (§7) |
| Hub clínico | Tela de export para terapeuta |
| Raio-X do dia | Timeline / anatomia do dia no calendário e no hub |
| Soft Liquid Glass | Linguagem visual anterior (histórico Stitch) |
| Apple Liquid Glass | Identidade visual **iOS**: vidro do sistema via `cupertino_native_better` no iOS 26+, chrome opaco abaixo disso, tokens Lumen |
| Material 3 | Identidade visual **Android** (`MaterialApp` + componentes M3 + tokens Lumen) |

---

## 16. Como atualizar este DD

1. **Nova feature shipped** → marque ✅ na §6 e `[x]` na §11; se era FUT-*, remova do §13.
2. **Mudança de escopo** → atualize §1 e §12; bump versão do doc no topo.
3. **Nova ideia** → só §13 (caixa livre ou tabela); não misture com “atual”. Dúvida de método vai para [Pesquisar mais](#pesquisar-mais), não para a fase.
4. **Task em andamento** → pode linkar issue/PR ao lado do ID (`C5`).
5. Mantenha este arquivo como **fonte de verdade de produto e de implementação**; o [PRD](PRD.md) guarda o recorte do protótipo. Se os dois divergirem na stack ou no que já existe no código, vale este DD.

---

## Apêndice A — Mapa rápido tela → arquivo

| Tela / sheet | Path |
|--------------|------|
| Início (painel de leitura) | `lib/features/home/presentation/home_ficha_screen.dart` |
| Check-in | `lib/features/routine_mood/presentation/check_in_sheet.dart` (`check_in_form.dart`) |
| Fechamento e pauta | `lib/features/routine_mood/presentation/routine_notes_sheet.dart` |
| Dia / Rotina | `lib/features/routine_mood/presentation/daily_routine_screen.dart` |
| Meus dias | `lib/features/calendar/presentation/routine_calendar_screen.dart` |
| Medicações | `lib/features/medications/presentation/medications_screen.dart` |
| Primeiro passo | `lib/features/unstuck_assistant/presentation/unstuck_sheet.dart` (`unstuck_steps_sheet.dart` em Ajustes) |
| Seus padrões | `lib/features/sleep_analytics/presentation/patterns_screen.dart` |
| Pasta clínica | `lib/features/therapist_export/presentation/clinical_folder_screen.dart` |
| Meus profissionais | `lib/features/therapist_export/presentation/care_contacts_section.dart` |
| Contato profissional (sheet) | `lib/features/therapist_export/presentation/care_contact_editor_sheet.dart` |
| DayDigest | `lib/features/calendar/domain/day_digest.dart` |
| Central de Tarefas | `lib/features/tasks/presentation/tasks_hub_screen.dart` (`task_week_chart.dart`) |
| Modo "Uma coisa só" | `lib/features/tasks/presentation/task_focus_screen.dart` |
| Linha do dia | `lib/features/calendar/presentation/day_timeline_view.dart` |
| Checklist de saída | `lib/features/exit_checklist/presentation/exit_checklist_card.dart` |
| Gasto impulsivo | `lib/features/hyperfocus_expenses/presentation/expense_sheet.dart` (`expenses_screen.dart` é a tela do mês) |
| Acalmar agora | `lib/features/calm/presentation/calm_screen.dart` |
| Energia e foco | `lib/features/energy_curve/presentation/energy_focus_screen.dart` |
| Detalhe do card semanal | `lib/features/therapist_export/presentation/detail/clinical_detail_screen.dart` |
| Widget da tela de início | `ios/LumenWidgets/`, `android/app/src/main/kotlin/dev/prism/lumen/ExitWidget*.kt`, `lib/features/exit_checklist/presentation/exit_widget_sheet.dart` |
| Curva de energia e foco | `lib/features/energy_curve/presentation/energy_curve_card.dart` |
| Bateria mental | `lib/features/mental_battery/presentation/mental_battery_card.dart` |
| Ciclo (Perfil) | `lib/features/cycle/presentation/cycle_section.dart` |
| Dias fora da curva | `lib/features/therapist_export/presentation/atypical_days_section.dart` |
| Perfil | `lib/features/profile/presentation/profile_screen.dart` |
| Ajustes | `lib/features/settings/presentation/settings_screen.dart` (`SettingsScreen` + `SettingsSections`) |
| Sobre / Termos de uso | `lib/features/settings/presentation/about_screen.dart`, `terms_sheet.dart` |
| Onboarding 1ª abertura | `lib/features/onboarding/presentation/first_launch_onboarding.dart` |

## Apêndice A2 — Referência visual

| Tela | Protótipo |
|------|-----------|
| Início (ficha viva) | `Design/Stitch/new/in_cio_hub_pessoal_ficha_viva/` |
| Dia | `Design/Stitch/new/dia_execu_o_rotina/` |
| Remédios | `Design/Stitch/new/rem_dios_posologia_alarmes/` |
| Pasta clínica | `Design/Stitch/new/pasta_cl_nica_exporta_o_consulta/` |
| Des-Trava | `Design/Stitch/new/des_trava_resgate_anti_paralisia/` |
| Tokens Soft Liquid Glass | `Design/Stitch/new/lumen_soft_liquid_glass/DESIGN.md` |
| Legado (frames antigos) | `Design/Stitch/lumen_*` |
| Requisitos | `docs/PRD.md` |
| PDF | `lib/features/therapist_export/service/therapist_pdf_generator.dart` (+ `pdf_report_style`, `therapist_pdf_share`, fontes `assets/fonts/NotoSans-*.ttf`) |
| Consent Health | `lib/features/health_sync/presentation/health_sync_consent_sheet.dart` |
| Bridge iOS | `ios/Runner/HealthKitBridge.swift` |

## Apêndice B — Comandos úteis

```bash
flutter pub get
flutter run
flutter gen-l10n
export API_TOKEN=… && dart run tool/doloc.dart && flutter gen-l10n
flutter test
flutter analyze
```

---

*Fim do DD v1.29 — Lumen*
