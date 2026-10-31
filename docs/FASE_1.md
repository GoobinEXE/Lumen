# Fase 1 — plano de implementação

Documento à parte do [GDD.md](GDD.md). Detalha a **Fase 1 (Polish clínico & meds)** do roadmap §12 e os itens do **Primeiro teste — TestFlight** que ainda estavam abertos quando a Fase 0 fechou (2026-10-31). Segue o formato do [FASE_0_FEEDBACK.md](FASE_0_FEEDBACK.md): status por fase, etapas, critério de pronto e changelog.

**Objetivo da fase:** a pessoa chega na consulta com um PDF ou uma mensagem de WhatsApp que mostra a adesão real às doses e o sono do período escolhido, e o build de teste roda no TestFlight.

**Critério de saída:** build no TestFlight instalado no iPhone do usuário-alvo e usado por uma semana; Pasta clínica com adesão por remédio e sono do período inteiro; itens B5, E9 e C11 entregues; C10 entregue ou devolvido a [Pesquisar mais](GDD.md#pesquisar-mais) por decisão registrada.

---

## Princípio da fase

A Fase 0 provou o uso diário. A Fase 1 fecha o que a sessão clínica precisa e o que o primeiro teste externo expõe. Vale o mesmo recorte da Feedback: ferramentas locais primeiro, espelho de saúde só onde o SDK já tem o tipo, sem `FUT-*`, sem `go_router` e sem dependência nova.

Cada etapa fecha com `flutter analyze` sem issues, `flutter test` passando e o GDD atualizado no mesmo commit (AGENTS.md, GDD §16).

---

## Auditoria de partida (2026-10-31)

A tabela da Fase 1 no GDD listava seis itens. A leitura do código mostrou que três já estavam entregues e que o C7 depende de uma API que a Apple não abre para escrita.

| Item | Epic | GDD antes | Código em 2026-10-31 | Destino |
|------|------|-----------|----------------------|---------|
| Nome dinâmico do paciente | B6, E4 | B6 aberto | `UserProfile.name` via `profileDisplayName`; nenhum nome fixo em `lib/` | marcar feito |
| Período 7/14/30 no export | E5 | aberto | chips `GlassChip` na `ClinicalFolderScreen` (`_periodDays`), T08 ✅ | marcar feito |
| Onboarding Health + permissões | D8 | feito | `FirstLaunchOnboarding` com consent e acessos | sem ação |
| Adesão real de dose no export | E6 | aberto | WhatsApp e PDF contam só o toggle do check-in (`medCount`) | etapa **1.1** |
| Sono do período inteiro | E6 | aberto | `sleepHistoryProvider` lê 14 dias e o PDF corta a tabela em 7 linhas | etapa **1.1** |
| Vincular remédio ao conceito Apple | C8 | aberto | campos `appleConceptId` / `rxNormCode` existem; não há tela para vincular | etapa **1.2** |
| Evento de dose no Saúde | C7 | aberto | `HealthKitBridge.writeDoseEvent` devolve `false`; leitura e merge existem | etapa **1.3** (escopo novo) |
| Privacidade alinhada | G4 | aberto | `docs/PRIVACY.md` de 2026-10-08, sem o alarme do iPhone (AlarmKit) e com "âncora" | etapa **1.4** |
| Upload do TestFlight | G6 | aberto | build não enviado | etapa **1.4** |
| Unificar "tomei medicação" | B5 | aberto | `MoodEntry.tookMedication` solto de `MedicationLog` | etapa **1.5** |
| Próxima consulta | E9 | aberto | `CareContact` sem data | etapa **1.6** |
| Mensagem de renovação de receita | C11 | aberto | aviso de estoque baixo sem ação | etapa **1.7** |
| Aviso de fim da janela | C10 | aberto | barra de eficácia sem aviso; FUT-21 está em Pesquisar mais | etapa **1.8** |

**C7 muda de escopo.** A API de Medicamentos do HealthKit (iOS 26) permite ler remédios e eventos de dose, mas não gravar. A Apple confirmou isso nos fóruns de desenvolvedor ([thread 789821](https://developer.apple.com/forums/thread/789821), [thread 803954](https://developer.apple.com/forums/thread/803954)), e a ponte do Lumen já marca `writeDoseEvent` como `@Deprecated`. O item passa a ser leitura e merge consistentes das doses registradas no app Saúde, com a dose do Lumen guardada só no aparelho.

---

## Mapa das etapas

```mermaid
flowchart TD
  subgraph A[Bloco A: fecha o TestFlight]
    p11[1.1 Export com adesão e sono do período]
    p12[1.2 Vincular remédio ao Saúde]
    p13[1.3 Doses do Saúde sem duplicar]
    p14[1.4 Privacidade e build TestFlight]
  end
  subgraph B[Bloco B: Fase 1 do roadmap]
    p15[1.5 Tomei medicação unificado]
    p16[1.6 Próxima consulta]
    p17[1.7 Pedido de receita]
    p18[1.8 Aviso de fim da janela]
  end
  p11 --> p12 --> p13 --> p14
  p14 --> p15 --> p16 --> p17 --> p18
```

| Etapa | Por que nesta ordem |
|-------|---------------------|
| **1.1** Export com adesão e sono | Objetivo direto da fase e P0 do TestFlight; mexe só em export e leitura |
| **1.2** Vincular remédio | Pré-requisito para a 1.3 casar dose do Saúde com o remédio certo |
| **1.3** Doses do Saúde | Depende do vínculo da 1.2; fecha o C7 com o escopo que a API permite |
| **1.4** Privacidade e TestFlight | Texto final só depois de saber o que o build lê e grava |
| **1.5** Tomei medicação | Usa a adesão da 1.1 como fonte única; precisa da decisão D1 |
| **1.6** Próxima consulta | Campo novo opcional em `CareContact`; independente das outras |
| **1.7** Pedido de receita | Reusa o envio de WhatsApp e o contato com papel de psiquiatra |
| **1.8** Fim da janela | Por último porque depende da decisão D2 e do estudo do FUT-21 |

As etapas 1.6 e 1.7 não dependem uma da outra e podem rodar em paralelo, cada uma no seu arquivo.

---

## Status da Fase 1

Estados da etapa: `não iniciada` → `em planejamento` → `em implementação` → `em revisão` → `feita` (ou `bloqueada`).

| Etapa | Status | Bloco | Atualizado |
|-------|--------|-------|------------|
| 1.1 | feita | A | 2026-10-31 |
| 1.2 | em planejamento | A | 2026-10-31 |
| 1.3 | não iniciada | A | 2026-10-31 |
| 1.4 | não iniciada | A | 2026-10-31 |
| 1.5 | bloqueada (decisão D1) | B | 2026-10-31 |
| 1.6 | não iniciada | B | 2026-10-31 |
| 1.7 | não iniciada | B | 2026-10-31 |
| 1.8 | bloqueada (decisão D2) | B | 2026-10-31 |

---

## Decisões pendentes

| ID | Pergunta | Recomendação | Por quê |
|----|----------|--------------|---------|
| **D1** | Como o toggle "Tomei medicação" do Check-in conversa com a dose real (B5)? | O toggle passa a refletir as doses de hoje: vem marcado quando alguma dose do dia já foi tomada, e ligá-lo com uma dose vencida pendente marca essa dose como tomada no `MedicationLog`. Sem remédio cadastrado, continua como hoje | Uma fonte só para a adesão; `MoodEntry.tookMedication` fica como cópia do valor no momento do Check-in, sem migrar campo salvo |
| **D2** | O aviso de fim da janela (C10) vira notificação ou fica dentro do app? | Só dentro do app: uma linha na barra de eficácia na última hora da duração cadastrada, com lanche leve e água. Notificação espera o estudo do FUT-21 | A duração é a que a pessoa cadastrou; notificar a partir dela soa como previsão farmacológica, que o GDD manda não inventar |
| **D3** | A próxima consulta (E9) gera lembrete? | Não nesta fase. A data aparece na Pasta clínica e no contato | Lembrete de consulta é calendário do aparelho (Fase 1.5, H2) |

---

## Etapa 1.1 — Export com adesão real e sono do período

### Objetivo

O PDF e o WhatsApp mostram, por remédio, quantas doses do período foram tomadas, puladas ou ficaram sem marcação. O sono e a recuperação cobrem o período inteiro escolhido (7, 14 ou 30 dias), e a tabela de sono do PDF deixa de parar na sétima noite.

### Problema observado

`PeriodExportStats.medCount` conta check-ins com o toggle ligado. Quem toma o remédio e não faz Check-in aparece como "0 de 0". O `sleepHistoryProvider` lê 14 dias, então o período de 30 dias exporta só metade das noites, e `TherapistPdfGenerator` faz `sleepRecords.take(7)` na tabela.

### Critério de pronto

1. Novo domínio puro calcula a adesão do período a partir de `MedicationLog`, sem Flutter e sem l10n.
2. Dose com horário no futuro não conta. Dose passada sem status conta como "sem marcação", nunca como "pulada".
3. Dia em que o app não gerou log não vira dose perdida: o export descreve só o que foi registrado.
4. WhatsApp e PDF ganham a seção de doses quando há log no período; sem log, a seção some (sem "0 de 0").
5. Sono e recuperação do export leem o número de dias do período, e a tabela do PDF lista todas as noites.
6. O card visual continua sem notas íntimas e ganha no máximo uma linha de doses.

### Arquivos

| Arquivo | Mudança |
|---------|---------|
| `lib/features/therapist_export/domain/export_adherence.dart` | novo: `DoseAdherence` e `doseAdherenceForPeriod` |
| `lib/features/medications/presentation/providers/medication_providers.dart` | `medicationLogsHistoryProvider` lendo `getAllLogs()` |
| `lib/core/providers.dart` | `exportSleepHistoryProvider` e `exportRecoveryHistoryProvider` com o período como parâmetro |
| `lib/features/therapist_export/service/whatsapp_text_formatter.dart` | seção de doses |
| `lib/features/therapist_export/service/therapist_pdf_generator.dart` | seção de doses e tabela de sono sem corte |
| `lib/features/therapist_export/presentation/clinical_folder_screen.dart` | passa adesão e lê os providers do período |
| `lib/features/therapist_export/presentation/therapist_report_screen.dart` | idem para a pré-visualização do PDF |
| `lib/l10n/app_pt.arb` (+ en/es/ja) | título da seção e linha por remédio |

### Testes

`test/export_adherence_test.dart` cobre dose futura fora da conta, dose passada pendente como sem marcação, adiada que venceu como sem marcação, período de 7 dias excluindo log antigo, dois remédios agrupados separados e lista vazia. Os testes de WhatsApp verificam que a seção aparece com log e some sem log.

### Entrega (2026-10-31)

| Ponto | Onde |
|-------|------|
| Cálculo da adesão por remédio | `export_adherence.dart` (`DoseAdherence`, `doseAdherenceForPeriod`, totais) |
| Logs para o export | `medicationLogsHistoryProvider`, recarrega com as doses de hoje |
| Sono e recuperação do período | `exportSleepHistoryProvider` / `exportRecoveryHistoryProvider`; até 14 dias reaproveitam o histórico da Início, 30 dias pedem de novo ao app de saúde e os botões de envio esperam a leitura |
| WhatsApp | seção `*Doses*` com uma linha por remédio (`describeDoseAdherence`); a linha "Remédio tomado" do Check-in sai quando há dose registrada |
| PDF | KPI "Medicação no período" com a adesão real, tabela Doses depois de Recuperação, tabela de sono sem `take(7)` |
| Card | bloco "Doses tomadas" no lugar de "Remédio no check-in" quando há dose registrada |
| Pré-visualização do PDF | `TherapistReportScreen` usava o histórico inteiro e mantinha a nota livre do Check-in. Agora usa `datedInPeriod` e `moodEntryForExport` (`export_period.dart`), o mesmo recorte do envio da Pasta clínica |
| i18n | 13 chaves novas em PT, EN, ES e JA (`exportDose*`, `waSectionDoses`, `waDoseLine`, `pdfCol*`, `pdfDosesTakenSubtitle`, `weeklyCardDoses*`); EN/ES/JA à mão, sem `API_TOKEN` |
| Testes | `export_adherence_test.dart` (12 casos) e PDF com 30 noites e tabela de doses em `pdf_report_style_test.dart`; suíte 246/246 |

Falta conferir no iPhone com dados reais: o PDF de 30 dias com a tabela de sono em mais de uma página e a seção Doses com remédio de duas doses por dia.

### Fora de escopo

Gráfico de adesão em vários dias (C9) e CSV (E7).

### Risco

Leitura de 30 dias no HealthKit custa mais que 14. O provider do período só roda com a Pasta clínica aberta e reaproveita a invalidação do pull-to-refresh da Início.

---

## Etapa 1.2 — Vincular remédio local ao Saúde (C8)

### Objetivo

No iPhone, o editor de remédio mostra "Vincular ao app Saúde" quando a API de Medicamentos está disponível. A pessoa escolhe um item da lista que `readMedications` devolve, e o Lumen grava `appleConceptId` e `rxNormCode` no remédio. Desvincular limpa os dois campos.

### Critério de pronto

1. A opção aparece só com `appleHealthMedsAvailableProvider` verdadeiro; no Android e no iOS sem a API, a seção não aparece.
2. Um conceito Apple vincula a no máximo um remédio local; o seletor marca o que já está em uso.
3. Remédio importado do Saúde (`source: appleHealth`) mostra o vínculo como feito.
4. A tela segue `showLumenSheet` + `GlassSheet` com `useRootNavigator: true`.

### Arquivos

`add_medication_sheet.dart`, `medication_providers.dart` (lista de conceitos disponíveis) e chaves novas no `app_pt.arb`. O `Medication` não muda: os campos já existem.

### Testes

Unit do vínculo (vincular, trocar, desvincular, conceito já usado por outro remédio) e smoke do editor com a seção escondida quando a API falta.

### Risco

A API só existe no iOS 26+. Sem permissão de leitura de remédios, a lista vem vazia e a tela mostra o motivo com atalho para Ajustes.

---

## Etapa 1.3 — Doses do Saúde sem duplicar (C7, escopo novo)

### Objetivo

Dose registrada no app Saúde entra no Lumen uma vez, no slot certo do remédio vinculado, e não sobrescreve a dose que a pessoa marcou no Lumen. Escrita no Saúde fica fora porque a API não permite.

### Critério de pronto

1. `mergeDoseEventsIntoLogs` casa o evento pelo `appleConceptId` do remédio vinculado na 1.2.
2. Evento no mesmo minuto de uma dose já marcada no Lumen não cria segundo log.
3. Log vindo do Saúde mostra a origem no card da dose e no DayDigest.
4. `HealthKitBridge.writeDoseEvent` sai do código, junto com o caminho do Swift que não faz nada.
5. GDD §6.4 (M07), §9.1 e a matriz §9.2 dizem "leitura" para dose no iOS.

### Testes

`test/medication_dose_merge_test.dart`: evento novo cria log `appleHealth`; evento repetido não duplica; evento de remédio sem vínculo é ignorado; dose local tomada não muda quando chega evento do Saúde para o mesmo slot.

---

## Etapa 1.4 — Privacidade revisada e build do TestFlight (G4, G6)

### Objetivo

O texto de privacidade descreve o que o build do TestFlight lê e grava, e o build sobe.

### Passos

1. `docs/PRIVACY.md` e `site/index.html` ganham o alarme do iPhone (AlarmKit), a leitura de doses do Saúde e a troca de "âncora" por "Foco do dia".
2. As strings de uso do `Info.plist` (`NSHealthShareUsageDescription`, `NSAlarmKitUsageDescription`, calendário) batem com o texto.
3. Nutrition Label do App Store Connect preenchida a partir do mesmo texto (passo da pessoa, no navegador).
4. Versão em `pubspec.yaml` vai para `0.5.0` com `+BUILD` novo.
5. `flutter build ipa` gera o arquivo; o envio pelo Transporter ou pelo Xcode é passo da pessoa.

### Critério de pronto

Política publicada com data nova, build processado no App Store Connect e instalado pelo TestFlight.

---

## Etapa 1.5 — "Tomei medicação" com fonte única (B5)

Bloqueada até a decisão **D1**. Com a recomendação aceita, o `CheckInForm` lê as doses de hoje em `todayMedicationLogsProvider`. O valor inicial do toggle é "alguma dose de hoje tomada". Ligar o toggle com dose vencida pendente chama `markAsTaken` nessa dose. Desligar não desfaz dose marcada na aba Remédios. `MoodEntry.tookMedication` continua no JSON com o valor do momento. A linha do Check-in no export já sai quando há dose registrada no período (entregue na 1.1).

**Testes:** Check-in com dose tomada vem marcado; ligar o toggle marca a dose vencida; sem remédio cadastrado o toggle funciona como antes; desligar não apaga dose.

---

## Etapa 1.6 — Próxima consulta no contato (E9)

### Objetivo

Cada `CareContact` aceita uma data e hora opcional da próxima consulta, escolhida com `showDatePicker` e `showTimePicker`. A Pasta clínica mostra a consulta mais próxima ("Consulta com Dra. X na quinta, 14:00") e sugere o período do export a partir da data da consulta anterior, quando houver.

### Critério de pronto

1. Campo novo `nextAppointment` (`DateTime?`) em `CareContact`; JSON antigo lê `null`. Nenhum campo salvo muda de formato.
2. Consulta no passado some da Pasta clínica e fica no contato até a pessoa trocar.
3. Sem data, nada aparece.

### Testes

`toMap`/`fromMap` com e sem data, leitura de JSON antigo, seleção da consulta futura mais próxima entre vários contatos.

---

## Etapa 1.7 — Pedido de receita com estoque baixo (C11)

### Objetivo

Quando `Medication.needsRefillWarning` é verdadeiro, o card do remédio mostra "Pedir receita". O toque abre o WhatsApp do contato com papel de psiquiatra (ou o seletor de contatos, se houver mais de um) com o texto pronto: nome, dosagem e doses restantes. Sem contato com telefone, o texto vai para o compartilhar do sistema.

### Critério de pronto

1. Reusa `WhatsappTextFormatter.sendToWhatsApp` e o fallback de clipboard já usados na Pasta clínica.
2. A copy da mensagem é direta e sem pedido de desculpa, conforme o perfil de voz padrão.
3. `Semantics` no botão com o nome do remédio.

### Testes

Montagem da mensagem (domínio puro), escolha do contato por papel e fallback sem contato.

---

## Etapa 1.8 — Aviso de fim da janela (C10)

Bloqueada até a decisão **D2**. Com a recomendação aceita, `EfficacyWindowBar` mostra uma linha na última hora antes de `crashTime`: o horário de fim e a sugestão de lanche leve e água. O cálculo usa só `durationHours` cadastrado. Com reduzir movimento, a linha aparece sem animação. Notificação e qualquer previsão fora da duração cadastrada continuam em [Pesquisar mais](GDD.md#pesquisar-mais) (FUT-21).

**Testes:** linha aparece entre `crashTime - 1h` e `crashTime`; some fora dessa faixa; janela de 1 hora mostra a linha desde a tomada.

---

## Fora da Fase 1

A Fase 1.5 (calendário, timeline, tarefas, checklist de saída, ciclo, cafeína), a ponte mútua da Fase 2, os perfis de tom de voz (P08 / FUT-76), o gráfico de adesão (C9) e o crash predictor (FUT-21) ficam fora. Testes de CI (G3) entram quando o upload do TestFlight for repetível.

---

## Changelog deste documento

| Data | Nota |
|------|------|
| 2026-10-31 | Etapa 1.1 feita: adesão real por remédio no WhatsApp, PDF e card; sono e recuperação do período inteiro; tabela de sono sem corte; pré-visualização do PDF com o mesmo recorte do envio. `flutter analyze` sem issues, `flutter test -j 1` 246/246. Etapa 1.2 → `em planejamento` |
| 2026-10-31 | Criação depois do fechamento da Fase 0. Auditoria de partida marcou B6, E4, E5 e D8 como entregues, moveu C7 para leitura e merge (API de Medicamentos só leitura) e ordenou as etapas 1.1–1.8 em dois blocos. Etapa 1.1 → `em implementação` |
