# Prompt para o agente do site Prism: área de download do Lumen para Android

Copie tudo abaixo da linha e envie ao agente do repositório `prism-site` (pasta `SITE PORTIFOLIO`).

---

## Tarefa

Crie no site do Prism uma página escondida para baixar o **Lumen para Android** (APK fora da Play Store), com tutorial de instalação por fabricante, instruções de atualização e um arquivo `latest.json` que o próprio app vai ler para avisar quando sair versão nova.

Antes de escrever código, leia o `AGENTS.md` deste repositório e o guia do Next em `node_modules/next/dist/docs/`, porque esta versão do Next tem mudanças de API. Siga as regras de marca de lá (`npm run lint:brand`).

## Contexto do produto

O Lumen é o app principal do Prism: um companion de rotina que registra humor, foco, remédios, sono e tarefas, e gera um resumo para levar à consulta. Funciona offline e guarda tudo só no aparelho, sem conta e sem nuvem.

- iPhone: já está na App Store.
- Android: por enquanto sai como APK por esta página. A Play Store vem depois.
- Package Android: `dev.prism.lumen`. Android mínimo: 8.0 (API 26).
- Versão atual: `1.0.0 (20)`. A próxima será `1.0.1`.
- Decisão de produto de 2026-12-06: **a página não cita TDAH em lugar nenhum.** O Lumen continua servindo a quem é neurodivergente, mas a comunicação pública fala de rotina, foco, humor e remédios. Pode dizer "pessoas neurodivergentes" uma vez, se fizer sentido; não liste condições.

## Rota, visibilidade e idioma

- Rota: `/lumen/android`. Página única, com âncoras (`#instalar`, `#atualizar`, `#problemas`, `#verificar`).
- **Escondida:** fora do `Header`, do `Footer`, da `/work`, do `siteRoutes` e do `sitemap.ts`. Metadata com `robots: { index: false, follow: false }`. Não bloqueie no `robots.ts`: o robô precisa ler a página para respeitar o `noindex`.
- Idioma: o público é brasileiro, então o texto padrão é **pt-BR**, com inglês pelo `LocaleSwitcher` e pelas mensagens em `src/lib/i18n/messages.ts`, como o resto do site. Se o locale resolvido do visitante for `en`, mostre em inglês.
- O site é export estático no GitHub Pages com `basePath` (`PAGES_BASE_PATH` / `NEXT_PUBLIC_BASE_PATH`). Todo link para arquivo em `public/` precisa respeitar o `basePath`.

## Fonte única da versão: `public/lumen/latest.json`

Este arquivo é um **contrato com o app**: o Lumen no Android vai buscá-lo uma vez por dia e comparar o `build` com o instalado. Não mude nomes nem tipos de campo sem combinar com o repositório do app.

```json
{
  "schema": 1,
  "app": "dev.prism.lumen",
  "version": "1.0.1",
  "build": 21,
  "releasedAt": "2026-12-10",
  "minAndroid": "8.0",
  "minSdk": 26,
  "minSupportedBuild": 20,
  "apkUrl": "https://github.com/GoobinEXE/lumen-android/releases/download/v1.0.1/lumen-1.0.1-21.apk",
  "sizeBytes": 0,
  "sha256": "",
  "pageUrl": "https://<domínio-do-site>/lumen/android",
  "notes": {
    "pt": ["Item da nota de versão em pt-BR"],
    "en": ["Release note item in English"]
  }
}
```

Regras do contrato:

- `build` é inteiro e só cresce. É o que o app compara.
- `minSupportedBuild`: abaixo dele o app trata a atualização como necessária, não só disponível.
- `pageUrl` é a URL pública final desta página, com domínio e `basePath`. Me diga qual ficou, porque ela vai fixa no app.
- A página lê o JSON **no build** (import estático), não por `fetch` no navegador. Assim versão, tamanho e notas saem no HTML e funcionam sem JavaScript.
- Enquanto não houver APK publicado, use valores de exemplo e mostre o botão desativado com o texto "Em breve". Não aponte link quebrado.

