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

As etapas foram entregues em 2026-10-31. O teste no iPhone segue na subfase [Fase 1 Feedback](FASE_1_FEEDBACK.md), com o roteiro V01 a V35.

Estados da etapa: `não iniciada` → `em planejamento` → `em implementação` → `em revisão` → `feita` (ou `bloqueada`).

| Etapa | Status | Bloco | Atualizado |
|-------|--------|-------|------------|
| 1.1 | feita | A | 2026-10-31 |
| 1.2 | feita | A | 2026-10-31 |
| 1.3 | feita | A | 2026-10-31 |
| 1.4 | feita | A | 2026-10-31 |
| 1.5 | feita | B | 2026-10-31 |
| 1.6 | feita | B | 2026-10-31 |
| 1.7 | feita | B | 2026-10-31 |
| 1.8 | feita | B | 2026-10-31 |

---

## Decisões

Em 2026-10-31 a pessoa pediu as etapas 1.2 a 1.8 de uma vez. As três recomendações abaixo viraram decisão nessa data.

| ID | Pergunta | Decisão | Por quê |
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

No iPhone com iOS 26 ou mais novo, o editor do remédio mostra a seção "App Saúde". A pessoa escolhe o remédio correspondente na lista que ela liberou para o Lumen no app Saúde, e o vínculo grava `appleConceptId` e `rxNormCode`. Desvincular limpa os dois campos. O botão de importar da aba Remédios passa a funcionar com a mesma leitura.

### Diagnóstico (2026-10-31)

A ponte nativa tinha `readMedications`, `readDoseEvents` e `medicationsApiAvailable` como stub: devolviam lista vazia e `false`. O import da aba Remédios e o `refreshAppleHealthDoses` existiam em Dart, mas nunca receberam dado. O SDK do iOS 27.1 traz a API de Medicamentos (iOS 26+): `HKUserAnnotatedMedicationQueryDescriptor`, `HKMedicationConcept` (`identifier`, `displayText`, `generalForm`, `relatedCodings`) e `requestPerObjectReadAuthorization(for: .userAnnotatedMedicationType())`. O `HKHealthConceptIdentifier` não expõe texto público; ele implementa `NSSecureCoding`.

### Decisões

| Ponto | Decisão | Motivo |
|-------|---------|--------|
| Identificador salvo | `appleConceptId` guarda o `HKHealthConceptIdentifier` arquivado com `NSKeyedArchiver`, em base64 | É o caminho estável para levar o conceito ao Dart e devolvê-lo ao Swift na leitura de doses. O campo já é `String` e não muda de formato |
| Autorização | O pedido por objeto só roda quando a pessoa toca em "Liberar remédios" ou quando a lista vem vazia | O iOS mostra essa folha toda vez. Colada ao Conectar, ela repetiria o travamento corrigido no commit `609a151` |
| Onde aparece | Seção "App Saúde" no editor, só com a API disponível | Android e iOS anteriores ao 26 não têm o tipo; a seção some em vez de mostrar opção sem efeito |
| Conceito em uso | Item já ligado a outro remédio aparece desativado, com o nome desse remédio | Um conceito Apple casa com um remédio local; senão a mesma dose do Saúde entraria em dois cards |
| Gravação | O vínculo grava no Salvar do editor, com o resto do formulário | Fechar o editor sem salvar não deixa vínculo pela metade |
| Origem | Remédio local vinculado passa a `source: linked`; desvincular volta a `local` | O campo já existe e o import já usa esses valores |

### Copy

| Chave | Texto |
|-------|-------|
| `medHealthLinkTitle` | App Saúde |
| `medHealthLinkNone` | Sem vínculo. Dose marcada no app Saúde não entra aqui. |
| `medHealthLinkLinked(name)` | Ligado a {name} no app Saúde |
| `medHealthLinkChoose` | Escolher no app Saúde |
| `medHealthLinkChange` | Trocar |
| `medHealthLinkRemove` | Desvincular |
| `medHealthPickerTitle` | Remédios do app Saúde |
| `medHealthPickerEmpty` | Nenhum remédio liberado para o Lumen. Toque em Liberar remédios e escolha no app Saúde. |
| `medHealthPickerShare` | Liberar remédios |
| `medHealthPickerInUse(name)` | Já ligado a {name} |

### Arquivos

