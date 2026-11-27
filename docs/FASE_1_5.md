# Fase 1.5 — Prótese executiva

Documento à parte do [GDD.md](GDD.md). Detalha a **Fase 1.5** do roadmap §12, aberta em 2026-11-27, quando a pessoa deu a [Fase 1 Feedback](FASE_1_FEEDBACK.md) por realizada. Segue o formato do [FASE_1.md](FASE_1.md): princípio, decisões, etapas, status e changelog.

**Objetivo da fase:** o dia cabe numa linha só. A pessoa vê os compromissos do celular junto com doses, check-ins e Des-Trava, tem ferramentas de 1 toque para sair de casa e anotar gasto de impulso, e as tarefas podem ser fatiadas e feitas uma de cada vez.

**Critério de saída:** os 15 itens da tabela da Fase 1.5 no GDD entregues no código, `flutter analyze` sem issues e `flutter test` passando; depois, uma subfase Feedback no aparelho, com roteiro próprio, antes da Fase 2.

---

## Princípio da fase

Tudo novo é local e opt-in onde toca dado sensível. Nenhuma dependência nova (`fl_chart` já estava no `pubspec.yaml`), nenhuma chave nova no `Info.plist` ou no `AndroidManifest.xml`, nenhum `MethodChannel` de saúde novo. O que vem do app de saúde usa tipos já pedidos: FC (já na leitura de sono), passos, REM e HRV.

---

## Decisões (2026-11-27)

| ID | Pergunta | Decisão |
|----|----------|---------|
| D1 | Os arquivos Kotlin do Android estavam apagados no working tree, sem commit | Restaurados do `HEAD` a pedido da pessoa |
| D2 | Ciclo menstrual (J1) lê o fluxo do app de saúde? | Não nesta fase: registro local opt-in. Ler `MenstruationFlowRecord` / `menstrualFlow` muda o pedido de permissão e fica para depois |
| D3 | Ler a agenda do aparelho pede permissão nova? | Não: o iPhone já pede acesso total e o Android já tem `READ_CALENDAR`. O texto do pedido no `Info.plist` foi ajustado para dizer que o app também lê os compromissos |
| D4 | Bateria mental com nota única? | Não. REM e HRV ficam lado a lado, cada um com o próprio limiar do §7; o cálculo combinado segue em Pesquisar mais |
| D5 | Onde cada bloco mora | Início olha (curva, bateria); Dia faz (checklist de saída, gasto, aviso de inércia); DayDigest guarda a linha do dia; Pasta clínica lista os dias fora da curva |
| D6 | Gasto, ciclo e dias fora da curva vão ao PDF ou ao WhatsApp? | Não nesta fase. Ficam no aparelho; entrar no export é decisão para depois do teste |

---

## Etapas e entrega (2026-11-27)

| Etapa | Itens | O que entrou | Arquivos principais |
|-------|-------|--------------|---------------------|
| 1.5.1 Agenda e linha do dia | H2, H3, CAL01–CAL03 | `listEvents` nas duas pontes de calendário, só leitura e só com acesso já dado; linha de 24 h no DayDigest (`buildDayTimeline`); Meus dias com Mês e Semana | `ios/Runner/CalendarBridge.swift`, `android/.../CalendarBridge.kt`, `device_calendar.dart`, `day_timeline.dart`, `day_timeline_view.dart`, `routine_calendar_screen.dart` |
| 1.5.2 Prótese do Dia | I2, I5, I6, F3 | Checklist de saída (VIS02); gasto de hiperfoco com gaveta e total do mês (EXP01); aberturas do Des-Trava gravadas, contagem da semana e aviso de inércia na mesma linha | `exit_checklist/`, `hyperfocus_expenses/`, `unstuck_assistant/` |
| 1.5.3 Leitura no Início | I1, J4 | Curva de energia e foco com faixas de remédio e sono (VIS01); bateria mental com REM e HRV (VIS03) | `energy_curve/`, `mental_battery/` |
| 1.5.4 Central de tarefas | I4 (TSK04–06) | Até 3 micro-passos no editor; modo "Uma coisa só" no navegador raiz; barras da semana a partir do histórico de conclusões | `task_item.dart`, `task_completion_log.dart`, `task_focus_screen.dart`, `task_week_chart.dart` |
| 1.5.5 Saúde no dia | J1, J2, J3 | Ciclo opt-in no Perfil com fase estimada e foco por fase; chips de cafeína e álcool no Check-in; FC máxima e média depois de cada dose no DayDigest (`HealthService.getHeartRateSamples`) | `cycle/`, `mood_entry.dart`, `check_in_form.dart`, `heart_rate_sample.dart`, `dose_heart_rate_provider.dart` |
| 1.5.6 Pasta clínica | H4, CAL04 | "Dias fora da curva" do período, com o motivo; o toque abre a linha do dia | `atypical_days.dart`, `atypical_days_section.dart` |

Campos novos em modelo já salvo são opcionais e sem migração: `TaskItem.microSteps` e `MoodEntry.intakeTags` ficam fora do JSON quando vazios e leem vazio no registro antigo. Chaves novas: `noa_hyperfocus_expenses_v1`, `noa_unstuck_sessions_v1`, `noa_exit_checklist_v1`, `noa_cycle_enabled_v1`, `noa_cycle_starts_v1`, `noa_task_completions_v1`. Todas passam pelo `LocalListStore` ou pelo lock `PersistenceLocks.dayTools`, e texto ilegível não é trocado por lista vazia.

### Testes

`test/phase15_domain_test.dart` cobre a linha do dia, o valor do gasto, o checklist, o ciclo, a curva, a bateria, a FC depois da dose, os dias fora da curva, o Des-Trava, a inércia, os micro-passos, o histórico de tarefas e a cafeína. `test/phase15_storage_test.dart` cobre os repositórios, inclusive o texto ilegível. `test/daily_routine_screen_test.dart` ganhou o checklist de saída e o gasto pela gaveta. Suíte em 2026-11-27: 436 testes passando, `flutter analyze` sem issues.

### Fora desta entrega

- Teste no aparelho (iPhone e Android): vira o roteiro da subfase Feedback da 1.5.
- `doloc`: as traduções en, es e ja das 106 chaves novas foram escritas à mão; rodar o `doloc` com `API_TOKEN` pode refinar.
- Badges de gasto e Des-Trava na grade do mês (CAL02 fala em badges): a semana mostra os compromissos, o mês continua com o ponto de registro.
- Ciclo lido do app de saúde (D2), gasto no export (D6), cooldown de 48 h e gráficos de gasto (FUT-72).

---

## Status da Fase 1.5

| Passo | Status | Atualizado |
|-------|--------|------------|
| Etapas 1.5.1 a 1.5.6 no código | feito | 2026-11-27 |
| Build `0.8.0` e envio ao TestFlight / Play interno | não iniciado | 2026-11-27 |
| Subfase Feedback no aparelho | não iniciado | 2026-11-27 |

---

## Changelog deste documento

| Data | Nota |
|------|------|
| 2026-11-27 | Criação: fase aberta, decisões D1 a D6, etapas 1.5.1 a 1.5.6 entregues no código |
