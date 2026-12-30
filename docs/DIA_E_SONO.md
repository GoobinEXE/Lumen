# Dia e sono

Documento à parte do [DD.md](DD.md), no formato do [FASE_1_5.md](FASE_1_5.md). Detalha o pedido de 2026-12-11: lembretes de check-in por modo, check-in que fecha o dia, fim do dia decidido pelo sono e preparo para dormir. Entra na Fase 2 (§12 do DD).

**Objetivo:** o Lumen sabe quando o dia da pessoa termina sem depender de um botão "fechei o dia" nem de um alarme que pode ser desligado. O dia termina quando ela dorme, à meia-noite ou às 3 da manhã, e tudo o que ela registra antes disso é daquele dia.

**Critério de saída:** as três etapas abaixo no código, `flutter analyze` sem issues, `flutter test` passando, DD e CHANGELOG atualizados; depois, teste no aparelho.

---

## Princípio

As etapas 2.4 a 2.6 não trazem dependência nem permissão nova: o sono vem da leitura que o app já faz (`SleepRecord`, iOS e Android) e os avisos usam o `PassiveReminderScheduler`. A etapa 2.7 traz o que a decisão D9 aprovou: a dependência `play-services-location` 21.4.0 (detecção de sono do Google), a permissão `ACCESS_NOTIFICATION_POLICY` no `AndroidManifest.xml` (modo Hora de dormir) e a "Atividade física" do Android 9 ou mais antigo (`com.google.android.gms.permission.ACTIVITY_RECOGNITION`); a do Android 10 em diante já estava no manifesto. No iPhone, nada muda no `Info.plist`: o "Na cama" usa a permissão de sono que já existe, e Filtro de Foco e atalhos são App Intents. Campo novo em modelo salvo é opcional: JSON antigo lê como antes e o histórico não muda de dia.

---

## Decisões (2026-12-11)

| ID | Pergunta | Decisão |
|----|----------|---------|
| D1 | Quando a pessoa dorme depois da meia-noite, o que conta no dia anterior? | O app todo vira no sono. Água, Foco, check-ins, cards, tarefas do dia, checklist de saída, Des-Trava, gastos e ciclo registrados antes de dormir são do dia anterior, a qualquer hora |
| D2 | Como o app sabe, na hora, de que dia é um registro? | Pelo dia do Lumen (`LumenDayClock`): se o app de saúde já tem o despertar desta madrugada, antes dele o registro é do dia anterior e depois é do novo dia. Sem essa leitura, vale um corte de relógio: 2 h antes da hora de acordar do Perfil, entre 04:00 e 07:00, ou 05:00 sem ritmo. Quem usa o app às 2 da manhã está acordado, então o registro é da noite anterior |
| D3 | O dia muda depois de salvo, quando o sono chega? | Não. Cada registro guarda o dia no momento em que é salvo. A leitura do sono na manhã seguinte corrige só a hora em que o dia terminou, que aparece no card de Sono |
| D4 | E os remédios, que têm agenda de relógio? | O dia de remédios vai de um corte ao outro: a dose das 00:30 é da noite do dia anterior e aparece junto com as doses dele em Remédios e no resumo do dia |
| D5 | Aviso depois da hora de dormir? | Nenhum. O último aviso é o do preparo e do fechamento, antes da hora de dormir. De manhã, o Dia oferece "Fechar ontem" |
| D6 | Remédio de dormir segue a hora de dormir? | Sim, por opção no editor do remédio de dormir. Campo novo e opcional no remédio (`bedtimeOffsetMinutes`). A tela mostra o intervalo da bula quando a fonte informa (Circadin, zolpidem); na melatonina comum a pessoa escolhe |
| D7 | Uma hora de dormir ou uma por tipo de dia? | Uma só, a de Perfil › Seu ritmo, que já existe |
| D9 | Usar as ferramentas de sono do sistema? | Sim, todas as que têm API aberta: no iPhone, o registro "Na cama" do próprio iPhone (mesma permissão de sono), o Filtro de Foco que avisa quando o Foco Sono liga e desliga (FUT-63) e atalhos do Lumen no "Relaxar" da tela de bloqueio (FUT-04); no Android, a detecção de sono do Google Play Services (permissão "Atividade física" e dependência `play-services-location`) e, no Android 15 ou mais novo, um modo "Hora de dormir" do Lumen pela API de Modos (acesso "Não perturbe"). O horário de sono do app Saúde e o modo Hora de dormir do Bem-estar digital não têm leitura aberta para outros apps |
| D8 | Presets do modo "uma vez por dia" | Ao acordar (fecha o dia anterior), Depois do jantar, Antes de dormir (30 min antes da hora de dormir) e Outro horário. Almoço fica como horário fixo do modo "ao longo do dia": ao meio-dia metade do dia ainda não aconteceu |

---

## Etapas

| Etapa | O que entra | Arquivos principais |
|-------|-------------|---------------------|
| 2.4 Dia do Lumen | `LumenDayClock` com teste; último sono lido guardado no aparelho; dia gravado em `MoodEntry`, `RoutineSnapshot`, `TaskCompletion`, `UnstuckSession`, `HyperfocusExpense`; o Dia, o Início, Remédios, tarefas, checklist de saída, ciclo, curva de energia, Meus dias e resumo do dia passam a usar o dia do Lumen | `lib/core/time/lumen_day.dart`, repositórios de `routine_mood`, `tasks`, `medications`, `exit_checklist` |
| 2.5 Modos e fechamento | Modo "ao longo do dia" ou "uma vez por dia" nos lembretes de check-in; check-in de fechamento com o dia no topo; "Fechar ontem" no Dia de manhã quando a noite passou sem fechamento; fechamento no resumo do dia, em Meus dias e no export | `check_in_reminders/`, `check_in_form.dart`, `check_in_sheet.dart`, `daily_routine_screen.dart` |
| 2.6 Preparo para dormir | Aviso de início do preparo (30, 45, 60 ou 90 min antes, padrão 60); bloco "Preparar para dormir" no Dia à noite, com lista de um toque; remédio de dormir preso à hora de dormir; no card de Sono, hora planejada e hora real da última noite e a regularidade da semana | `bedtime/` (feature nova), `medication.dart`, `add_medication_sheet.dart`, `sleep_dashboard_card.dart` |
| 2.7 Sinais do sistema | "Na cama" do iPhone como sinal de sono sem relógio; Filtro de Foco do Foco Sono e atalhos no "Relaxar" (App Intents); detecção de sono do Google no Android; modo "Hora de dormir" do Lumen no Android 15+. Cada sinal entra no mesmo registro de sinais de sono, que o dia do Lumen lê | `ios/Runner/` (App Intents), `android/app/src/main/kotlin/` (Sleep API, Modos), `lib/integrations/sleep_signals/` |

---

## Status

| Etapa | Estado |
|-------|--------|
| 2.4 Dia do Lumen | feito no código em 2026-12-11, com teste (`lumen_day_test`, `lumen_day_records_test`) |
| 2.5 Modos e fechamento | feito no código em 2026-12-11, com teste (`day_closing_test`) |
| 2.6 Preparo para dormir | feito no código em 2026-12-11, com teste (`bedtime_test`) |
| 2.7 Sinais do sistema | feito no código em 2026-12-11, com teste (`sleep_signals_test`); build de iOS e de Android passando. Falta o teste no aparelho: Filtro de Foco, atalhos no Relaxar, detecção de sono e modo Hora de dormir só respondem num celular de verdade |