**Onde fica o APK:** nos GitHub Releases de um repositório público separado (sugestão: `GoobinEXE/lumen-android`, que o Marcelo cria). O repositório do app é privado, e o `public/` do Pages não deve guardar binário de 60 a 100 MB a cada versão. Nunca coloque o `.apk` dentro deste repositório.

**Script de publicação:** crie `scripts/lumen-release.mjs`, sem dependência nova. Ele recebe o caminho do APK, a versão e o build; calcula `sizeBytes` e `sha256` com `node:crypto`; atualiza o `latest.json`; e imprime o comando `gh release create` para o Marcelo rodar (o script não publica nada sozinho). Adicione `npm run lumen:release` no `package.json`.

## Direção visual: Prism por fora, Lumen por dentro

A página é uma ponte entre as duas marcas. A moldura (cabeçalho, rodapé, tipografia de títulos e rótulos) é Prism. O conteúdo de produto (cards, botão de baixar, passos do tutorial) fala a língua visual do Lumen.

**Ideia central, a "refração":** o nome Lumen vem de luz. No topo, o feixe espectral do Prism atravessa o prisma e sai do outro lado como a luz teal do Lumen. Da metade do hero para baixo, a página já é Lumen: fundo sólido sage-stone, cards claros e cantos orgânicos. Faça a transição com o que o site já tem (`HeroPrism`, GSAP/ScrollTrigger, `docs/motion-stack.md`), de forma contida. Com `prefers-reduced-motion`, a transição vira estado final estático.

**Do Prism (já está no site):**

- Geist nos títulos, em caixa-alta com `--title-tracking`; JetBrains Mono 11px caixa-alta para rótulos, tags e códigos (`.label-caps`, `.tag`, `.catalog-code`). A versão, o tamanho do arquivo e o SHA-256 ficam em JetBrains Mono.
- Espectro do feixe, conforme o manual da marca: `#01ABE8`, `#AEB932`, `#F4E412`, `#E97635`, `#DA0082`. Use só no feixe do hero e num detalhe fino (uma linha de 1–2 px). Nada de gradiente arco-íris em card ou botão.
- Assinatura "from Prism" perto do ícone do app, no padrão do manual.

**Do Lumen (copie estes tokens, que são os do app):**

| Token | Claro | Escuro |
|---|---|---|
| Primária / CTA | `#1FAF8A` | `#3DDC97` no texto e realce |
| Primária suave | `#E3F4EE` | teal com baixa opacidade sobre o card |
| Acento sage | `#5F7A6C` | o mesmo |
| Acento suave | `#E8EEEA` | — |
| Fundo | `#F2F5F3` (sage-stone) | `#141816` (carvão) |
| Card | `#FFFFFF`, borda `#D8E0DA` | `#1C211E`, borda branca a 8% |
| Aviso | `#D97706` sobre `#FFF4E5` | o mesmo tom, mais escuro |

- Raios: card 24px, campo e aba 18px, painel grande 36px.
- Direção "Organic Biophilic": cantos orgânicos, muito respiro, fundo **sólido**, sem orbes, auras, blur decorativo ou ruído. O vidro fica para a moldura Prism; os cards do Lumen são sólidos.
- O botão principal "Baixar o APK" é teal `#1FAF8A` com texto carvão `#141816` em negrito (contraste perto de 6:1), grande (altura mínima de 56px no celular) e o único teal preenchido da tela. Texto branco sobre `#1FAF8A` fica em 2,8:1 e reprova.
- Coral (`#FF8A5C`) é a cor de uma função do app (Des-Trava). Não use aqui.
- Tema claro e escuro seguindo o `ThemeSync` do site.

**Assets:**

- Ícone do app: copie de `/Users/marcelopessoa/CODES/TDAH/android/app/src/main/res/mipmap-xxxhdpi/` (adaptive icon: fundo `#F6F1DE` no claro e `#16161A` no escuro). Se precisar de vetor, a arte-fonte é `lumen.ai` no repositório do app; peça ao Marcelo.
- Prints do app: deixe espaços em moldura de celular, com proporção 9:19,5, e um `README` em `public/lumen/` listando quais prints faltam (Início, Dia, Remédios, Pasta clínica). Não invente telas nem gere mockup falso do app.
- Prints do tutorial: cada passo tem um espaço opcional de imagem. Sem imagem, o passo aparece só em texto, sem buraco no layout. O Marcelo vai tirar os prints nos aparelhos que tiver.

