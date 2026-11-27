# Fase 1 Feedback — teste da versão 0.5.0

Documento à parte do [GDD.md](GDD.md) e do [FASE_1.md](FASE_1.md). Detalha a **subfase Feedback da Fase 1**: o teste no iPhone de tudo que as etapas 1.1 a 1.8 entregaram, mais o reparo do Conectar ao app Saúde (commit `609a151`). Segue o formato do [FASE_0_FEEDBACK.md](FASE_0_FEEDBACK.md).

**Build em teste:** Lumen 0.5.0 (build 11), commit `47750cd`, instalado no iPhone 11 com iOS 27.2. O mesmo build foi enviado ao TestFlight em 2026-10-31 pelo Organizer do Xcode e entrou em processamento na Apple.

**Roteiro:** 35 itens (V01 a V35), um por coisa a conferir. A lista "Lumen 0.5.0 · Fase 1" do app Lembretes tem os mesmos itens, com o ID no título, para marcar no iPhone durante o teste.

**Navegação 2 (0.6.0):** a pessoa pediu para repaginar a navegação em 2026-11-02, e a mudança entrou fora da regra `0.5.x` porque altera telas e fluxo. Os caminhos de V01, V20, V21, V23, V25, V26 e V28 foram corrigidos para a navegação nova; a lista do Lembretes ainda mostra os caminhos antigos. Os itens N01 a N10 cobrem o que mudou.

---

## Princípio da subfase

Esta subfase não traz função nova. O que o teste achar vira correção na série `0.5.x` (PATCH, sem mudar o significado da versão) ou entra no GDD como pedido para depois. Função nova espera a Fase 1.5. Dado de saúde errado, duplicado ou inventado tem prioridade sobre qualquer outro achado.

---

## Como testar e reportar

1. Siga a lista do Lembretes na ordem; cada item diz onde tocar e o que deve aparecer.
2. Deu certo: marque o item como concluído.
3. Deu errado: escreva na nota do item o que apareceu (print ajuda) e mande o ID aqui na conversa, ou use Perfil → engrenagem → Ajustes → Sobre → Mandar feedback com o ID no texto.
4. Itens do app Saúde (V10 a V20) precisam de um remédio cadastrado no app Saúde do iPhone, com horário.

---

## Status da subfase

Estados: `não iniciado` → `em andamento` → `feito`.

| Passo | O que é | Status | Atualizado |
|-------|---------|--------|------------|
| 1 | Rodar o roteiro V01 a V35 no iPhone 11 | feito | 2026-11-27 |
| 2 | Triagem dos achados (tabela abaixo) | feito | 2026-11-27 |
| 3 | Correções na série 0.5.x e reteste do item | feito | 2026-11-27 |
| 4 | Build corrigido no TestFlight | feito (0.7.6, build 17) | 2026-11-27 |
| 5 | Gate: decisão de ir à Fase 1.5 | feito: a pessoa deu a subfase por realizada e abriu a Fase 1.5 | 2026-11-27 |

---

## Roteiro de teste

| ID | Etapa | O que testar | Como e o que esperar | Resultado |
|----|-------|--------------|----------------------|-----------|
| V01 | Conectar / atualização | Conectar ao app Saúde abre uma folha só | Início → avatar → engrenagem → Ajustes → Saúde → Conectar. Esperado: uma única folha do app Saúde com todos os tipos; depois de Permitir, a gaveta fecha sozinha. | pendente |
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
| V20 | 1.3 | Meus dias mostra o ícone do app Saúde | Início → Ver calendário → hoje. Esperado: dose vinda do Saúde com o ícone do coração ao lado da hora. | pendente |
| V21 | 1.5 | Chip Tomei medicação já vem ligado | Com alguma dose tomada hoje, abra Dia e toque numa carinha. Esperado: chip 'Tomei medicação' marcado. | pendente |
| V22 | 1.5 | Ligar o chip avisa qual dose será marcada | Sem dose tomada e com dose vencida, ligue o chip. Esperado: 'Ao salvar, a dose das HH:MM de [remédio] fica como tomada.' | pendente |
| V23 | 1.5 | Salvar o Check-in marca a dose em Remédios | Toque em Salvar check-in e abra Remédios. Esperado: a dose aparece tomada e o estoque cai 1. | pendente |
| V24 | 1.5 | Desligar o chip não desfaz a dose | Com dose tomada, desligue o chip e salve. Esperado: em Remédios a dose continua tomada. | pendente |
| V25 | 1.6 | Marcar a próxima consulta no contato | Pasta clínica → contato → Próxima consulta → data e hora. Esperado: seletores do sistema e o botão mostra a data escolhida. | pendente |
| V26 | 1.6 | Contato na Pasta clínica mostra a consulta | Depois de salvar, o contato mostra 'Consulta [data]' com ícone de calendário. | pendente |
| V27 | 1.6 | Pasta clínica mostra a consulta mais próxima | Abra a Pasta clínica. Esperado: 'Próxima consulta: [data], com [nome]' acima do período. | pendente |
| V28 | 1.6 | Tirar data remove a consulta | No contato, toque no X ao lado da data e salve. Esperado: some do contato e da linha de próxima consulta. | pendente |
| V29 | 1.7 | Aviso de estoque com Pedir receita | Deixe um remédio com 5 doses ou menos. Esperado: 'Restam N doses.' e o botão 'Pedir receita'. | pendente |
| V30 | 1.7 | Pedir receita abre o WhatsApp do psiquiatra | Com psiquiatra cadastrado com telefone, toque em Pedir receita. Esperado: WhatsApp com a mensagem pronta. | pendente |
| V31 | 1.7 | Sem contato, abre o compartilhar | Sem contato com telefone, toque em Pedir receita. Esperado: folha de compartilhar do iPhone com o texto. | pendente |
| V32 | 1.7 | Estoque zerado muda o texto | Estoque em 0. Esperado: aviso 'Acabou o estoque.' e mensagem 'Oi! Estou sem [remédio]...'. | pendente |
| V33 | 1.8 | Barra avisa a última hora da janela | Cadastre um remédio com janela de 1 hora e tome. Esperado: 'Termina às HH:MM. Coma algo leve e beba água agora.' | pendente |
| V34 | Geral | Modo escuro nas telas novas | Ative o modo escuro e repasse V10, V22, V25, V29 e V33. Esperado: texto legível e cores certas. | pendente |
| V35 | Geral | Texto grande nas telas novas | Aumente o tamanho do texto do iPhone e repasse as mesmas telas. Esperado: nada cortado ou sobreposto. | pendente |

