# Lumen: versões e changelog

Este arquivo guarda a regra de numeração, a contagem interna de pontos e as notas de versão. O `pubspec.yaml` e o `AppVersion` (`lib/features/settings/domain/app_version.dart`) seguem o que está aqui; o teste `test/app_version_test.dart` falha se os dois divergirem.

## Como numerar (interno)

Os pontos e a conta ficam só neste arquivo e nas conversas do time. Nota de loja, tela Sobre e commit mostram só o número da versão e o que mudou.

Formato: `MAJOR.MINOR.PATCH+BUILD`. São três números porque a App Store só aceita três na versão visível.

### Pontos

Os pontos são a base; a versão só traduz a soma. Cada item de uma versão vale:

| Item | Pontos | Como conferir |
|------|-------:|---------------|
| Correção de bug | 1 | Algo marcado ✅ no DD volta a funcionar como descrito |
| Texto, tradução ou acessibilidade | 1 | Muda só ARB, `Semantics` ou copy |
| Ajuste visual numa tela | 2 | Muda layout, cor ou componente de tela existente, sem dado novo |
| Robustez ou desempenho | 2 | Muda timeout, fallback, cache ou tratamento de erro, com teste novo |
| Ajuste de uma função existente | 3 | Muda o comportamento de uma linha ✅ da §6, sem ID novo |
| Função pequena | 2 | Capacidade nova que cabe numa tela que já existe e completa uma linha da §6 sem criar outra: não abre tela nem rota, não integra SDK de saúde e não lê nem grava dado de saúde novo. Usar o seletor do sistema (galeria, câmera, data) ou guardar um campo novo no perfil não a torna grande. Ex.: foto de perfil |
| Função nova | 10 | Cria linha na §6 do DD, leva uma de 🟡/❌ a ✅, integra SDK de saúde, lê ou grava dado de saúde novo, ou cria tela ou rota nova |

Regras de soma:

1. Cada item conta uma vez por versão, na linha mais alta que se aplica. Dez correções na mesma tela valem 1 ponto.
2. Função nova vale 10 por versão, tenha ela uma ou várias funções novas. Os itens menores da mesma versão ficam absorvidos nesses 10.
3. Na dúvida entre função pequena e função nova, vale a pequena se todos os critérios dela forem atendidos; basta um critério da função nova para ela ser nova.
4. Mudança de uma só plataforma conta inteira; a versão é a mesma nas duas lojas.

### PATCH

O PATCH só cresce dentro da série e volta a 0 quando sai uma MINOR.

- **Versão com função nova** (uma ou várias): **+5 PATCH**, fixo. Na contagem, cada função vale 10 pontos.
- **Versão sem função nova:** **pontos da versão ÷ 2**, arredondado para baixo. Uma função pequena sozinha (2 pontos) anda 1 PATCH. Ponto ímpar fica guardado na contagem e entra na conta da próxima versão sem função nova.

### MINOR

A MINOR marca uma mudança drástica que ainda não é MAJOR. Ela sai por um de dois caminhos.

**1. Por marco.** Basta um, e a soma de pontos não importa:

| Marco | Como conferir |
|-------|---------------|
| Avanço de fase do roadmap | Fase nova aberta na §12 do DD |
| Área nova do app | Seção nova na §6 do DD (prefixo novo, como CAL ou EXP) ou aba nova no `LumenShell` |
| Fluxo principal novo | Muda como se faz check-in, se toma remédio ou se registra o dia, ou muda a navegação entre abas |
| Dado salvo migrado | Formato novo de dado já gravado, com migração; se não migrar, é MAJOR |

**2. Por volume.** Ao somar **60 pontos** na série sem nenhum marco: muitas melhorias juntas já mudaram o uso do app.

Faixas da contagem:

| Pontos na série | O que acontece |
|----------------:|----------------|
| 0 a 29 | PATCH normal |
| 30 a 59 | Alerta: antes do build da loja, conferir se algum marco passou sem registro. Se não passou, segue PATCH |
| 60 ou mais | MINOR por volume |

Nos dois caminhos a versão sai `x.(y+1).0`, a sobra se perde e a contagem volta a 0. Exemplo: o 0.7.0 publicado trouxe três funções (30 pontos) e nenhum marco; pela regra seria `0.6.15`, com alerta.

### MAJOR

`1.0.0` é o primeiro lançamento público. Depois dele, MAJOR só sobe com dado salvo que não migra, função removida ou app repensado.

