# Fase 3 — Inteligência e personalização

Documento à parte do [DD.md](DD.md). Detalha a **Fase 3** do roadmap §12, aberta em 2026-12-28 a pedido da pessoa. Segue o formato do [FASE_1_5.md](FASE_1_5.md): auditoria, decisões, etapas, status e changelog.

**Objetivo da fase:** os padrões que o Lumen mostra passam a vir de uma comparação entre dias com e sem um fator, com o número de dias na tela, e o Des-Trava responde à situação da pessoa naquele momento.

**Critério de saída:** as etapas 3.1 a 3.5 no código, `flutter analyze` sem issues, `flutter test` passando, DD e CHANGELOG atualizados; depois, teste no aparelho.

---

## Auditoria de partida (2026-12-28)

A leitura do `CorrelationEngine` encontrou cinco defeitos que um insight de app de saúde não pode ter. A etapa 3.1 substitui o motor por isso.

| Defeito | Efeito para a pessoa |
|---------|----------------------|
| "Dias de bom foco" afirmava que eles vieram depois de noites de mais de 7 horas sem ler o sono | Uma frase falsa aparecia para quem tinha dormido 4 horas |
| A porcentagem olhava só os dias difíceis ("em 60% dos dias difíceis você andou pouco") | Quem anda pouco todo dia via um padrão que não existe |
| Cada check-in contava como um dia | Três check-ins numa tarde ruim valiam três dias |
| Os passos de hoje entravam antes de o dia terminar | De manhã, todo dia era "de poucos passos" |
| Noite sem estágios (só "dormindo") valia como REM zero | Relógio que não mede REM gerava déficit de REM |

---

## Decisões (2026-12-28)

| ID | Pergunta | Decisão |
|----|----------|---------|
| D1 | O que é um padrão? | Uma diferença entre os dias com o fator e os outros, na direção esperada. Precisa de 10 dias comparados, 3 ou mais de cada lado, e 20 pontos percentuais de diferença |
| D2 | Como medir a confiança? | Teste exato de Fisher unilateral, que funciona com poucos dias, corrigido por Benjamini-Hochberg porque são até 12 comparações de uma vez. Taxa de achado falso até 20% vira "Sinal inicial"; até 5%, "Padrão consistente". Acima disso, a tela diz "Sem diferença clara" |
| D3 | Qual período? | 14, 30 ou 90 dias, com 30 de padrão (`noa_patterns_period_v1`). O card do Início usa o mesmo período da tela |
| D4 | E o export de 7 dias? | Sete dias não atingem o mínimo de D1. A seção de padrões do PDF, do WhatsApp e do card usa 30 dias quando o período escolhido é menor, e diz isso no título |
| D5 | Álcool e cafeína vão ao terapeuta? | Não. As marcações do check-in já ficavam só no aparelho; as duas regras que dependem delas aparecem no app e ficam fora do export |
| D6 | Regra de remédio × foco? | Não entra. O FUT-22 continua no backlog, e a comparação poderia ser lida como orientação para mudar a dose |
| D7 | De onde vem a situação do Des-Trava? | Do último check-in das últimas 4 horas; sem ele, "Não consigo começar". A pessoa troca com um toque |
| D8 | Onde a pessoa escreve os próprios passos? | Em Ajustes. No meio de uma trava, a gaveta só mostra os passos; editar é tarefa para outra hora |
| D9 | O passo repetido vira o quê? | Uma tarefa diária sem horário na Central de Tarefas, que já substituiu os micro-hábitos |
| D10 | Lembrete suave | Lembrete que chegaria até 1h30 depois de um check-in é pulado. O aviso de fechamento do dia continua |
| D11 | Conselho do padrão vai ao PDF? | Não. Os conselhos falam com a pessoa e citam telas do app. O PDF leva a frase, os dias, a confiança e a explicação dela |
| D12 | A hora da cafeína | O app sabe a hora do check-in, não a do café. O texto diz "marcada depois das 14h", e o fechamento do dia, que fala do dia inteiro, não entra |

