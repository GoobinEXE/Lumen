# Briefing de produção: filme de lançamento do Lumen (from Prism)

## 1. O produto

Lumen é um app para iPhone e Android que organiza o dia e o cuidado com a saúde: check-in de humor, foco e energia; remédios com lembrete e janela de efeito; sono lido do app Saúde; tarefas com alarme; o Des-Trava, um assistente de 60 segundos para começar uma tarefa; e a Pasta clínica, que monta o resumo para levar à consulta (PDF ou WhatsApp). Os dados ficam no aparelho: sem conta, sem login, sem nuvem.

Marca-mãe: Prism. O app assina "from Prism".
Disponível na App Store (iPhone) e como APK para Android no site da Prism.

## 2. Objetivo e tom

Filme institucional de lançamento, no padrão dos filmes de apresentação de software das grandes empresas de tecnologia: preciso, com a interface real como protagonista e acabamento premium. O público termina o filme sabendo o que o app faz, que os dados ficam no celular e onde baixar.

**Sem locução.** O filme é só música e texto na tela.

**Trilha escolhida:** "That's What You Get", da banda Paramore, na versão instrumental (referência: https://www.youtube.com/watch?v=EjgbJNdFWW4). É um pop-punk com guitarra e bateria marcadas, então o filme troca a calma por energia controlada: cada corte, entrada de card e frase cai na batida, e a imagem continua limpa e sóbria. O contraste que buscamos é interface serena sobre música com pulso.

## 3. Regra de produção: 100% computação gráfica

Não há filmagem real, atores nem mãos. Todo o material sai do computador:

- render 3D de iPhone e de um Android genérico (sem marca de fabricante visível no Android), em fundo de estúdio virtual;
- interface do Lumen animada a partir das capturas reais listadas na seção 5, recomposta em camadas (cards, botões, gavetas e barra de abas como elementos separados);
- gravação de tela do app rodando no simulador, quando enviarmos;
- motion graphics de tipografia e formas simples.

O toque na tela é representado por um círculo suave que aparece e some no ponto do toque, sem mão.

Toda tela animada precisa existir no app. Recompor, recortar, ampliar e mover elementos é livre; inventar tela, botão ou função não é.

## 4. Formatos e entregas

- Filme principal: entre 90 e 100 s, conforme a edição da música (seção 8), 16:9, 4K (3840×2160), 24 fps.
- Cortes: 30 s em 16:9 e 9:16; 15 s em 9:16 (Reels, TikTok, Shorts).
- Master ProRes 422 HQ, H.264 para web, trilha em stem separado e projeto aberto.

## 5. Onde está o material visual do Lumen

Todos os caminhos são do computador do Marcelo. Em ordem de prioridade:

### 5.1 Interface real do app (referência principal)

| Caminho | O que é | Uso |
|---|---|---|
| `/Users/marcelopessoa/CODES/TDAH/Design/store/app-store/capturas/` | 6 PNG 1320×2868 das telas reais, montadas para a App Store: `01-inicio`, `02-foco`, `03-check-in`, `04-remedios`, `05-linha-do-dia`, `06-consulta` | Fonte principal das telas. Recortar a tela do aparelho e descartar título e fundo da loja |
| `/Users/marcelopessoa/CODES/TDAH/Design/store/app-store/telas/` | As mesmas seis telas usadas na montagem da loja | Camadas de interface para animar |
| `/Users/marcelopessoa/CODES/TDAH/Design/store/app-store/gerar.mjs` | Script que montou as imagens da loja | Mostra como as capturas foram compostas |
| `/Users/marcelopessoa/CODES/TDAH/lib/features/` | Código das telas (Flutter) | Conferir layout, ordem dos cards e textos exatos de cada tela |
| `/Users/marcelopessoa/CODES/TDAH/lib/l10n/app_pt.arb` | Todos os textos do app em português | Copiar texto de botão e título sem reescrever |

### 5.2 Marca do Lumen

| Caminho | O que é |
|---|---|
| `/Users/marcelopessoa/CODES/TDAH/lumen.ai` | Arte-mestre do ícone (Illustrator) |
| `/Users/marcelopessoa/CODES/TDAH/ios/Runner/Lumen.icon/` | Ícone do iOS no Icon Composer, com as camadas em SVG em `Assets/` (para animar o ícone camada por camada) |
| `/Users/marcelopessoa/CODES/SITE PORTIFOLIO/public/lumen/icon-foreground.png` e `icon-foreground-night.png` | Ícone em versão clara e escura |
| `/Users/marcelopessoa/CODES/SITE PORTIFOLIO/public/lumen/banner-2400.webp` | Banner do Lumen no site da Prism |
| `/Users/marcelopessoa/CODES/SITE PORTIFOLIO/public/lumen/app-store-badge-pt.svg` | Selo "Baixar na App Store" em português |
| `/Users/marcelopessoa/CODES/TDAH/Design/store/play_feature_graphic_1024x500.png` | Arte de destaque do Android |

### 5.3 Marca Prism e site

| Caminho | O que é |
|---|---|
| `/Users/marcelopessoa/CODES/SITE PORTIFOLIO/public/assets/brand/manual/prism-dark-room-brand-manual-pt.pdf` | Manual de marca da Prism. As regras de uso do monograma, do símbolo e das cores vêm daqui |
| `/Users/marcelopessoa/CODES/SITE PORTIFOLIO/public/assets/brand/prism-monogram-p.svg` | Monograma "P" da assinatura "from Prism" |
| `/Users/marcelopessoa/CODES/SITE PORTIFOLIO/public/assets/brand/README.md` | Guia dos arquivos de marca |
| `/Users/marcelopessoa/CODES/SITE PORTIFOLIO/src/app/lumen/` | Página do Lumen no site da Prism (layout, tipografia e cores aplicadas) |
| `/Users/marcelopessoa/CODES/TDAH/ios/Runner/Assets.xcassets/PrismSignature.imageset/` | Assinatura "from Prism" como aparece na abertura do app, clara e escura |

### 5.4 Sistema visual e textos de produto

| Caminho | O que é |
|---|---|
| `/Users/marcelopessoa/CODES/TDAH/docs/DESIGN_LIQUID_GLASS.md` | Regras do vidro do iOS 26 e das superfícies sólidas |
| `/Users/marcelopessoa/CODES/TDAH/docs/DD.md` | Documento de produto: nome e comportamento de cada função (§6) e cores (§2 e §10) |
| `/Users/marcelopessoa/CODES/TDAH/Design/store/play_store_description_pt.txt` | Descrição de loja, com o vocabulário aprovado |

### 5.5 Não usar como referência

- `/Users/marcelopessoa/CODES/TDAH/Design/store/screenshots/`: arte conceitual antiga. As telas não correspondem ao app e os textos usam gíria que saiu do produto.
- `/Users/marcelopessoa/CODES/TDAH/Design/Stitch/`: protótipos de 2026. Servem só para clima e proporção, não para desenhar tela.

## 6. Direção visual

- Câmera virtual com movimento definido pela música: no riff e nos versos, dolly e órbita curta; no refrão, cortes secos na caixa da bateria e aproximações rápidas que param no ponto exato (ease-out curto, sem tremor). Profundidade de campo rasa no render.
- Grade de edição: todo corte cai no primeiro tempo de um compasso. Cards e botões entram nos tempos da caixa; o texto na tela entra no primeiro tempo e sai no último tempo do trecho.
- Nenhum efeito de "música agitada" na imagem: sem shake, sem flash branco, sem distorção. A energia vem do corte e da sincronia.
- Fundo das cenas de produto: creme do ícone `#F6F1DE` no claro e carvão `#16161A` no escuro, com luz suave e sombra de contato sob o aparelho.
- Cores: teal `#1FAF8A` (principal e botões), sage `#5F7A6C`, coral `#FF8A5C` só na cena do Des-Trava. Fundo da interface do app: `#F2F5F3` claro e `#141816` escuro. Encerramento em Marfim `#F2ECE1`, com as cores do feixe da Prism conforme o manual.
- No iPhone, a barra de abas e os botões redondos usam o Liquid Glass do iOS 26: luz rasante e reflexo discreto passando pela barra.
- Tipografia na tela: sem serifa do sistema (SF Pro ou equivalente), peso médio, frases curtas em caixa de frase (não Title Case), muito espaço vazio, no máximo uma frase por vez.
- Uma cena mostra o app no modo escuro, para mostrar o tema do sistema.

## 7. Texto na tela

O texto substitui a locução. Regras: português do Brasil, frase completa e curta, vocabulário profissional, sem gíria ("pra", "tá", "bora", "a gente" ficam de fora). Sem frase de autoajuda, sem promessa de cura, sem culpa. O filme não cita TDAH nem outro diagnóstico pelo nome: fala de rotina, foco, remédio e consulta. Cada frase fica pelo menos 2,5 s na tela.

## 8. Música e grade de edição

**Arquivo da música.** Baixe a versão instrumental neste link e use como trilha de trabalho: https://www.youtube.com/watch?v=EjgbJNdFWW4 ("That's What You Get", Paramore, Official Instrumental). Não use a versão com voz.

**Licença.** A música é de catálogo comercial (Paramore). O arquivo baixado serve para a edição e a aprovação interna. Antes de publicar qualquer versão, a produção precisa da licença de sincronização (editora) e da licença do fonograma (gravadora), cobrindo internet, redes sociais e o período de veiculação. Sem as duas licenças, o filme não sai do estúdio. Se a licença não for possível, avise antes de fechar a edição: a grade abaixo funciona com qualquer faixa de andamento parecido.

**Andamento.** A faixa fica por volta de 130 BPM, o que dá cerca de 1,85 s por compasso. Meça o andamento exato no arquivo baixado, marque a grade de compassos na timeline e ajuste os tempos deste roteiro a ela. Os tempos em segundos abaixo são aproximados; o que vale é a contagem de compassos.

**Edição da música para o filme (cerca de 52 compassos, de 90 a 100 s):** introdução com o riff de guitarra (8 compassos), primeiro verso (16 compassos), pré-refrão (8 compassos), refrão (16 compassos) e o acorde final cortado no tempo forte, deixando a nota soar (4 compassos). Junte as partes em cortes de compasso inteiro, sem fade no meio de frase musical.

## 9. Roteiro do filme

**Introdução, riff (8 compassos, ~00:00–00:15)**

- Compassos 1–4: tela escura. A cada ataque do riff, uma camada do ícone do Lumen entra em 3D (usar os SVG de `Lumen.icon/Assets/`). No compasso 4 o ícone está completo.
Texto: `Lumen`
- Compassos 5–8: o ícone recua e vira a tela inicial de um iPhone, que acende na aba Início (`01-inicio`). Os cards entram um por tempo de caixa, de cima para baixo.
Texto: `Seu dia inteiro à vista.`

**Primeiro verso (16 compassos, ~00:15–00:45)**

- Compassos 1–8, Check-in: aba Dia, aproximação na linha "Como você está agora?". Toque numa carinha no primeiro tempo do compasso 3; a gaveta do Check-in sobe (`03-check-in`). Toque em "Salvar check-in" no compasso 7; o card aparece na linha do dia.
Texto: `Check-in em segundos.`
- Compassos 9–16, Foco do dia e tarefas: uma tarefa recebe a âncora e vira o Foco do dia (`02-foco`). No compasso 13, corte para um alarme de tarefa chegando numa tela bloqueada renderizada.
Texto: `Uma tarefa de cada vez.`

**Pré-refrão (8 compassos, ~00:45–01:00): Des-Trava**

A música cresce e a imagem acompanha. A luz do estúdio virtual baixa e entra o acento coral. Gaveta do Des-Trava com os três micro-passos, um por compasso (compassos 1–3). Do compasso 4 ao 8, o timer de 60 segundos fecha o anel em velocidade acelerada, sincronizado com a subida da música, e **chega a zero exatamente no primeiro tempo do refrão**. Esse é o ponto principal do filme.
Texto (compassos 1–4): `Travou?`
Texto (compassos 5–8): `Um minuto para começar.`

**Refrão (16 compassos, ~01:00–01:30)**

Luz volta ao normal, cortes mais curtos, uma cena a cada 4 compassos.

- Compassos 1–4, Remédios: aba Remédios (`04-remedios`). Toque em Tomar no primeiro tempo; a linha da janela de efeito se desenha até o ponto de agora. No compasso 3, alarme em tela cheia com "Vou tomar".
Texto: `O lembrete chega mesmo com o app fechado.`
Atenção: nome de remédio fictício e genérico na tela (ex.: "Remédio da manhã · 1 cápsula"). As capturas mostram nome real; trocar na animação. Nenhuma marca comercial de medicamento aparece.
- Compassos 5–8, Sono e linha do dia: barra dos estágios de sono preenchendo da esquerda para a direita em 2 compassos; depois a Linha do dia (`05-linha-do-dia`) com um evento por tempo de caixa. Esta cena roda no modo escuro.
Texto: `Seu sono ao lado do seu dia.`
- Compassos 9–12, Pasta clínica: aba Pasta clínica (`06-consulta`), interruptor "Ocultar notas íntimas" ligado, toque em PDF. A primeira página do relatório se desdobra para fora do iPhone e flutua ao lado dele.
Texto: `O resumo para levar à consulta.`
- Compassos 13–16, Privacidade: iPhone e Android lado a lado, mesma tela, girando juntos. Um cadeado em linha fina aparece entre eles no compasso 15 (único ícone do filme fora da interface).
Texto: `Sem conta. Sem login. Seus dados ficam no seu celular.`

**Final (4 compassos, ~01:30–01:37): encerramento**

Corte seco para o fundo Marfim `#F2ECE1` no acorde final. Ícone do Lumen ao centro; abaixo, "from Prism" com o monograma P, aplicado conforme o manual. Selos "Baixar na App Store" e "Android no site da Prism" entram enquanto a nota soa. A imagem fica parada até o som acabar.
Texto: `Disponível agora.`

## 10. Cortes curtos

- **30 s:** pré-refrão completo (Des-Trava) e refrão completo, com o encerramento sobre o último compasso do refrão. Começa no compasso 1 do pré-refrão com o ícone já montado por 1 compasso.
- **15 s (9:16):** 8 compassos do refrão: Des-Trava chegando a zero (2 compassos), Remédios (2), Pasta clínica (2) e encerramento (2). A interface ocupa a altura inteira; o texto fica no terço superior, fora da área dos botões das redes sociais.

## 11. Mixagem e efeitos sonoros

A música é a única trilha. Efeitos sonoros de interface (toque, gaveta, alarme) só onde a música deixa espaço, sempre no tempo, em volume baixo; no refrão, nenhum efeito. Nada de vibração ou alarme cobrindo o riff. Mix final em −14 LUFS para web, com o acorde final sem corte brusco.

## 12. O que não pode aparecer

- Promessa médica, diagnóstico, cura ou tratamento. O Lumen não é dispositivo médico.
- Nome ou marca de medicamento real, ou dose apresentada como recomendação.
- Dados pessoais reais: usar o nome fictício "Alex", que já está nas capturas, e telefones fictícios.
- Frases como "seu ritmo é seguro e acolhedor", "transforme sua vida", "o futuro do bem-estar".
- Sequência de dias, medalha ou pontuação que pareça cobrança.
- Pessoas, mãos, rostos ou cenas filmadas.
- Logos, trilhas ou cenas copiadas de filmes de outras empresas. A referência é de linguagem, não de identidade.
- Emojis decorativos e transições chamativas (glitch, zoom com borrão exagerado).