### Envio à loja

- O `+BUILD` sobe em todo envio e nunca repete.
- Se a soma não completou um PATCH novo (uma correção de 1 ponto, por exemplo), o envio usa o mesmo número com `+BUILD` novo: `0.6.3+15` vira `0.6.3+16`.
- Versão publicada não volta nem é renumerada.
- Antes de gerar o build da loja, registre os itens na tabela abaixo e confira a conta.

## Contagem atual (interno)

Série `0.7`, aberta pelo envio de `0.7.0 (15)`. PATCH atual: 0. A próxima versão segue a regra do PATCH; `0.8.0` só com marco ou com 60 pontos.

| Versão | Item | Tipo | Pontos |
|--------|------|------|-------:|
| 0.7.5 | Perfil: Seu acompanhamento, Seu ritmo e tempo com o Lumen; acompanhamento no PDF e no WhatsApp | Função nova | 10 |
| 0.7.5 | Chips com largura fixa ao escolher (iOS e Android) e contorno visível no iOS; barra de status legível nas Licenças | absorvido pela função nova | 0 |
| 0.7.6 | Foto do perfil: galeria ou câmera, remover, aviso antes da câmera e aviso de acesso negado | Função pequena | 2 |
| próxima | Shell em `lib/app/` e roteamento dos avisos (remédio e tarefa) numa classe com teste próprio | Robustez | 2 |
| próxima | Fonte de saúde no Android: Samsung Health escolhível em todo Android, tentativa forçada sem o pacote visível, até três tentativas com mais tempo, nova tentativa automática, Tentar de novo e detalhes técnicos | Ajuste de função existente | 3 |
| próxima | Fase 1.5: compromissos do aparelho na linha do dia e na semana (CAL01–CAL03), dias fora da curva na Pasta (CAL04), gasto de hiperfoco (EXP01), curva de energia e foco (VIS01), checklist de saída (VIS02), bateria mental (VIS03), modo foco, micro-passos e gráfico da semana (TSK04–06), histórico do Des-Trava e aviso de inércia (U06), ciclo opt-in, cafeína e álcool, FC depois da dose (J1–J3) | Função nova | 10 |

| 1.0.0 | Catálogo de remédios com perfil de efeito e fonte (13 remédios), remédio livre com grupo, ajuste da duração, efeito contínuo com constância | Função nova | 10 |
| 1.0.0 | Desfazer dose tomada ou pulada; escolher profissional pelos contatos do aparelho | absorvido pela função nova | 0 |
| 1.0.0 | Efeito estimado e topo de Remédios redesenhados; aviso de estoque uma vez por remédio, no escuro e com texto grande | absorvido pela função nova | 0 |
| 1.0.0 | Estoque atualiza na hora ao tomar; PDF sem sono repetido nem título vazio; manifesto de privacidade | absorvido pela função nova | 0 |

Última versão: `1.0.0 (20)`, primeiro lançamento público (MAJOR pela regra de `1.0.0`; a `0.8.0` prevista não foi publicada). A contagem volta a 0 na série `1.0`.

Série `1.0`:

| Versão | Item | Tipo | Pontos |
|--------|------|------|-------:|
| 1.0.2 | Pergunta de neurodivergência (sim, ainda não sei, não, prefiro não dizer; lista em múltipla escolha) na ficha da primeira abertura e em Seu acompanhamento; tipo de TDAH só aparece com TDAH marcado; vai ao PDF e ao WhatsApp | Função pequena | 2 |
| 1.0.2 | TDAH sai dos textos gerais do app (boas-vindas, Sobre, grupos de remédio, nome do PDF) e da política de privacidade; passo do perfil vira "Sua ficha" | Texto | 1 |
| 1.0.2 | Aviso de versão nova no APK do site: lê o `latest.json` do site do Prism uma vez por dia, faixa no Início com Baixar e Agora não, interruptor e busca à mão em Ajustes; o AAB da Play e o iPhone ficam sem | Função pequena | 2 |