## Estrutura da página

1. **Hero.** Ícone, "Lumen para Android", uma frase sobre o app (rotina, humor, remédios e um resumo para a consulta, tudo só no celular), selo com a versão e a data vindas do JSON, botão "Baixar o APK" com o tamanho em MB, e abaixo um link discreto "Tem iPhone? Baixe na App Store" (deixe a URL numa constante, o Marcelo preenche).
2. **Antes de baixar.** Três cartões curtos: (a) seus dados ficam só no celular e o Lumen não pede conta; (b) para atualizar, instale a versão nova por cima, **sem desinstalar**, porque desinstalar apaga os dados; (c) precisa de Android 8.0 ou mais novo.
3. **Como instalar** (`#instalar`). Abas por fabricante, com detecção automática (detalhe abaixo). Passos numerados, um verbo por passo, com o texto exato do botão que a pessoa vai ver entre aspas.
4. **Como atualizar** (`#atualizar`). O app avisa quando sair versão nova e abre esta página. Baixe e instale por cima. Se aparecer "conflito com um pacote existente", veja Problemas.
5. **Problemas comuns** (`#problemas`). Acordeão com `details`/`summary` nativos.
6. **Verificar o arquivo** (`#verificar`). SHA-256 completo com o componente `CopyTerminal` que já existe, e o comando para conferir: `sha256sum lumen-*.apk` (Linux/macOS: `shasum -a 256`).
7. **Novidades desta versão.** Lista vinda de `notes` do JSON, no idioma ativo.
8. **Rodapé da página.** "Lumen é um app do Prism", link para a política de privacidade do Lumen (constante para o Marcelo preencher) e o aviso: o Lumen não é dispositivo médico.

### Detecção do aparelho

- Use `navigator.userAgentData?.getHighEntropyValues(['model', 'platform'])` quando existir; senão, o `userAgent`.
- Mapeamento: modelo começando com `SM-` → Samsung; contendo `Pixel` → Google; contendo `moto` → Motorola; contendo `Redmi`, `POCO`, `Mi ` ou `Xiaomi` → Xiaomi. Sem certeza, abra a aba "Todos os Android".
- A aba detectada ganha o rótulo "Parece ser o seu", e a pessoa troca à vontade.
- Visitante no computador: mostre um QR code desta página no lugar do botão, com o texto "Aponte a câmera do celular Android". Gere o SVG do QR no build. Se isso exigir dependência nova, **pergunte ao Marcelo antes** de instalar.
- iPhone visitando: troque o hero por um cartão que leva à App Store.
- A detecção roda só no cliente e só escolhe a aba. Sem JavaScript, todas as abas aparecem empilhadas.

### Conteúdo do tutorial

Escreva os passos a partir desta base. Os rótulos mudam entre versões do Android e de cada fabricante, então cite o botão como ele costuma aparecer e acrescente "ou parecido".

**Todos os Android (Chrome)**

1. Toque em "Baixar o APK". O Chrome pode avisar que o arquivo pode ser perigoso: toque em "Baixar mesmo assim". O aviso aparece para todo APK baixado fora da loja.
2. Abra o arquivo pela notificação de download ou pelo app Arquivos, na pasta Downloads.
3. Se o Android disser que não pode instalar apps dessa origem, toque em "Configurações", ligue "Permitir desta fonte" e volte.
4. Toque em "Instalar".
5. Se o Play Protect mostrar "App desconhecido" ou "Instalação bloqueada", toque em "Mais detalhes" e depois em "Instalar mesmo assim". O aviso existe porque o app não veio da Play Store; o arquivo é o mesmo do SHA-256 publicado aqui.
6. Depois de instalar, dá para desligar de novo o "Permitir desta fonte" do Chrome.

**Samsung (One UI)**