| Arquivo | Mudança |
|---------|---------|
| `ios/Runner/HealthKitBridge.swift` | `readMedications` real, `requestMedicationsAccess`, `medicationsApiAvailable` verdadeiro no iOS 26+ |
| `lib/integrations/healthkit_bridge/healthkit_bridge.dart` | `requestMedicationsAccess` |
| `health_service.dart`, `health_app_connector.dart`, conectores e `facade_health_service.dart` | método `requestMedicationsAccess` (no Android devolve `false`) |
| `lib/features/medications/domain/medication.dart` | `copyWith(clearAppleLink: true)` |
| `lib/features/medications/domain/medication_link.dart` | novo: quem já usa cada conceito |
| `lib/features/medications/presentation/widgets/health_medication_picker_sheet.dart` | novo: lista do app Saúde |
| `lib/features/medications/presentation/widgets/add_medication_sheet.dart` | seção App Saúde |
| `lib/features/medications/presentation/providers/medication_providers.dart` | import pede acesso quando a lista vem vazia |

### Testes

`test/medication_link_test.dart`: conceito livre, conceito usado por outro remédio, o próprio remédio não bloqueia o seu conceito, `clearAppleLink` limpa os dois campos e volta a origem para `local`.

### Verificação

Build do iOS compila com o SDK 27.1. A leitura real precisa de remédio cadastrado no app Saúde: conferência no iPhone 11 com a pessoa.

### Entrega (2026-10-31)

A ponte nativa lê os remédios com `HKUserAnnotatedMedicationQuery`, devolve o conceito arquivado em base64 no `id`, o RxNorm e a forma, e pede acesso por objeto em `requestMedicationsAccess`, só por toque. `medicationsApiAvailable` vale no iOS 26+. O editor do remédio ganhou a seção App Saúde (escolher, trocar, desvincular) e a gaveta `HealthMedicationPickerSheet` com estados de carregando, vazio com "Liberar remédios" e lista com o item já ligado a outro remédio desativado. O nome do remédio no Saúde é resolvido ao abrir o editor. O import da aba Remédios pede acesso quando a lista vem vazia, não troca o vínculo de remédio já ligado e cria o remédio novo com o ícone da forma (`shapeIconForHealthForm`) e a dose padrão, sem usar a forma como dosagem. Testes: `medication_link_test.dart` (7 casos).

Falta conferir no iPhone com remédio cadastrado no app Saúde: a folha de liberar remédios, a lista e o vínculo salvo.

---

## Etapa 1.3 — Doses do Saúde sem duplicar (C7, escopo novo)

### Objetivo

Dose marcada no app Saúde entra no Lumen uma vez, no horário certo do remédio vinculado, sem mexer na dose que a pessoa já marcou no Lumen. A escrita no Saúde sai do código, porque a API não permite.

### Diagnóstico (2026-10-31)

`mergeDoseEventsIntoLogs` casa evento e log pelo minuto do registro (`loggedAt`). Dose marcada às 08:05 para o horário das 08:00 vira um segundo log. A comparação usa só os logs de hoje, mas a leitura cobre de 2 a 7 dias, e `addExternalLog` não desconta estoque. O evento não traz `scheduledDate`. `writeDoseEvent` existe em Dart e em Swift sem efeito.

### Decisões

| Ponto | Decisão |
|-------|---------|
| Horário da dose | `scheduledDate` do evento quando existe; dose avulsa usa o horário do registro |
| Dose local já marcada | Tomada ou pulada no Lumen não muda |
| Dose local pendente ou adiada | Recebe o status do Saúde, a hora da tomada e `source: appleHealth` |
| Sem log local no horário | Log novo com id `apple_<horárioMs>_<medicationId>`, igual a cada leitura |
| Comparação | Contra todos os logs do remédio, não só os de hoje |
| Estoque | Dose tomada vinda do Saúde desconta 1, uma vez, como a tomada no Lumen |
| Status lidos | `taken` e `skipped`; adiada, não interagida e desfeita ficam de fora |

### Copy

| Chave | Texto |
|-------|-------|
| `takenInHealthAt(time)` | Tomada às {time} no app Saúde |
| `doseSkippedInHealth` | Pulada no app Saúde. |
| `doseFromHealthLabel` | Registrada no app Saúde |

### Arquivos

`HealthKitBridge.swift` (`readDoseEvents` real, sem `writeDoseEvent`), `healthkit_bridge.dart` (`scheduledAt`, sem `writeDoseEvent`), `lib/features/medications/domain/dose_event_merge.dart` (novo, puro), `medication_repository.dart` (`applyHealthDoses`), `medication_providers.dart`, `medication_card.dart`, `day_digest_sheet.dart`.

### Testes