| 1.1.0 | Profissionais: o seletor de contatos do iPhone volta a devolver o número tocado (ponte própria no Runner; o pacote abria a ficha e não respondia ao toque) | Correção | 1 |
| 1.1.0 | Avisos de consulta (T10): consulta fixa (todo dia, toda semana, a cada 2 semanas, todo mês) ou avulsa, aviso na véspera e antecedência no dia (15 min a 2 h), nível Notificação, Em destaque ou Alarme; o toque abre a Pasta clínica | Função nova | 10 |
| 1.1.0 | Tom do app: casual, sério e informativo. 45 textos revistos (avisos, notificações, erros, boas-vindas, pedido de receita) sem gíria e em frase completa; regra registrada no DD §2 e no AGENTS.md | absorvido pela função nova | 0 |
| 1.1.0 | Fase 2 aberta: volta da ponte de água e atenção plena, com a linha "Outros apps hoje" no Dia (lê dado de saúde novo, sem permissão nova; o que o Lumen gravou não conta duas vezes) | Função nova (marco: fase nova abre MINOR) | 10 |
| 1.1.0 | Testes do resumo do período (médias de sono, foco, emoções, recuperação sem leitura) e dos planejadores de aviso de consulta e de check-in | absorvido pela função nova | 0 |
| 1.1.0 | Ciclo no Dia: pergunta única para perfil feminino, dia e fase de hoje com Começou hoje, Desfazer e Outro dia; o Perfil esconde a seção para perfil masculino; leitura do ciclo em formato estável para o futuro assistente | absorvido pela função nova | 0 |
| 1.1.0 | Lembretes de check-in (C11): horários fixos (12:30 e 19:30 de padrão) e até 3 sorteados por dia dentro do ritmo do Perfil, em Ajustes › Lembretes; o toque abre o Dia | absorvido pela função nova | 0 |

Soma da `1.0.2`: 5 pontos, sem função nova. Pela regra do PATCH, 5 ÷ 2 = 2: sai `1.0.2 (21)`, com 1 ponto guardado. Primeira versão com APK no site do Prism.

A `1.1.0` soma funções novas (avisos de consulta, lembretes de check-in, volta da ponte de saúde) e abre a Fase 2. Fase nova é marco de MINOR: sai `1.1.0 (22)`, a sobra se perde e a contagem volta a 0.

Última versão: `1.1.0 (22)`, 2026-12-07.

Série `1.1`:

| Versão | Item | Tipo | Pontos |
|--------|------|------|-------:|
| 1.2.0 | Dia do Lumen (P14): o app vira no sono, cada registro guarda o dia em que foi salvo e Remédios conta a dose de madrugada no dia anterior | Função nova (marco: muda como se registra o dia) | 10 |
| 1.2.0 | Lembretes de check-in ao longo do dia ou uma vez por dia e check-in de fechamento do dia, com "Fechar ontem" de manhã (C11, C12) | absorvido pela função nova | 0 |
| 1.2.0 | Preparo para dormir com aviso e lista no Dia, remédio de dormir preso à hora de dormir e hora planejada contra a real no card de Sono (S09, M11, S10) | absorvido pela função nova | 0 |
| 1.2.0 | Sinais de sono do aparelho: "Na cama" e Filtro de Foco do Foco Sono e atalhos do Relaxar no iPhone; detecção de sono do Google e modo Hora de dormir no Android (S11) | absorvido pela função nova | 0 |

A `1.2.0` muda como o dia é registrado, que é fluxo principal novo e marco de MINOR: sai `1.2.0 (23)`, com a contagem zerada.

Última versão: `1.2.0 (23)`, 2026-12-16.

Série `1.2`:

| Versão | Item | Tipo | Pontos |
|--------|------|------|-------:|
| 1.2.1 | APK do site: notificação quando sai versão nova, uma vez por build, e lembretes 3 e 7 dias depois; o toque abre a página de download | Ajuste de função existente | 3 |

Soma da `1.2.1`: 3 pontos, sem função nova. Pela regra do PATCH, 3 ÷ 2 = 1: sai `1.2.1 (24)`, com 1 ponto guardado. Só o APK do site; o iPhone segue na `1.2.0 (23)`.

Última versão: `1.2.1 (24)`, 2026-12-19.

Série `1.3`, aberta pela Fase 3 (marco: fase nova):

