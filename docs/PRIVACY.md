# Política de Privacidade — Lumen

**Última atualização:** 2026-12-28  
**App:** Lumen (`dev.prism.lumen`)  
**URL pública:** https://goobinexe.github.io/lumen-privacy/  
**Contato:** pelo app, em Configurações → Mandar feedback (e-mail de suporte dedicado entra nesta página quando existir)

Este texto descreve o que o Lumen faz com dados no aparelho. Vale para iOS e Android. É a base da Nutrition Label (Apple) e do Data safety (Google Play). A página HTML em `site/index.html` espelha este documento para o GitHub Pages.

---

## Resumo

O Lumen é **offline-first e privacy-first**.

- O app funciona sem conta e sem login, e o Lumen não tem nuvem própria.
- Nenhum dado pessoal, de saúde ou biométrico é enviado a servidores do Lumen.
- Integrações (Health Connect / Apple Health, calendário do aparelho, compartilhar PDF/WhatsApp) acontecem **no aparelho** ou só quando **você** escolhe compartilhar.

---

## Quem controla os dados

Os dados que você registra no Lumen ficam **no seu aparelho**, sob o identificador `dev.prism.lumen`. Você controla o que fica, o que apaga e o que compartilha.

O Lumen **não** opera um backend de conta nem um serviço de sincronização em nuvem nesta versão.

---

## Quais dados o app guarda no aparelho

Dependendo do que você usa:

| Tipo | Exemplos | Onde fica |
|------|----------|-----------|
| Perfil local | Nome/apelido, nascimento, altura, peso, sexo biológico, tom de voz, foto (opcional), acompanhamento que você informa (neurodivergências que você marcar, situação, tipo, ano e anotação), horários de acordar e dormir e dias de trabalho ou estudo | Preferências locais do app; a foto, na pasta do app |
| Humor e rotina | Check-in (humor, foco, energia), Foco do dia, água, hábitos, reflexão, pauta | Preferências locais do app |
| Medicação | Nome, posologia, horários, tomadas/puladas, estoque, vínculo com o remédio do app Saúde (iPhone) | Preferências locais do app |
| Tarefas | Itens, micro-passos, períodos, lembretes, quiet hours, histórico de tarefas feitas (120 dias) | Preferências locais do app |
| Prótese do dia | Aberturas do Primeiro passo com a situação escolhida, passos que você escrever para ele, usos do Acalmar agora (técnica, duração e como você ficou; o registro pode ser desligado), checklist de saída do dia, gastos impulsivos (valor, dia e hora da compra e descrição opcional), cafeína e álcool marcados no check-in | Preferências locais do app |
| Ciclo menstrual (opcional, desligado por padrão) | Datas de início da menstruação que você marca | Preferências locais do app; não vai ao app de saúde nem ao export |
| Contatos de cuidado | Nome, papel, telefone e data da próxima consulta (você digita ou escolhe um contato do aparelho) | Preferências locais do app |
| Preferências | Tema, idioma, sync de saúde/calendário | Preferências locais do app |
| Export / backup | PDF, texto, JSON compartilhados por você | Só quando você exporta ou compartilha |

O widget "Cadê minhas coisas?" guarda uma cópia dos itens escolhidos e do que está marcado, numa área do aparelho que só o Lumen e o widget dele leem. Quem vê a sua tela de início vê esses itens.

Chaves locais usam o prefixo `noa_*` (ex.: `noa_mood_entries_v2`). Uma atualização da loja **não** apaga esse armazenamento de propósito.

---

## Saúde do aparelho (Health Connect / Apple Health)

Com o seu consentimento no sistema:

**Leitura (quando disponível e autorizada):** sono, frequência cardíaca (também nas horas depois de cada dose tomada, para mostrar a FC máxima e a média no resumo do dia), HRV, FC em repouso, passos, exercício, altura, peso, hidratação e sessões de atenção plena (no Android, exercícios de respiração guiada); no iOS também estado emocional, luz do dia e exposição a som. A água e a atenção plena de hoje gravadas por **outros apps** aparecem no Dia, separadas do seu contador, e o que o próprio Lumen gravou não é contado duas vezes. Esses valores são lidos na hora, não ficam salvos no Lumen e não vão ao export.

**Remédios do app Saúde (iPhone com iOS 26 ou mais novo):** o Lumen só lê os remédios que você escolhe na tela do app Saúde, quando toca em Liberar remédios ou em importar. Desses remédios, lê o nome, a forma, o código RxNorm e as doses marcadas como tomadas ou puladas, para mostrar a dose no card certo e contar a adesão no material clínico. A API da Apple não deixa apps gravarem doses no app Saúde; o que você marca no Lumen fica no Lumen.

**Escrita (quando o tipo existe nos dois lados e você autorizou):** o que o Lumen puder espelhar de volta (ex.: hidratação). Tipos só de um SDK ficam no domínio local do app na outra plataforma.

**Seus padrões:** as comparações são calculadas no aparelho com os seus check-ins e com o sono e a atividade dos últimos 14, 30 ou 90 dias, lidos na hora. O resultado não fica salvo. No material para o profissional entram só as comparações que já são padrão; as de álcool e cafeína nunca entram.

Sem permissão, o app continua usável com o que você registrou localmente — ou vazio, se não houver registro. O Lumen **não inventa** dado de saúde.

HRV: SDNN no iOS e RMSSD no Android; unidades ficam no domínio, sem métrica misturada.

---

## Sono e fim do dia

O Lumen considera que o seu dia termina quando você dorme. Para saber a que horas isso aconteceu, ele usa o sono lido do app de saúde e, quando você liga, sinais do próprio aparelho:

- **Tempo "Na cama" (iPhone):** com a permissão de sono que você já deu ao app Saúde, o Lumen lê o tempo na cama que o iPhone registra quando o horário de sono está ligado.
- **Foco Sono (iPhone):** se você adicionar o filtro do Lumen ao Foco Sono, o sistema avisa o Lumen quando o Foco liga e desliga. O Lumen anota só esses dois horários.
- **Atalhos (iPhone):** "Fui dormir" anota a hora; "Preparar para dormir" e "Fechar o dia" só abrem o app.
- **Detecção de sono (Android):** com a permissão Atividade física, o Google Play Services entrega ao Lumen o início e o fim de cada trecho de sono que ele detectou no aparelho. O Lumen não recebe outro dado de movimento.
- **Modo Hora de dormir (Android 15 ou mais novo):** com o acesso Não perturbe, o Lumen cria um modo que liga o Não perturbe, os tons de cinza e o tema escuro na hora de dormir do seu Perfil e desliga na hora de acordar. Você pode apagar o modo nos Ajustes do sistema ou desligar no Lumen.

Esses horários ficam só no aparelho por até 14 dias, servem para decidir a que dia cada registro pertence e não vão ao export.

---

## Calendário, notificações e alarmes

- **Calendário:** leitura/escrita do calendário do aparelho só com permissão, para enriquecer o Raio-X do dia. Os compromissos são lidos na hora de mostrar a linha do dia e a semana em Meus dias; o Lumen não os altera, não guarda cópia e não os coloca no export. O evento espelhado inclui água, hábitos e medicação do dia — **não** inclui reflexão noturna nem pauta íntima (essas só saem no export clínico quando você libera o toggle).
- **Notificações locais:** lembretes de dose e de tarefas no próprio aparelho (canais locais). Não passam por servidor do Lumen.
- **Alarmes exatos (Android):** usados para lembretes no horário certo; você pode gerenciar isso nos Ajustes do sistema.
- **Alarme do iPhone (iOS 26 ou mais novo):** remédios e tarefas no nível Alarme usam o alarme do sistema (AlarmKit), com a sua permissão. O alarme guarda só o nome do remédio ou da tarefa e o horário, no próprio aparelho.
- **Pedido de receita:** o botão Pedir receita monta uma mensagem com o nome do remédio e as doses restantes e abre o WhatsApp ou o compartilhar do sistema. Nada é enviado sem você tocar em enviar.

---

## Foto, câmera e contatos

- **Foto do perfil:** a galeria abre pelo seletor do sistema e o Lumen recebe só a foto escolhida. A câmera só abre se você pedir. A foto não entra no PDF nem no WhatsApp.
- **Escolher dos contatos:** o seletor do sistema mostra a sua agenda, e o Lumen recebe só o nome e o telefone do contato que você tocar. O app não lê a agenda.

---

## Compartilhamento e terceiros

O Lumen **não vende** dados e **não envia** registros pessoais ou de saúde a servidores próprios.

- **Compartilhamento iniciado por você:** PDF clínico, texto para WhatsApp, card semanal e backup local usam a folha de compartilhar do sistema. O destino (terapeuta, WhatsApp, e-mail, arquivo) é **sua escolha**. Arquivos temporários usados só para abrir o share são apagados em seguida no aparelho.
- **Health Connect / Apple Health e calendário:** ficam no aparelho / apps de saúde e agenda do sistema, com as permissões que você concedeu.
- **Lojas de apps (Google Play / App Store):** processam instalação, atualização e, quando aplicável, dados de diagnóstico da própria loja. Isso **não** inclui o conteúdo clínico que você registra no Lumen.
- **Aviso de versão nova (só no Android baixado pelo site do Prism):** uma vez por dia o app baixa um arquivo público com o número da versão mais recente (`goobinexe.github.io/prism-site/lumen/latest.json`, hospedado no GitHub Pages). O pedido não leva nenhum dado seu; como em qualquer acesso a um site, o servidor vê o endereço IP. Dá para desligar em Configurações › Atualizações. O Lumen da App Store e o da Google Play não fazem essa busca.
- **Formulário de feedback:** se você abrir “Mandar feedback” nas Configurações, o que você digitar no formulário externo segue a política desse provedor — o Lumen não anexa automaticamente humor, sono, doses ou export clínico.

---

## O que o Lumen não faz

- O Lumen **não é um dispositivo médico** e **não diagnostica, trata, cura ou previne** nenhuma condição médica. É um companion de rotina e organização para o dia a dia (incluindo apoio a pessoas neurodivergentes). Para aconselhamento, diagnóstico ou tratamento, consulte um profissional de saúde.
- Não exige conta nem rede social.
- Não vende dados e não usa seus dados de saúde para anúncio.
- Não amostra microfone nem sensor de luz para imitar relógio; luz/áudio no Android, enquanto não houver permissão pedida, são registro local se existirem.

---

## Crianças

O Lumen não é dirigido a crianças menores de 13 anos. 

---

## Seus controles

- Revogar Health Connect / Apple Health e calendário nos Ajustes do sistema.
- Tirar o filtro do Lumen do Foco Sono, revogar a permissão Atividade física ou o acesso Não perturbe nos Ajustes do sistema.
- Apagar dados do app (limpar armazenamento / desinstalar).
- Exportar backup local quando quiser levar os dados consigo.
- Escolher o que entra no material clínico (ex.: ocultar notas íntimas).

---

## Alterações desta política

Mudanças relevantes aparecem neste documento com nova data. Em builds de teste (TestFlight / Play Internal), a cópia no app e esta política devem dizer a mesma coisa sobre o que o app lê e grava.

---

## Contato

Dúvidas de privacidade: abra o Lumen → Configurações → **Mandar feedback**. Quando houver e-mail de suporte dedicado, ele passa a constar nesta política e na URL pública.