`test/dose_event_merge_test.dart`: evento no horário de dose pendente marca a dose; dose local tomada não muda; evento sem log cria log `appleHealth`; segunda leitura do mesmo evento não duplica; evento adiado é ignorado; estoque desconta uma vez. Os testes de merge em `widget_test.dart` e `health_mirror_idempotency_test.dart` migram para o contrato novo.

### Entrega (2026-10-31)

`mergeHealthDoses` (domínio puro) substituiu `mergeDoseEventsIntoLogs` da camada de apresentação. A ponte devolve `scheduledMs` e só os status tomada, pulada e adiada; `writeDoseEvent` saiu do Dart e do Swift. `MedicationRepository.applyHealthDoses` grava atualizações e logs novos numa transação e acerta o estoque pela diferença de doses tomadas. A atualização da aba Remédios alinha os horários de hoje antes de ler o Saúde e compara contra todos os logs do remédio. O card mostra "Tomada às {hora} no app Saúde" e "Pulada no app Saúde."; o DayDigest mostra o ícone do Saúde com rótulo de leitor de tela. A ponte também passou a responder na thread principal em todas as leituras. Testes: `dose_event_merge_test.dart` (8 casos) e os dois testes antigos de merge migrados.

---

## Etapa 1.4 — Privacidade revisada e build do TestFlight (G4, G6)

### Diagnóstico (2026-10-31)

`docs/PRIVACY.md` e `site/index.html` são de 2026-10-08. Faltam o alarme do iPhone (AlarmKit), a leitura de remédios e doses do Saúde (real a partir da 1.2) e a data da próxima consulta (1.6), e o texto ainda fala em "âncora do dia". As strings do `Info.plist` já foram revisadas na 0.4.1.

### Passos

1. Atualizar `PRIVACY.md` e `site/index.html` com data nova e as três adições.
2. Conferir as strings de uso do `Info.plist` contra o texto.
3. Subir a versão para `0.5.0+11` em `pubspec.yaml` e no GDD §2.
4. Gerar o arquivo com `flutter build ipa`. Se a assinatura de distribuição faltar, registrar o erro e deixar o passo com a pessoa.
5. Deixar para a pessoa: Nutrition Label no App Store Connect, envio pelo Transporter ou pelo Xcode e informações de teste do TestFlight.

### Critério de pronto

Política com data nova e sem termo antigo, versão 0.5.0 e build gerado ou erro de assinatura registrado.

### Entrega (2026-10-31)

Política em `docs/PRIVACY.md` e `site/index.html` com data de 2026-10-31: "Foco do dia" no lugar de "âncora", leitura de remédios e doses do app Saúde com a escolha por objeto e a ausência de escrita, alarme do iPhone (AlarmKit), data da próxima consulta e o pedido de receita. As strings do `Info.plist` já batiam. Versão `0.5.0+11` no `pubspec.yaml` e no GDD §2. O `flutter build ipa` gerou `build/ios/ipa/Lumen.ipa` (28,6 MB). O envio pela linha de comando (`xcodebuild -exportArchive` com destino upload) falhou duas vezes com `Actor/relationships/providerId` nulo, mesmo depois de a pessoa aceitar os termos e criar o app no App Store Connect. Pelo Organizer do Xcode o envio passou: "UPLOAD SUCCEEDED with no errors" e build em processamento. O Organizer avisou que o archive não traz dSYM do `objective_c.framework` (framework de native assets do Flutter); o aviso não bloqueia o envio, e falhas dentro desse framework ficam sem símbolo nos relatórios. Ficam com a pessoa a Nutrition Label, a resposta de criptografia (só a do sistema) e as informações de teste do TestFlight.

---

## Etapa 1.5 — "Tomei medicação" com fonte única (B5)

### Diagnóstico (2026-10-31)

`CheckInForm` guarda o chip em estado local (`_tookMedication`), e `_saveRoutine` grava esse valor em `MoodEntry.tookMedication` e no `tookPrescribedMedication` da rotina. Nada consulta `MedicationLog`.

### Decisões (D1)

| Ponto | Decisão |
|-------|---------|
| Valor inicial | Chip marcado quando alguma dose de hoje já foi tomada, até a pessoa tocar nele |
| Ligar o chip | Sem dose tomada e com dose devida (vencida, ou que vence na próxima hora), essa dose vira tomada ao salvar o Check-in, com desconto de estoque |
| Aviso antes de salvar | Linha abaixo dos chips diz qual dose será marcada |
| Desligar o chip | Não desfaz dose marcada em Remédios; vale só como resposta do Check-in |
| Sem remédio no dia | Chip funciona como antes |
| Campo salvo | `MoodEntry.tookMedication` continua no JSON, sem migração |

### Copy