O cálculo combinado da bateria mental e o aviso de crash continuam em [Pesquisar mais](DD.md#pesquisar-mais), como o DD já dizia. Nenhuma dependência, permissão ou `MethodChannel` entrou nesta fase.

---

## Regras de comparação

"Dia difícil" tem algum check-in travado ou esgotado. "Dia bom" tem foco ou humor 4–5 e nenhum check-in travado ou esgotado. Cada dia do Lumen (P14) conta uma vez.

| Regra | Fator | Resultado contado |
|-------|-------|-------------------|
| `remHardDay` | noite com menos de 75 min de REM, só com estágios lidos | dia difícil |
| `shortSleepHardDay` | noite com menos de 6 h | dia difícil |
| `lateBedtimeHardDay` | dormiu mais de 30 min depois da hora do Perfil | dia difícil |
| `hrvHardDay` | HRV abaixo de 40 ms | dia difícil |
| `movementHardDay` | menos de 4.000 passos, sem contar hoje | dia difícil |
| `daylightLowMood` | menos de 20 min de luz do dia, sem contar hoje | humor 1–2 em algum check-in |
| `noiseOverload` | ambiente a 70 dB ou fones a 80 dB | sobrecarga sensorial marcada |
| `workdayOverload` | dia de trabalho ou estudo do Perfil | sobrecarga sensorial marcada |
| `goodSleepGoodDay` | noite de 7 h ou mais | dia bom |
| `exerciseGoodDay` | 20 min ou mais de exercício, sem contar hoje | dia bom |
| `alcoholRem` | álcool marcado no check-in | noite seguinte com menos de 75 min de REM |
| `caffeineShortNight` | cafeína marcada depois das 14h | noite seguinte com menos de 6 h |

---

## Etapas

| Etapa | Itens do DD | O que entra | Arquivos principais |
|-------|-------------|-------------|---------------------|
| 3.1 Motor de padrões | D9, S07 | `PatternEngine` com as 12 regras, teste de Fisher e período; leitura de sono sem FC para 90 dias | `pattern_engine.dart`, `pattern_finding.dart`, `pattern_providers.dart` |
| 3.2 Seus padrões | S08, S12 | Tela na pilha do Início com período, barras com e sem o fator, dias comparados, confiança e a explicação do método; card do Início com o padrão mais forte | `patterns_screen.dart`, `home_ficha_screen.dart`, `lumen_shell.dart` |
| 3.3 Padrões no export | T06 | PDF, WhatsApp e card usam o relatório novo, com o número de dias e a confiança na frase | `therapist_export/` |
| 3.4 Des-Trava por situação | F2, F4, U05 | Quatro situações com passos próprios, sugestão pelo check-in, tarefa em foco no passo 2, passos escritos pela pessoa, passo que vira tarefa diária, situação na linha do dia | `unstuck_assistant/`, `task_focus_screen.dart`, `daily_routine_screen.dart` |
| 3.5 Lembretes | C11, G1, M08, M10 | Lembrete pulado depois de um check-in; testes dos serviços de lembrete de remédio e de tarefa, que faltavam na Fase 2, e a correção dos defeitos que eles provaram | `check_in_reminders/`, `medications/service/`, `tasks/service/`, `test/` |

---

## Execução com agentes

O contrato de tipos (`pattern_finding.dart`), os providers e todos os textos em `app_pt.arb` foram escritos antes, para as frentes rodarem ao mesmo tempo sem disputar arquivo. Cada agente tem uma lista fechada de arquivos e não usa git.

| Frente | Etapa | Dono dos arquivos |
|--------|-------|-------------------|
| A | 3.1 | `pattern_engine.dart`, `sleep_record.dart`, `test/pattern_engine_test.dart` |
| B | 3.2 | `patterns_screen.dart`, `home_ficha_screen.dart`, `lumen_shell.dart` |
| C | 3.3 | `lib/features/therapist_export/` e os testes de export |
| D | 3.4 | `lib/features/unstuck_assistant/`, chamadas no Dia, no modo foco e em Ajustes |
| E | 3.5 | `lib/features/check_in_reminders/`, `day_cards.dart`, testes dos serviços de lembrete |
| F | textos | `app_en.arb`, `app_es.arb`, `app_ja.arb` |

A integração removeu o `CorrelationEngine`. Depois dela, dois revisores com contexto novo leram o resultado: um procurou defeito de código e o outro conferiu tela, texto e acessibilidade.

---

## O que a revisão mudou

| Achado | Correção |
|--------|----------|
| Com p de cada comparação sozinha, 43% dos períodos de 30 dias com dados aleatórios mostravam algum padrão | Correção de Benjamini-Hochberg (D2). Numa simulação de 400 períodos sem relação nenhuma, 6% mostram algum padrão e 1% mostra um consistente; o teste fica na suíte |
| O card do Início dizia "sem diferença" sem ter comparado nada | Texto próprio para quem ainda não tem dias suficientes |
| REM zero de aparelho que não mede REM ainda virava alerta no card de Sono, na bateria mental, no PDF e no WhatsApp | `SleepRecord.hasRemReading`; sem leitura, o material diz "Sem leitura de REM" |
| O Des-Trava abria com pergunta, quatro opções, passo e timer ao mesmo tempo | Com a situação sugerida pelo check-in, abre com uma escolha só |

---

## Defeitos antigos corrigidos no caminho

Os testes dos serviços de lembrete e a revisão provaram defeitos que já estavam nas versões publicadas.

| Defeito | Efeito para a pessoa |
|---------|----------------------|
| "Tomei" e "Ainda não" da pergunta "Já tomou?" eram descartados com o app fechado | A dose confirmada no aviso seguia pendente |
| Tomar depois da meia-noite, no dia seguinte ou pelo alarme do iPhone marcava a dose de outro dia | Dose de hoje aparecia tomada sem ter sido |
| "Já tomou?" continuava depois de apagar o remédio, e Adiar avisava de novo uma dose já tomada | Aviso sem sentido |
| No iPhone com iOS 26, nível Alarme, adiar pelo aviso deixava a dose e a tarefa sem som | Aviso perdido |
| No Android, outro pedido de permissão aberto impedia o agendamento | Dose e tarefa sem aviso |
| Em português, contagem zero saía como 1 em mais de 20 textos | O resumo do terapeuta dizia "Travado: 1 registro" para quem não tinha nenhum |
| Fechar a gaveta durante o Salvar perdia o card do dia | Água, Foco e humor fora da linha do dia |

---

## Fora desta entrega

- **Tarefas:** tarefa diária com horário dentro do silêncio (22:30, no padrão) nunca avisa, porque o aviso empurrado para as 07:00 cai fora do dia dela. Tarefa recorrente só agenda a janela atual e não avisa no dia seguinte se o app não abrir. Uma tarefa pode ocupar 36 dos 64 avisos que o iPhone aceita. As três mudam a agenda de tarefas e pedem decisão própria.
- **Cache de saúde offline (D7 da Fase 2):** continua à espera de decisão, porque o plugin devolve lista vazia tanto no erro quanto na permissão retirada.
- **PDF em japonês:** a Noto Sans embutida não tem os caracteres. Já era assim.
- **Teste no aparelho:** alarme do iPhone, avisos com o app fechado, leitura de 90 dias e as telas novas com dados reais.

---

## Status

| Etapa | Estado |
|-------|--------|
| 3.1 Motor de padrões | feito no código em 2026-12-28, com teste (`pattern_engine_test`) |
| 3.2 Seus padrões | feito no código em 2026-12-28, com teste (`patterns_screen_test`, `lumen_shell_navigation_test`) |
| 3.3 Padrões no export | feito no código em 2026-12-28, com teste (`export_patterns_test`) |
| 3.4 Des-Trava por situação | feito no código em 2026-12-28, com teste (`unstuck_context_test`, `unstuck_sheet_test`) |
| 3.5 Lembretes | feito no código em 2026-12-28, com teste (`medication_reminder_service_test`, `task_reminder_service_test`, `passive_reminder_plans_test`) |
| Teste no aparelho | não iniciado |

---

## Changelog deste documento

| Data | Nota |
|------|------|
| 2026-12-28 | Criação: auditoria do motor antigo, decisões D1 a D10, regras e etapas |
| 2026-12-28 | Etapas 3.1 a 3.5 no código; D2 revista, D11 e D12 novas; resultado da revisão, defeitos antigos corrigidos e o que ficou fora |