### Navegação 2 (0.6.0)

| ID | O que testar | Como e o que esperar | Resultado |
|----|--------------|----------------------|-----------|
| N01 | Início só lê | Abra o Início. Esperado: avatar, Hoje, Sono, Recuperação, Seus padrões e Meus dias; nada de profissionais nem cards de Tarefas. | pendente |
| N02 | Perfil e Ajustes separados | Toque no avatar. Esperado: só o cartão de identidade, sem a barra de abas; tocar no cartão edita. A engrenagem abre Ajustes, também sem a barra, sem seção de vidro; trocar o tema funciona e o voltar devolve o Início. | pendente |
| N03 | Tarefas na pilha do Dia | Dia → Ver todas as tarefas → voltar. Esperado: volta ao Dia, com a aba Dia marcada o tempo todo. | pendente |
| N04 | Aba guarda onde parou | Abra a Central de Tarefas, vá a Remédios e volte ao Dia. Esperado: a Central continua aberta; tocar de novo em Dia volta à raiz. | pendente |
| N05 | Água grava no toque | Some e tire água, feche o app de vez e reabra. Esperado: o valor continua e nenhum check-in novo aparece. | pendente |
| N06 | Check-in pela carinha | Dia → toque numa carinha → escreva na nota com o teclado aberto → Salvar check-in. Esperado: humor já marcado, campo visível acima do teclado, um card novo em Hoje, por horário. | pendente |
| N07 | Nota pela gaveta | Dia → Escrever nota → Salvar nota. Esperado: Salvar desligado com os campos vazios; card novo sem check-in. | pendente |
| N08 | Notificação de tarefa | Com o app fechado, toque no corpo de um aviso de tarefa. Esperado: abre o Dia, com a tarefa no checklist. | pendente |
| N09 | Profissionais na Pasta | Pasta clínica → editar um profissional. Esperado: quem tem a próxima consulta vem primeiro; a seção aparece mesmo com o app de saúde carregando. | pendente |
| N10 | Água no app Saúde | Com a sincronização ligada, some 3 copos rápido e confira 3 no Saúde; some 1 e tire 1 em menos de 3 s e confira que nada foi escrito. | pendente |

### Acabamento (2026-11-11)

Auditoria no simulador do iPhone 17 com dados de exemplo, no claro e no escuro. Falta repetir no iPhone 11.

