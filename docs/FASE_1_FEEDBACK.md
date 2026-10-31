# Fase 1 Feedback — teste da versão 0.5.0

Documento à parte do [GDD.md](GDD.md) e do [FASE_1.md](FASE_1.md). Detalha a **subfase Feedback da Fase 1**: o teste no iPhone de tudo que as etapas 1.1 a 1.8 entregaram, mais o reparo do Conectar ao app Saúde (commit `609a151`). Segue o formato do [FASE_0_FEEDBACK.md](FASE_0_FEEDBACK.md).

**Build em teste:** Lumen 0.5.0 (build 11), commit `47750cd`, instalado no iPhone 11 com iOS 27.2. O mesmo build foi enviado ao TestFlight em 2026-10-31 pelo Organizer do Xcode e entrou em processamento na Apple.

**Roteiro:** 35 itens (V01 a V35), um por coisa a conferir. A lista "Lumen 0.5.0 · Fase 1" do app Lembretes tem os mesmos itens, com o ID no título, para marcar no iPhone durante o teste.

---

## Princípio da subfase

Esta subfase não traz função nova. O que o teste achar vira correção na série `0.5.x` (PATCH, sem mudar o significado da versão) ou entra no GDD como pedido para depois. Função nova espera a Fase 1.5. Dado de saúde errado, duplicado ou inventado tem prioridade sobre qualquer outro achado.

---

## Como testar e reportar

1. Siga a lista do Lembretes na ordem; cada item diz onde tocar e o que deve aparecer.
2. Deu certo: marque o item como concluído.
3. Deu errado: escreva na nota do item o que apareceu (print ajuda) e mande o ID aqui na conversa, ou use Configurações → Sobre → Mandar feedback com o ID no texto.
4. Itens do app Saúde (V10 a V20) precisam de um remédio cadastrado no app Saúde do iPhone, com horário.

---

## Status da subfase

Estados: `não iniciado` → `em andamento` → `feito`.

| Passo | O que é | Status | Atualizado |
|-------|---------|--------|------------|
| 1 | Rodar o roteiro V01 a V35 no iPhone 11 | em andamento | 2026-10-31 |
| 2 | Triagem dos achados (tabela abaixo) | não iniciado | 2026-10-31 |
| 3 | Correções na série 0.5.x e reteste do item | não iniciado | 2026-10-31 |
| 4 | Build corrigido no TestFlight | não iniciado | 2026-10-31 |
| 5 | Gate: decisão de ir à Fase 1.5 | não iniciado | 2026-10-31 |

---

## Roteiro de teste

