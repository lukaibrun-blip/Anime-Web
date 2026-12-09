# Registro de alterações — Anime Web

Todas as mudanças do app, da mais recente para a mais antiga. As notas de cada
release do GitHub (aba **Releases**) são geradas a partir deste arquivo.

## v1.4 — 09/12/2026

- **Addons do Stremio:** nova tela em **Mais → Addons**. Cole o endereço do
  `manifest.json` de um addon e o app lê o manifest, lista os catálogos, abre os
  metadados, os episódios e as fontes daquele addon.
- **Player nativo** (AVPlayer) para fontes com link direto HTTP/HLS, com
  Picture-in-Picture. É o mesmo motor de vídeo do iOS, então MP4 e HLS tocam;
  MKV costuma não tocar.
- Fontes por **torrent** (`infoHash`), NZB e conteúdo com DRM **não são
  suportadas**: o app mostra o motivo em vez de tentar.
- Addons salvos no aparelho, com remoção por deslize.

## v1.1 — 09/12/2026

- **Pop-ups mais rigorosos:** só o próprio site (ou um site cadastrado em
  Ajustes → Sites) pode abrir uma aba. Qualquer outro endereço — anúncio,
  aposta, loja — é fechado na hora e nem aparece; a contagem fica no menu Mais.
- **Releases numerados:** o workflow numera sozinho (v1.1, v1.2 … v1.9, depois
  v2.0), e a versão também é gravada dentro do app (**Ajustes → Sobre**).
- **Ícone novo:** janela de navegador com um play dentro.
- As notas de cada release passam a ser geradas a partir deste registro.

## v1.0-b9 — 06/12/2026

- Bloqueio reforçado com as redes de anúncio usadas pelos sites brasileiros
  (profitableratecpm, highperformanceformat, pemsrv, adnium, trafficstars,
  adform, smartadserver, pubmatic, openx, teads) e os pixels do TikTok
  (`analytics.tiktok.com`, `business-api.tiktok.com`, `ads.tiktok.com`).
- Nova regra que bloqueia imagens com tamanho de banner (300x250, 728x90,
  320x50…), o formato em que boa parte do criativo de afiliado é servido.
- Janelas de anúncio e loja (`bet-`, `77mg-`, `tiktok-`, `shopee-`) passam a ser
  reconhecidas e descartadas.

## v1.0-b8 — 06/12/2026

- Janelas de aposta e promoção (`bet-`, `77mg-` e afins) são descartadas em vez
  de abrir uma aba cobrindo o episódio — foi o que apareceu no print do
  "1 DEPÓSITO 2 BÔNUS".
- Abas de anúncio que já estivessem salvas na sessão não voltam mais, e o
  histórico passa a ignorar essas páginas.

## v1.0-b7 — 03/12/2026

- Cada build passa a ser publicado também como **Release do GitHub**, com o IPA
  anexado (além do artifact da aba Actions).

## v1.0 — 27/11/2026

Primeira entrega completa do app e os ajustes que a seguiram.

- **Navegador mínimo em PT-BR:** WKWebView com Voltar, Recarregar, Início e
  Abrir no Safari; cookies e sessão preservados; vídeo em tela cheia; barra de
  progresso e estado de erro com "Tentar novamente".
- **Bloqueio em melhor esforço:** regras locais `WKContentRuleList` para
  domínios de anúncio e espaços publicitários, barreira contra pop-ups e
  redirecionamentos publicitários, com contador no menu Mais.
- **Vários sites:** escolha do site ao criar uma nova aba, lista editável em
  Ajustes → Sites (adicionar, remover, restaurar), favoritos, ordenação e
  bloqueio por site.
- **Abas:** várias abas com gerenciador, fechar, fechar outras, renomear,
  duplicar, reordenar e sessão salva entre aberturas.
- **Histórico:** por site, com filtro, exclusão individual ou geral, definição
  de página inicial e retomada do vídeo no mesmo minuto quando o player permite.
- **Player:** Picture-in-Picture ao sair do app ou trocar de aba, tela ligada
  durante a reprodução e zoom por pinça.
- **Extras:** agente de usuário (iOS/Desktop), confirmação de links externos,
  compartilhar e copiar link, buscar na página, atalhos de teclado no iPad,
  indicador de conexão com opção de recarregar ao reconectar, voltar ao topo e
  tela Sobre.

### Ajustes seguintes (ainda na linha v1.0)

- correção do áudio/imagem travando no AnimeFire (mensagens do player reduzidas
  de muitas por segundo para uma a cada poucos segundos, escrita em disco
  agrupada e re-render da tela eliminada durante a rolagem);
- recuperação automática quando o iOS encerra o processo do WebView por memória
  (a página recarrega em vez de ficar congelada);
- pop-ups do próprio site abrem como aba, para os episódios funcionarem;
- histórico e abas salvos no aparelho, sobrevivendo ao fechamento do app;
- sites atualizados (AnimeFire novo endereço, Crunchyroll no lugar do
  BetterAnime) e categoria separada de **Filmes**.

---

Limitações que valem para todas as versões: o app é apenas um navegador — o
conteúdo vem dos sites e dos players de terceiros — e o bloqueio de anúncios é
em melhor esforço, sem promessa de 100% sem anúncios.