- Alguns Galaxy vêm com o **Bloqueador automático** ligado, e ele impede qualquer instalação por fora da loja. Caminho: Configurações › Segurança e privacidade › Bloqueador automático. Desligue, instale o Lumen e ligue de novo se quiser.
- O arquivo baixado fica em Meus arquivos › Downloads.
- O resto segue o fluxo de todos os Android.

**Xiaomi, Redmi e POCO (HyperOS e MIUI)**

- O sistema roda uma verificação de segurança própria antes de instalar e pode mostrar uma contagem regressiva antes de liberar "Continuar" ou "Instalar mesmo assim". Espere a contagem e confirme.
- Em alguns aparelhos o sistema pede login na conta Xiaomi para liberar instalação de fonte desconhecida, ou exige desligar o "Modo de segurança" nas configurações de privacidade. Explique isso sem orientar a pessoa a desativar outras proteções.
- O arquivo fica no app Gerenciador de arquivos › Downloads.

**Motorola, Google Pixel e outros**

- Seguem o fluxo de todos os Android, sem passo extra.

### Problemas comuns

- **"App não instalado" ou "conflito com um pacote existente":** já existe um Lumen assinado de outra forma, por exemplo um que veio da Play Store. Para trocar, a pessoa precisa desinstalar o outro antes, e isso apaga os dados. Antes de desinstalar: no Lumen, Ajustes › exportar dados.
- **O download saiu como `.bin` ou sem extensão:** baixe de novo pelo Chrome, não pelo navegador interno de outro app (Instagram, WhatsApp).
- **O Play Protect removeu o app depois:** reinstale pelo fluxo acima e, no aviso, escolha manter o app.
- **Android abaixo do 8.0:** o Lumen não roda nesse aparelho.
- **Não aparece o botão de instalar:** verifique o Bloqueador automático (Samsung) ou o Modo de segurança (Xiaomi).

## Texto e tom

- pt-BR em caixa de frase, salvo os títulos de seção, que seguem a regra de caixa-alta do Prism.
- Tom do Lumen: casual, direto, de par para par. Diga o que fazer. Exemplos do registro certo: "Baixe por cima, sem desinstalar." / "Esse aviso aparece pra todo app de fora da loja."
- Proibido: frase de culpa, sermão, clichê de autoajuda, texto com cara de IA ("seu ritmo é seguro e acolhedor", "embarque nessa jornada", "desbloqueie seu potencial"), promessa de segurança absoluta e qualquer menção a TDAH.
- Explique os avisos do sistema com honestidade: eles existem porque o app não veio da loja. Não chame o aviso de bobagem e não ensine a desligar proteção além do necessário para instalar.

## Acessibilidade

- Abas com `role="tablist"`, `tab` e `tabpanel`, setas do teclado e foco visível.
- Contraste AA em claro e escuro. Sobre `#1FAF8A`, use texto carvão. Teal como cor de texto sobre fundo claro sai em `#2E856E` (4,5:1 só em negrito ou tamanho grande); para link pequeno, prefira o sage `#5F7A6C` sublinhado ou o texto padrão.
- Alvos de toque de 44px ou mais. Página legível com zoom de 200% e em 360px de largura.
- `prefers-reduced-motion` desliga o feixe animado.
- Prints com `alt` descrevendo o que a pessoa precisa tocar.

## Fora do escopo

- O aviso de atualização dentro do app (fica no repositório do app e só consome o `latest.json`).
- Link para a Play Store.
- Evento novo de analytics nesta página. Se quiser medir downloads, pergunte ao Marcelo antes.

## Critério de pronto

- `npm run build` gera a página no export estático com e sem `PAGES_BASE_PATH`.
- `npm run lint` e `npm run lint:brand` sem erro.
- A página não aparece no sitemap, no menu nem na `/work`, e tem `noindex`.
- Trocar `version`, `build`, `notes` ou `apkUrl` no `latest.json` e rodar o build muda a página sem mexer em componente.
- Sem JavaScript: hero, botão, todas as abas do tutorial e FAQ legíveis.
- Testado em 360px, 768px e desktop, claro e escuro.
- Relatório final com: URL pública da página e do `latest.json`, arquivos criados, prints que faltam e qualquer decisão que você tomou sem perguntar.