| ID | O que testar | Como e o que esperar | Resultado |
|----|--------------|----------------------|-----------|
| A01 | Texto corrido | Abra Início e Dia. Esperado: letras do texto corrido com o espaçamento normal do iPhone, sem aparência esticada. | pendente |
| A02 | Nome do humor | Faça um check-in tocando em Bem. Esperado: "Bem" no card do Dia, em Meus dias e no PDF. | pendente |
| A03 | Unidade do estoque | Cadastre um comprimido e um líquido. Esperado: "comprimidos" e "doses" no card e no Estoque; o campo do cadastro muda com a forma. | pendente |
| A04 | Remédios sem buraco | Role a aba Remédios. Esperado: Estoque logo abaixo das doses; dosagem encostada no fim da linha. | pendente |
| A05 | Exportar sem sono | Com o app de saúde desligado, abra a Pasta clínica. Esperado: "Sem dados de sono" no card, no WhatsApp e no PDF, sem 0,0h nem alerta de REM. | pendente |
| A06 | Singular e vírgula | Com um registro só de sobrecarga, veja o card e o texto do WhatsApp. Esperado: "1 registro", "1 vez" e horas com vírgula (6,5h). | pendente |
| A07 | Telefone | Pasta clínica → Meus profissionais. Esperado: "+55 11 99999-0000". | pendente |
| A08 | Outros idiomas | Mude o idioma do app para inglês. Esperado: Início, Dia e gavetas sem frase em português. | pendente |
| A09 | Vou tomar | Remédio no nível Alarme, aviso na hora: toque em Vou tomar. Esperado: o som para, o card em Remédios e o Início mostram a dose esperando confirmação, e a dose não conta como tomada. | pendente |
| A10 | Pergunta depois | Depois do Vou tomar, espere 10 minutos. Esperado: "Já tomou {nome}?" com Tomei e Ainda não; Tomei marca a dose e para as perguntas; Ainda não traz a pergunta de novo. | pendente |
| A11 | Desligar a confirmação | No cadastro do remédio, desligue Confirmar a dose. Esperado: o aviso volta a ter Tomar, que marca a dose direto. | pendente |
| A12 | Barra de vidro | iPhone com iOS 26+. Role o Início até o fim. Esperado: a barra perto da borda de baixo, como nos apps do sistema, e o último card inteiro acima dela. Toque de Início em Remédios: a pílula vai direto, sem parar em Dia. | pendente |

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
| Navegação | Labirinto e redundância entre Início, Dia e Perfil; "Salvar o dia" criava check-in com valores padrão; toque no aviso de tarefa não abria nada | Navegação 2, versão 0.6.0 (GDD I9) | feito, falta testar no iPhone (N01 a N10) |
| Exportação | Sem noite lida do app de saúde, card, WhatsApp e PDF mostravam "0.0h" de sono e alerta de REM | correção imediata (dado inventado) | feito, falta testar (A05) |
| Exportação | "1 registros", "1 vezes", ponto decimal em português, linhas da rotina no card sem a data | correção de copy | feito, falta testar (A06) |
| Tipografia | Texto corrido no iOS herdava o espaçamento de letras do Material (+0,5) | correção de layout | feito, falta testar (A01) |
| Check-in | O mesmo registro aparecia como Bem, Bom e Agradável conforme a tela | correção de copy | feito, falta testar (A02) |
| Remédios | Buraco antes do Estoque; "cápsulas" para comprimido; ícone do comprimido parecia caixa desmarcada; dosagem solta no meio da linha | correção de layout e copy | feito, falta testar (A03, A04) |
| Idiomas | 37 textos da 0.6.0 sem inglês, espanhol e japonês; 23 chaves órfãs no espanhol; textos falando em "salvar o dia" | correção de copy | feito, falta testar (A08) |
| Pasta clínica e Perfil | Telefone em dígitos crus; interruptor verde do sistema; ícone de coração em altura e peso | correção de layout | feito, falta testar (A07) |
| Remédios | A pessoa tocava em Tomar no aviso, se distraía antes de tomar e o app não lembrava de novo | função nova pedida na subfase (GDD M10) | feito, falta testar (A09 a A11) |
| Onboarding | O último passo exige nome, nascimento, tom, altura, peso e sexo biológico; o GDD (§7 e §8 F6b) dizia que tudo é opcional | decisão da pessoa em 2026-11-11: o perfil continua obrigatório; o GDD foi ajustado | feito |

---

## Critério de saída

Os 35 itens marcados como ok, ou com a correção feita e o item testado de novo; build corrigido no TestFlight; decisão registrada no GDD §12 sobre começar a Fase 1.5.

---

## Changelog deste documento

| Data | Nota |
|------|------|
| 2026-11-27 | Subfase fechada por decisão da pessoa; os passos 1 a 5 viram `feito` e a Fase 1.5 começa ([FASE_1_5.md](FASE_1_5.md)) |
| 2026-10-31 | Build 0.5.0 (11) enviado ao TestFlight; o roteiro vale para o iPhone 11 e para quem instalar pelo TestFlight |
| 2026-11-11 | Confirmação da dose (M10): Vou tomar, pergunta em 10, 20 e 30 minutos; itens A09 a A11 |
| 2026-11-11 | Acabamento: auditoria no simulador, oito achados corrigidos; o perfil do onboarding continua obrigatório por decisão da pessoa; itens A01 a A08 |
| 2026-11-02 | Navegação 2 (0.6.0): caminhos do roteiro corrigidos e itens N01 a N10 |
| 2026-10-31 | Criação: roteiro V01 a V35 a partir das entregas 1.1 a 1.8 e do reparo do Conectar; lista espelhada no app Lembretes; passo 1 → `em andamento` |