| Versão | Item | Tipo | Pontos |
|--------|------|------|-------:|
| 1.3.0 | Seus padrões (S12): tela com período, barras, dias comparados e confiança; motor novo com 12 regras no lugar das correlações sem comparação (S07) | Função nova (marco: fase nova) | 10 |
| 1.3.0 | Des-Trava por situação, com passos da pessoa e passo que vira tarefa diária (U05, U07) | absorvido pela função nova | 0 |
| 1.3.0 | Lembrete de check-in pulado logo depois de um check-in (C11) | absorvido pela função nova | 0 |
| 1.3.0 | Avisos de dose: "Tomei" com o app fechado, dose certa depois da meia-noite e em outro fuso, som ao adiar no iPhone; contagem zero em português; REM não medido fora dos alertas | absorvido pela função nova | 0 |
| 1.3.0 | Inglês, espanhol e japonês completos: 123 textos das versões 1.1 e 1.2 apareciam em português | absorvido pela função nova | 0 |
| 1.3.0 | Dose tomada ou pulada antes da hora não avisa mais no dia, nem por notificação nem pelo alarme do iPhone; desfazer traz o aviso de volta (M03) | absorvido pela função nova | 0 |
| 1.3.0 | Tela Energia e foco (VIS04): períodos, filtros, blocos que a pessoa organiza, editar e apagar check-in | absorvido pela função nova | 0 |
| 1.3.0 | Des-Trava vira Primeiro passo; Acalmar agora (U08) entra com respiração, 5-4-3-2-1 e relaxamento muscular | absorvido pela função nova | 0 |
| 1.3.0 | Widget "Cadê minhas coisas?" em três tamanhos, com itens e ordem à escolha (VIS05) | absorvido pela função nova | 0 |
| 1.3.0 | Gasto impulsivo: dia e hora da compra, edição e tela por mês (EXP01, EXP06) | absorvido pela função nova | 0 |
| 1.3.0 | Pasta clínica: cada bloco do card abre o detalhe do período, com gráfico e tabela (T11) | absorvido pela função nova | 0 |

Fase nova é marco de MINOR: sai `1.3.0 (25)`, o ponto guardado da `1.2.1` se perde e a contagem volta a 0. Enviada ao TestFlight em 2026-12-28; ainda não foi publicada nas lojas.

## Notas de versão

Texto para a loja, sem pontos.

### 1.3.0 (25)

- Seus padrões: o Lumen compara os dias com e sem um fator, como pouco sono REM ou poucos passos, e mostra quando há diferença, com quantos dias entraram na conta. Toque no card do Início para ver tudo.
- O Des-Trava agora se chama Primeiro passo e atende quatro situações: não consigo começar, perdi o foco, estímulo demais e sem energia. Você também pode escrever os seus passos em Ajustes e transformar um passo em tarefa diária.
- Acalmar agora: exercícios curtos de respiração, dos sentidos e de relaxamento, no Dia. Se precisar, a tela liga para o SAMU ou o CVV.
- Energia e foco: toque no card do Início para ver o gráfico do dia, da semana, do mês ou do intervalo que você escolher, com filtros e blocos que você organiza.
- Widget "Cadê minhas coisas?" para a tela de início, em três tamanhos. Escolha os itens e marque sem abrir o app.
- Gasto impulsivo: anote a compra no dia em que ela aconteceu, mesmo que você só perceba depois, e veja o total de cada mês.
- Pasta clínica: toque num bloco do card para ver os detalhes do período.
- Remédios: se você marca a dose antes da hora, o lembrete daquele horário não toca mais no dia.
- Lembretes de check-in não chegam logo depois de um check-in.
- Remédios: "Tomei" na pergunta "Já tomou?" funciona com o app fechado, e o aviso respondido depois da meia-noite marca a dose certa.
- O resumo para o profissional mostra zero quando não houve registro.
- Os textos em inglês, espanhol e japonês estão completos.

### 1.2.1 (24)

- Android baixado pelo site: quando sai versão nova, o Lumen avisa por notificação e lembra de novo alguns dias depois. O toque abre a página de download.

### 1.2.0 (23)

- O dia termina quando você dorme: o que você registra de madrugada, antes de dormir, conta no dia anterior.
- Lembretes de check-in ao longo do dia ou uma vez por dia, e um check-in que fecha o dia.
- Preparo para dormir: aviso antes da hora de dormir e uma lista curta no Dia. O remédio de dormir pode seguir a hora de dormir.
- No card de Sono, a hora em que você dormiu ao lado da hora planejada.
- No iPhone, filtro do Lumen para o Foco Sono e atalhos para o Relaxar. No Android, detecção de sono do Google e modo Hora de dormir no Android 15 ou mais novo.

### 1.1.0 (22)