| Chave | Texto |
|-------|-------|
| `checkInDoseWillMark(name, time)` | Ao salvar, a dose das {time} de {name} fica como tomada. |

### Arquivos

`lib/features/medications/domain/check_in_dose.dart` (novo, puro), `check_in_form.dart`, `daily_routine_screen.dart`, ARBs.

### Testes

`test/check_in_dose_test.dart`: dose tomada hoje marca o chip; dose vencida pendente é a escolhida; dose que vence em 40 minutos entra, em 2 horas não; dose pulada e adiada ativa ficam de fora; sem log, nada a marcar.

### Entrega (2026-10-31)

`checkInDoseStatus` (domínio puro) diz se alguma dose de hoje foi tomada e qual é a dose devida. O `CheckInForm` lê `todayMedicationLogsProvider`, mostra o chip ligado quando há dose tomada e, com o chip ligado sem dose tomada, exibe "Ao salvar, a dose das {hora} de {remédio} fica como tomada." com `Semantics(liveRegion)`. `CheckInDraft.markDoseLogId` leva a dose até `_saveRoutine`, que chama `markTaken` depois de gravar o snapshot. Testes: `check_in_dose_test.dart` (7 casos) e `check_in_dose_chip_test.dart` (2 casos de widget com notifier fixo).

---

## Etapa 1.6 — Próxima consulta no contato (E9)

### Diagnóstico (2026-10-31)

`CareContact` tem papel, nome e telefone. O editor é uma gaveta com três campos; a Início lista os contatos com nome, papel e telefone; a Pasta clínica só usa contatos no envio do WhatsApp.

### Decisões (D3)

| Ponto | Decisão |
|-------|---------|
| Campo | `nextAppointment` (`DateTime?`) em `CareContact`, ISO no JSON; contato antigo lê `null` |
| Escolha | `showDatePicker` (de hoje até dois anos) e depois `showTimePicker`; "Tirar data" limpa |
| Início | Linha "Consulta {data}" no contato, só com data futura |
| Pasta clínica | Linha com a consulta futura mais próxima entre todos os contatos, acima do período |
| Lembrete | Fora desta fase (D3) |
| Sugestão de período | Fora: precisa do histórico de consultas, que o modelo não guarda |

### Copy

| Chave | Texto |
|-------|-------|
| `careContactAppointmentLabel` | Próxima consulta |
| `careContactAppointmentPick` | Escolher data |
| `careContactAppointmentClear` | Tirar data |
| `careContactAppointmentShort(date)` | Consulta {date} |
| `clinicalFolderNextAppointment(date, name)` | Próxima consulta: {date}, com {name} |

### Testes

`toMap`/`fromMap` com e sem data, JSON antigo, consulta futura mais próxima entre vários contatos, consulta passada ignorada.

### Entrega (2026-10-31)

`CareContact.nextAppointment` grava em ISO só quando existe; JSON antigo lê `null`. O editor do contato ganhou o campo com `showDatePicker` e `showSystemTimePicker` e o botão de tirar a data. O contato no Início mostra "Consulta {data}" com ícone de calendário quando a data é futura, e a Pasta clínica mostra a consulta mais próxima acima do período (`nearestUpcomingAppointment`). Datas no formato do idioma ativo (`careContactAppointmentText`). Testes: `care_contact_appointment_test.dart` (6 casos).

---

## Etapa 1.7 — Pedido de receita com estoque baixo (C11)

### Diagnóstico (2026-10-31)

O card do remédio mostra "Restam {count} doses. Marque a consulta para renovar a receita." quando `needsRefillWarning` é verdadeiro, sem ação. O envio de WhatsApp com fallback de clipboard e o seletor de contato existem na Pasta clínica, privados da tela.

### Decisões

| Ponto | Decisão |
|-------|---------|
| Botão | "Pedir receita" dentro do aviso de estoque, com área de toque de 44 pt |
| Contato | Só contatos com telefone, psiquiatras primeiro; um contato vai direto, vários abrem o seletor |
| Sem contato | Abre o compartilhar do sistema com o texto |
| Seletor | Sai da Pasta clínica para `care_contact_picker.dart` e passa a servir as duas telas |
| Mensagem | Montada por função pura, com nome, dosagem e doses restantes |

### Copy

| Chave | Texto |
|-------|-------|
| `refillRequestButton` | Pedir receita |
| `refillRequestMessage(name, count)` | Oi! Meu {name} está acabando: resta 1 dose / restam {count} doses. Consegue me mandar uma receita nova? |
| `refillRequestShareSubject` | Pedido de receita |

### Testes

