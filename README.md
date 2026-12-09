# Anime Web

Aplicativo iOS em Swift/SwiftUI que é **apenas um navegador** para sites de anime, incluindo [https://animesonlinecc.to](https://animesonlinecc.to). Ele abre os sites diretamente em um `WKWebView`, com uma barra de ferramentas mínima em português do Brasil: **Voltar**, **Recarregar**, **Início** e o menu **Mais**.

Este projeto **não** copia catálogo, não raspa sites, não extrai URLs de vídeo, não burla DRM e não hospeda conteúdo. Todo o conteúdo exibido vem dos próprios sites e de seus players de terceiros.

## Vários sites

- Ao tocar em **Nova aba** (no menu **Mais** ou no gerenciador de abas), escolha qual site abrir nessa aba.
- Cada aba mantém seu próprio site e estado, e pode ser fechada pelo gerenciador.
- Em **Ajustes → Sites**, adicione sites próprios, remova os que não quiser ou restaure a lista padrão.
- A lista é salva apenas no dispositivo. Qualidade, dublagem e disponibilidade dependem de cada site.
- **Animes**: Animes Online CC, AnimeFire e Crunchyroll. **Filmes**: Pluto TV, Só Filmes Dublados (canal do YouTube) e Crunchyroll. Crunchyroll exige assinatura para assistir; os demais são gratuitos, mas podem ter anúncios ou exigir login para recursos extras.

## Sessão salva

- As abas, a aba ativa e o histórico são salvos no dispositivo e restaurados quando você reabre o app. As páginas são recarregadas ao abrir — vídeos não continuam tocando em segundo plano.

## Histórico e abas

- O histórico pode ser filtrado por site; deslize uma entrada para apagá-la ou use **Apagar histórico** para limpar tudo (ou só o site selecionado).
- As abas podem ser renomeadas e fechadas pelo gerenciador (além do botão **Fechar outras**).
- Ao reabrir uma página do histórico, o app tenta retomar o vídeo no minuto em que você parou. Isso depende do player de terceiros expor a posição; se o site recarregar o vídeo do início, o app não consegue forçar a retomada.

## Como o app funciona

- Abre `https://animesonlinecc.to` como página inicial.
- Mantém cookies e sessão entre aberturas usando o armazenamento padrão do `WKWebView`.
- Permite navegação, iframes/embeds dos players e reprodução de vídeo em tela cheia.
- Bloqueia, em melhor esforço, pop-ups, janelas `window.open`/`target="_blank"` e alguns redirecionamentos publicitários, além de aplicar regras locais `WKContentRuleList` para domínios de anúncios e seletores de espaços publicitários.
- Janelas abertas pelo **próprio site** (o player do episódio) ou por um site cadastrado em **Ajustes → Sites** abrem em uma aba. Qualquer outro endereço é fechado na hora, sem virar aba: anúncio, aposta, loja ou desconhecido. Tudo em melhor esforço, e só com o bloqueio de anúncios ligado (por site, em **Ajustes → Sites**).

## Como gerar o IPA no GitHub

O repositório tem um workflow em `.github/workflows/build.yml` que compila o app sem assinatura, publica o IPA como artifact e cria um **Release** com o IPA anexado. Ele roda automaticamente a cada `push` e também pode ser disparado manualmente:

1. No GitHub, abra a aba **Actions** do repositório.
2. Selecione o workflow **Build IPA** na lista à esquerda.
3. Clique em **Run workflow** e escolha o branch.
4. Opcionalmente preencha:
   - **version**: força a versão do release (ex.: `2.0`). Vazio gera a próxima automaticamente.
   - **source_ref**: commit, tag ou branch a compilar (ex.: `a527420`). Serve para **republicar uma versão antiga** como release.
5. Confirme em **Run workflow**.

O runner usa macOS com Xcode 27 e não precisa de certificado: o IPA sai sem assinatura.

## Numeração das versões

O workflow numera os releases sozinho: a primeira entrega foi **v1.0** e cada build publicado sobe um nível — **v1.1**, **v1.2**, e assim por diante; depois de **v1.9** vem **v2.0**. Para pular direto para uma versão específica, rode o workflow com o campo **version** preenchido.

A versão também é gravada dentro do app, então **Ajustes → Sobre** mostra a mesma versão do release instalado.

## Como baixar o IPA

Cada build vira um release próprio, com a versão no nome:

1. No repositório, abra a aba **Releases** (ou **Código → Releases**, no menu da direita).
2. Escolha a versão desejada (v1.1, v1.2, … v2.0).
3. Baixe o arquivo `AnimeWeb-<versão>.ipa` em **Assets**.

Se preferir pelo run: aba **Actions** → o run → **Artifacts** → **AnimeWeb-adhoc** (um `.zip` com o IPA dentro, disponível por 30 dias).

O IPA é gerado sem assinatura de distribuição: ele precisa receber uma assinatura válida no iPhone antes de ser instalado.

## Como instalar por sideload

Use uma ferramenta de sideload com uma conta Apple ID, por exemplo **AltStore** ou **Sideloadly**:

1. Instale a ferramenta no computador conforme as instruções oficiais dela e entre com seu Apple ID.
2. Conecte o iPhone ao computador e confie neste dispositivo quando solicitado.
3. Selecione o arquivo `AnimeWeb-<versão>.ipa` na ferramenta.
4. Assine o app com seu Apple ID e instale no dispositivo.
5. No iPhone, abra o app. Se a assinatura for de developimento gratuito, ela expira após cerca de 7 dias e precisa ser renovada pela ferramenta.

A disponibilidade do app também depende do seu Apple ID e das regras da Apple para sideload; este projeto não fornece certificados nem assinatura corporativa.

## Limitações

- O site `animesonlinecc.to` e seus players de terceiros podem mudar, ficar indisponíveis ou parar de funcionar a qualquer momento. O app apenas abre o que o site serve.
- O bloqueio de anúncios é **em melhor esforço**, feito com regras locais e uma barreira contra pop-ups. Ele não é garantido: anúncios dentro de players de terceiros podem continuar aparecendo, e novos formatos podem não ser bloqueados. **Não se promete 100% sem anúncios.**
- Redirecionamentos publicitários são cancelados apenas quando reconhecidos pelas regras locais; outros podem escapar.
- Como o app é um navegador, o conteúdo, a estabilidade e a reprodução dependem do site e dos embeds externos, não deste repositório.
