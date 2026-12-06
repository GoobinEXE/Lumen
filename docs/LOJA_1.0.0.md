# Ficha da App Store: Lumen 1.0.0 (20)

Textos e respostas para o App Store Connect. As artes ficam em `Design/store/app-store/`: seis capturas de 6,9" (1320 × 2868), `cabecalho.png` (5244 × 2950) e `busca.png` (3840 × 2560). `gerar.mjs` monta todas a partir das telas reais em `telas/`, com uma pessoa fictícia.

## Ficha em português (Brasil)

**Nome (30):** Lumen - Rotina e Foco (nome já reservado na conta)

**Subtítulo (30):** Humor, remédios e foco do dia

**Texto promocional (170):** Registre humor e foco em poucos toques, receba o lembrete do remédio e leve um resumo pronto para a consulta. Sem conta, com tudo guardado no seu iPhone.

**Palavras-chave (100):** hiperfoco,remedio,lembrete,medicacao,sono,tarefas,habitos,psiquiatra,terapia,diario,ansiedade,tdah

**Descrição:**

O Lumen ajuda quem vive com TDAH a organizar o dia e a lembrar, na consulta, do que aconteceu entre uma sessão e outra.

SEU DIA
Escolha como você está e registre foco e energia em poucos toques. Fixe uma tarefa como Foco do dia, quebre em até três passos e confira chave, carteira e remédio antes de sair. Travou? O Des-Trava propõe três passos curtos e um minuto no relógio.

REMÉDIOS
Cadastre qualquer remédio, com vários horários, estoque e lembrete. No iPhone com iOS 26 ou mais novo, o nível Alarme toca em tela cheia, mesmo no silencioso. Para alguns remédios, o app mostra quando costuma vir o pico e cita a bula ou o estudo de onde saiu o dado. Marcou por engano? Dá para desfazer.

SONO E PADRÕES
Com a sua permissão, o Lumen lê sono, batimentos, passos e outros dados do app Saúde e compara com o seu humor e o seu foco.

PARA A CONSULTA
Monte um resumo de 7, 14 ou 30 dias em PDF, texto para WhatsApp ou imagem. Você escolhe se as notas íntimas entram.

PRIVACIDADE
Sem conta, sem anúncio e sem servidor do Lumen. Os registros ficam no seu iPhone e só saem quando você compartilha.

O Lumen não é um dispositivo médico, não faz diagnóstico e não substitui o profissional de saúde. Os horários de efeito são estimativas e variam de pessoa para pessoa. Fale com quem receitou antes de mudar dose ou horário.

**Novidades:** não se aplica à primeira versão.

**URL de suporte:** https://goobinexe.github.io/lumen-privacy/suporte.html

**URL da política de privacidade:** https://goobinexe.github.io/lumen-privacy/

**Copyright:** 2026 Prism

## Configuração

| Campo | Valor |
|-------|-------|
| Categoria principal | Saúde e fitness |
| Categoria secundária | Medicina |
| Preço | Gratuito |
| Disponibilidade | Brasil |
| Aparelhos | iPhone; no iPad o app roda em modo de compatibilidade |
| Lançamento | Automático depois da aprovação |
| Login para a revisão | Não precisa |
| Criptografia | Isento (`ITSAppUsesNonExemptEncryption = false`) |
| Privacidade do app | Dados não coletados |
| Classificação etária | 16+ no Brasil: informação médica frequente, tema de saúde, menção leve a álcool; nenhuma violência, conteúdo sexual, aposta ou conteúdo de usuários |

A resposta "Dados não coletados" vale porque o app não envia registros a servidor do Lumen nem usa SDK de análise. O formulário de feedback é externo, opcional e abre no navegador.

## Notas para a revisão

O Lumen não tem conta nem login. Na primeira abertura, Saúde, notificações e calendário podem ser pulados; nome, nascimento, altura, peso, sexo biológico e tom de voz são pedidos no último passo e ficam só no aparelho.

HealthKit: a leitura de sono, batimentos, HRV, passos, exercício, estado emocional, luz do dia, som e remédios serve para comparar recuperação com humor e foco. A escrita grava água, atenção plena e estado emocional. Caminho: Início → avatar → engrenagem → Saúde.

AlarmKit: em Remédios → Novo remédio → Tipo de aviso → Alarme, o lembrete usa o alarme do sistema.

Informação sobre remédios: o app não sugere dose, não diagnostica e não calcula tratamento. Os horários de efeito vêm de bulas e estudos publicados, com a fonte citada no cadastro de cada remédio. Campos sem dado na fonte dizem isso na tela. O aviso de que o app não é dispositivo médico está na primeira tela e em Sobre o Lumen.

## Teste no TestFlight

**O que testar:** cadastro de um remédio do catálogo e de um livre; lembrete no nível Alarme com o app fechado; Desfazer de uma dose; Escolher dos contatos na Pasta clínica; check-in e PDF de 7 dias.

## Envio

A versão 1.0.0 (20) foi enviada para a revisão da Apple em 2026-12-04, com lançamento automático depois da aprovação. A declaração de dispositivo médico regulamentado não foi exigida para a venda só no Brasil; revise-a em Conformidade do app antes de abrir outros países.