Mensagem com 1 e com várias doses, ordem dos contatos (psiquiatra primeiro, sem telefone fora).

### Entrega (2026-10-31)

O aviso de estoque ganhou o botão "Pedir receita" (ícone de conversa, área de toque de 44 pt, rótulo de leitor de tela com o nome do remédio). Contatos com telefone vão em ordem com psiquiatra primeiro (`refillRequestContacts`); um contato abre o WhatsApp direto, vários abrem o seletor, que saiu da Pasta clínica para `care_contact_picker.dart` e mostra papel e telefone; sem contato, o texto vai para o compartilhar do sistema. O texto do aviso perdeu o "Marque a consulta" e passou a ter caso de zero e de uma dose, nos quatro idiomas. Testes: `refill_request_test.dart` (4 casos).

---

## Etapa 1.8 — Aviso de fim da janela (C10)

### Diagnóstico (2026-10-31)

`EfficacyWindowBar` mostra a dica `efficacyAdhdTip` em itálico do fim do pico até duas horas depois do fim da janela. Não existe sugestão de lanche e água.

### Decisões (D2)

| Ponto | Decisão |
|-------|---------|
| Quando | Última hora antes de `crashTime`; janela de até 1 hora mostra desde a tomada |
| Onde | Linha com ícone de água na barra de eficácia, no lugar da dica em itálico durante essa hora |
| Cálculo | Só `durationHours` cadastrado, em `EfficacyWindow.reboundNoticeStart` e `isEnding(now)` |
| Notificação | Fora (FUT-21 em Pesquisar mais) |
| Movimento | Linha estática; respeita reduzir movimento sem regra extra |

### Copy

| Chave | Texto |
|-------|-------|
| `efficacyEndingSoon(time)` | Termina às {time}. Coma algo leve e beba água agora. |

### Testes

Linha ativa entre `crashTime - 1h` e `crashTime`; inativa antes e depois; janela de 1 hora ativa desde a tomada.

### Entrega (2026-10-31)

`EfficacyWindow.reboundNoticeStart` e `isEnding` definem a última hora da duração cadastrada (desde a tomada em janela de até 1 hora). Nessa hora, a barra troca a dica em itálico por "Termina às {hora}. Coma algo leve e beba água agora." com o ícone de água em coral, a cor do fim da barra. Testes: `efficacy_window_ending_test.dart` (3 casos).

---

## Fora da Fase 1

A Fase 1.5 (calendário, timeline, tarefas, checklist de saída, ciclo, cafeína), a ponte mútua da Fase 2, os perfis de tom de voz (P08 / FUT-76), o gráfico de adesão (C9) e o crash predictor (FUT-21) ficam fora. Testes de CI (G3) entram quando o upload do TestFlight for repetível.

---

## Changelog deste documento

| Data | Nota |
|------|------|
| 2026-10-31 | Etapa 1.4 feita: build 0.5.0 (11) enviado ao TestFlight pelo Organizer do Xcode e em processamento na Apple; aviso de dSYM do `objective_c.framework` registrado |
| 2026-10-31 | Teste das entregas passa para a subfase Fase 1 Feedback (`FASE_1_FEEDBACK.md`), com roteiro V01 a V35 e lista no app Lembretes |
| 2026-10-31 | Etapas 1.2, 1.3, 1.5, 1.6, 1.7 e 1.8 feitas e 1.4 em revisão: API de Medicamentos lida pela ponte nativa (iOS 26+), vínculo no editor, merge de doses no domínio com estoque, chip do Check-in ligado às doses, próxima consulta, pedido de receita e aviso de fim da janela; política de privacidade revisada e versão 0.5.0+11. `flutter analyze` sem issues e `flutter test -j 1` 285/285 |
| 2026-10-31 | Planos detalhados das etapas 1.2 a 1.8 (diagnóstico do código, decisões, copy, arquivos e testes). D1, D2 e D3 viraram decisão a pedido da pessoa. Etapa 1.2 → `em implementação` |
| 2026-10-31 | Etapa 1.1 feita: adesão real por remédio no WhatsApp, PDF e card; sono e recuperação do período inteiro; tabela de sono sem corte; pré-visualização do PDF com o mesmo recorte do envio. `flutter analyze` sem issues, `flutter test -j 1` 246/246. Etapa 1.2 → `em planejamento` |
| 2026-10-31 | Criação depois do fechamento da Fase 0. Auditoria de partida marcou B6, E4, E5 e D8 como entregues, moveu C7 para leitura e merge (API de Medicamentos só leitura) e ordenou as etapas 1.1–1.8 em dois blocos. Etapa 1.1 → `em implementação` |