| ID | Etapa | O que testar | Como e o que esperar | Resultado |
|----|-------|--------------|----------------------|-----------|
| V01 | Conectar / atualização | Conectar ao app Saúde abre uma folha só | Configurações → Saúde → Conectar. Esperado: uma única folha do app Saúde com todos os tipos; depois de Permitir, a gaveta fecha sozinha. | pendente |
| V02 | Conectar / atualização | Dados antigos continuam depois da atualização | Abra Início, Dia e Remédios. Esperado: check-ins, remédios, doses e tarefas de antes seguem lá. | pendente |
| V03 | 1.1 | Pasta clínica: seção Doses no WhatsApp | Pasta clínica → 7 dias → Copiar texto. Esperado: bloco *Doses* com uma linha por remédio (tomadas, puladas, sem registro). | pendente |
| V04 | 1.1 | Linha do Check-in some quando há dose registrada | No mesmo texto do WhatsApp, a linha 'Remédio tomado: X de Y registros' não aparece se houver dose no período. | pendente |
| V05 | 1.1 | PDF com tabela Doses e KPI de medicação | Pasta clínica → Ver PDF. Esperado: KPI 'Medicação no período' com tomadas / total e tabela Doses depois de Recuperação. | pendente |
| V06 | 1.1 | PDF de 30 dias lista todas as noites de sono | Escolha 30 dias e abra o PDF. Esperado: tabela de sono com mais de 7 noites, quebrando de página se precisar. | pendente |
| V07 | 1.1 | Trocar para 30 dias espera a leitura | Toque em 30. Esperado: botões de envio mostram carregando por um instante e depois liberam, sem tela piscando. | pendente |
| V08 | 1.1 | Card visual mostra Doses tomadas | Pasta clínica → card semanal. Esperado: bloco 'Doses tomadas' com X de Y no lugar de 'Remédio no check-in'. | pendente |
| V09 | 1.1 | Ver PDF respeita o período e sem nota do Check-in | Com 7 dias, Ver PDF. Esperado: só dados dos 7 dias e nenhuma nota livre do Check-in. | pendente |
| V10 | 1.2 | Editor do remédio mostra a seção App Saúde | Remédios → editar um remédio. Esperado: seção 'App Saúde' com 'Escolher no app Saúde' (iOS 26+). | pendente |
| V11 | 1.2 | Liberar remédios abre a tela do app Saúde | Escolher no app Saúde → Liberar remédios. Esperado: tela do iPhone para escolher quais remédios o Lumen lê. | pendente |
| V12 | 1.2 | Vincular, salvar e reabrir | Escolha um remédio, salve, reabra o editor. Esperado: 'Ligado a [nome] no app Saúde'. | pendente |
| V13 | 1.2 | Remédio já ligado aparece desativado | Abra a lista em outro remédio do Lumen. Esperado: o item já usado aparece apagado com 'Já ligado a [nome]'. | pendente |
| V14 | 1.2 | Desvincular volta para Sem vínculo | Desvincular → Salvar → reabrir. Esperado: 'Sem vínculo. Dose marcada no app Saúde não entra aqui.' | pendente |
| V15 | 1.2 | Importar do app Saúde pela aba Remédios | Toque no ícone de coração no topo de Remédios. Esperado: remédios do Saúde entram ou o aviso diz que não há novos. | pendente |
| V16 | 1.3 | Dose marcada no app Saúde aparece no card | Marque uma dose no app Saúde, abra Remédios no Lumen. Esperado: 'Tomada às HH:MM no app Saúde'. | pendente |
| V17 | 1.3 | Estoque desconta uma vez com dose do Saúde | Depois do V16, confira o estoque do remédio. Esperado: menos 1, e não muda ao reabrir a aba. | pendente |
| V18 | 1.3 | Dose marcada no Lumen não muda | Tome uma dose no Lumen e marque outra coisa no Saúde para o mesmo horário. Esperado: o Lumen mantém a sua marcação. | pendente |
| V19 | 1.3 | Reabrir Remédios não duplica dose | Saia e volte para Remédios algumas vezes. Esperado: um card por horário, sem cópia. | pendente |
| V20 | 1.3 | Meus dias mostra o ícone do app Saúde | Início → Meus dias → hoje. Esperado: dose vinda do Saúde com o ícone do coração ao lado da hora. | pendente |
| V21 | 1.5 | Chip Tomei medicação já vem ligado | Com alguma dose tomada hoje, abra Dia → Check-in. Esperado: chip 'Tomei medicação' marcado. | pendente |
| V22 | 1.5 | Ligar o chip avisa qual dose será marcada | Sem dose tomada e com dose vencida, ligue o chip. Esperado: 'Ao salvar, a dose das HH:MM de [remédio] fica como tomada.' | pendente |
| V23 | 1.5 | Salvar o Check-in marca a dose em Remédios | Salve o Dia e abra Remédios. Esperado: a dose aparece tomada e o estoque cai 1. | pendente |
| V24 | 1.5 | Desligar o chip não desfaz a dose | Com dose tomada, desligue o chip e salve. Esperado: em Remédios a dose continua tomada. | pendente |
| V25 | 1.6 | Marcar a próxima consulta no contato | Início → contato → Próxima consulta → data e hora. Esperado: seletores do sistema e o botão mostra a data escolhida. | pendente |
| V26 | 1.6 | Contato no Início mostra a consulta | Depois de salvar, o contato mostra 'Consulta [data]' com ícone de calendário. | pendente |
| V27 | 1.6 | Pasta clínica mostra a consulta mais próxima | Abra a Pasta clínica. Esperado: 'Próxima consulta: [data], com [nome]' acima do período. | pendente |
| V28 | 1.6 | Tirar data remove a consulta | No contato, toque no X ao lado da data e salve. Esperado: some do Início e da Pasta clínica. | pendente |
| V29 | 1.7 | Aviso de estoque com Pedir receita | Deixe um remédio com 5 doses ou menos. Esperado: 'Restam N doses.' e o botão 'Pedir receita'. | pendente |
| V30 | 1.7 | Pedir receita abre o WhatsApp do psiquiatra | Com psiquiatra cadastrado com telefone, toque em Pedir receita. Esperado: WhatsApp com a mensagem pronta. | pendente |
| V31 | 1.7 | Sem contato, abre o compartilhar | Sem contato com telefone, toque em Pedir receita. Esperado: folha de compartilhar do iPhone com o texto. | pendente |
| V32 | 1.7 | Estoque zerado muda o texto | Estoque em 0. Esperado: aviso 'Acabou o estoque.' e mensagem 'Oi! Estou sem [remédio]...'. | pendente |
| V33 | 1.8 | Barra avisa a última hora da janela | Cadastre um remédio com janela de 1 hora e tome. Esperado: 'Termina às HH:MM. Coma algo leve e beba água agora.' | pendente |
| V34 | Geral | Modo escuro nas telas novas | Ative o modo escuro e repasse V10, V22, V25, V29 e V33. Esperado: texto legível e cores certas. | pendente |
| V35 | Geral | Texto grande nas telas novas | Aumente o tamanho do texto do iPhone e repasse as mesmas telas. Esperado: nada cortado ou sobreposto. | pendente |

---

## Triagem dos achados

| Tipo de achado | Destino |
|----------------|---------|
| Dado de saúde errado, duplicado ou inventado | correção imediata, antes de qualquer outro item |
| Função não faz o que o roteiro diz | correção `0.5.x` nesta subfase |
| Texto confuso, robótico ou com tom de culpa | correção de copy nesta subfase, pelo guia `WP:AISIGNS` |
| Layout cortado, sobreposto ou ilegível | correção nesta subfase |
| Pedido de função nova | §13 do GDD ou plano da Fase 1.5, fora desta subfase |

### Achados

| Item | O que apareceu | Destino | Status |
|------|----------------|---------|--------|
| | | | |

---

## Critério de saída

Os 35 itens marcados como ok, ou com a correção feita e o item testado de novo; build corrigido no TestFlight; decisão registrada no GDD §12 sobre começar a Fase 1.5.

---

## Changelog deste documento

| Data | Nota |
|------|------|
| 2026-10-31 | Build 0.5.0 (11) enviado ao TestFlight; o roteiro vale para o iPhone 11 e para quem instalar pelo TestFlight |
| 2026-10-31 | Criação: roteiro V01 a V35 a partir das entregas 1.1 a 1.8 e do reparo do Conectar; lista espelhada no app Lembretes; passo 1 → `em andamento` |