- Consultas: escolha se a consulta repete (todo dia, toda semana, a cada 2 semanas ou todo mês) e receba aviso na véspera e antes do horário.
- Lembretes de check-in em Ajustes › Lembretes, em horários fixos ou sorteados dentro do seu dia. O toque abre o Dia.
- No Dia, a água e a atenção plena que outros apps gravaram hoje aparecem abaixo do contador.
- Ciclo no Dia: dia e fase de hoje, com Começou hoje.
- No iPhone, escolher um profissional pelos contatos volta a trazer o número tocado.
- Textos de avisos e notificações revistos para ficarem mais claros.

### 1.0.2 (21)

Primeira versão para Android baixada pelo site do Prism.

- Sua ficha: pergunta opcional sobre neurodivergência, com várias opções. Dá para mudar depois em Perfil › Seu acompanhamento.
- No Android baixado pelo site, o Lumen avisa quando sai versão nova e abre a página de download. Dá para desligar em Ajustes.
- Textos do app mais gerais, para qualquer rotina.

### 1.0.0 (20)

Primeira versão na App Store.

- Remédios: catálogo com como cada remédio age (início, pico e duração quando a bula ou um estudo informa, com a fonte na tela) para Venvanse, Ritalina, Ritalina LA, Concerta, zolpidem, clonazepam, melatonina e antidepressivos comuns. Qualquer outro remédio entra como livre.
- Remédios de uso contínuo mostram a constância da semana e o que a fonte diz sobre o tempo de resposta.
- Tomou por engano? Agora dá para desfazer a dose.
- Profissionais: escolha o contato direto da agenda do celular.
- Efeito da dose mais simples de ler, e o topo de Remédios mostra o resumo do dia.

Inclui tudo o que estava pronto para a 0.8.0:


- Linha do dia: o Raio-X de cada dia mostra, por hora, quando você acordou, as doses, os check-ins, os compromissos do calendário do celular, o Des-Trava e os gastos.
- Meus dias ganhou a visão de semana, com os compromissos de cada dia.
- No Dia: "Cadê minhas coisas?" antes de sair e um bloco para anotar gasto de hiperfoco.
- No Início: curva de energia e foco do dia e bateria mental (sono REM e HRV lado a lado).
- Tarefas: até 3 micro-passos, modo "Uma coisa só" e as tarefas feitas na semana.
- Check-in com cafeína e álcool; o Des-Trava mostra quantas vezes foi usado na semana e sugere uma volta curta em dia de poucos passos.
- Perfil: acompanhamento do ciclo menstrual, opcional e só no celular.
- Pasta clínica: dias fora da curva no período, com a linha de cada dia.
- No resumo do dia, a frequência cardíaca nas horas depois de cada dose.
- Android: dá para escolher o Samsung Health como fonte mesmo quando ele foi instalado por fora da loja. O Lumen insiste mais antes de ler pelo Health Connect e diz o que fazer quando o Samsung Health não responde.

### 0.7.6 (17), 2026-11-12

- Foto no perfil: escolha da galeria ou tire uma foto. Ela aparece no Perfil e no Início, e fica só neste celular.

### 0.7.5 (16), 2026-11-12

- Perfil com dois blocos novos: Seu acompanhamento (o que você conta sobre o seu cuidado, para levar à consulta) e Seu ritmo (horários de acordar e dormir e dias de trabalho ou estudo).
- O resumo para o profissional (PDF e WhatsApp) passa a trazer o acompanhamento que você preencheu.
- Seleções mais fáceis de ver: a opção escolhida ganha check, borda e cor, e as opções não mudam de lugar ao tocar.
- Correção da barra de status na tela de licenças.

### 0.7.0 (15), 2026-11-12

- Samsung Health Data SDK 1.1.0 no Android: sono com estágios, passos, exercício e perfil; FC de repouso, HRV e escrita seguem no Health Connect.
- Ajustes › Fonte dos dados de saúde (Android com Samsung Health): Automático, Samsung Health ou Health Connect, com o motivo quando o Samsung não conecta.
- Tela Sobre: versão, aviso de que não é dispositivo médico, CVV 188 e SAMU 192, dados e LGPD, termos de uso, licenças de código aberto.
- Seletores do Android com escolha visível (check, borda e preenchimento).
- Tom de voz com quatro opções de escrita; os antigos por gênero valem como Casual.

### 0.6.0 (12 a 14)

Navegação 2: Início só lê, Dia grava bloco a bloco, pilha própria por aba, profissionais na Pasta clínica. Vidro do sistema no iOS 26+.

### 0.5.0 (11)

Primeiro TestFlight: Fase 1, Bloco A.
