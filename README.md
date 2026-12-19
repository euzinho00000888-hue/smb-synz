# Super Mario Bros SYNZ'Z Remaster

Mod de Super Mario Bros feito em LÖVE2D (11.x), baseado em love-super-mario-bros (Concord ECS).

## Como rodar
- Instale o LÖVE 11.x (love2d.org) e rode `love .` dentro desta pasta, ou arraste a pasta/zip para o love.
- Se tiver o arquivo `.love`, basta abrir com o LÖVE.

## Novidades
- **Menu novo**: Jogar, Mapas Custom, Criar Mapa, Personagens, Opcoes.
- **Seletor de personagens** com previsao animada (pequeno, grande, fogo) e conjuntos de cores (A/D).
- **Importador de personagens** no formato Mari0 (`config.json` + `animations.png` + `biganimations.png`).
  - Arraste um `.zip` ou uma pasta para a janela, ou
  - copie a pasta para `characters/` dentro da pasta de dados do jogo (tecla F na tela de personagens abre a pasta).
  - A arminha de portal e ignorada.
- **Criador de mapas** completo: camadas (fundo, chao, acima, inimigos, itens), lapis, retangulo, balde, pipeta, carimbos, temas (superficie, subterraneo, submerso, castelo), desfazer/refazer, zoom, testar (F5).
- **Gerador de mapas aleatorios**.
- **Opcoes**: gravidade, velocidade, vidas infinitas, FPS, tela cheia (F11), screenshot (F12).

## Celular (touch)
- Em Android/iOS os controles aparecem sozinhos durante o jogo (em PC, aparecem ao tocar na tela).
- Esquerda: setas esquerda/direita e agachar. Direita: A = pular, B = correr + bola de fogo. Topo: pausa.
- Pausado: setas cima/baixo e OK. Nos menus, basta tocar. O editor funciona por toque, mas atalhos de teclado nao.

## Compilar o APK (GitHub Actions)
Faca push deste projeto para um repositorio no GitHub: o workflow `.github/workflows/build.yml` gera o APK
(aba Actions > Artifacts > apk, ou `gh run download`). Criando uma tag `vX.Y` o APK vai para Releases.

## Importar personagem
- Personagens > IMPORTAR PERSONAGEM abre um navegador de pastas: entre em qualquer pasta do aparelho, toque no `.zip`
  (ou na pasta do personagem) e em IMPORTAR. A ultima pasta fica salva.
- No Android o app precisa de "Acesso a todos os arquivos" (Configuracoes > Apps > o jogo > Permissoes).
  O APK gerado pelo build.yml ja declara essa permissao.
- No PC tambem da para arrastar o zip/pasta para a janela.
- config.json com lixo no final (comum em mods do Mari0) e aceito.

## Editor no celular
- Barra de cima: MENU, desfazer (<), refazer (>), ferramentas e TESTAR. Barra de baixo: camadas, PALETA, MOVER (arrastar move o mapa), BORRAR (borracha) e ZOOM.
- Todos os menus tem botao VOLTAR; o botao voltar do Android tambem funciona.
- Opcoes > CONTROLES DE TOQUE: AUTO / SEMPRE / NUNCA.

## Editor - teclas
1-5 camada | Tab paleta | Q lapis | R retangulo | F balde | I pipeta | S carimbo | P ponto inicial
Setas / botao do meio / espaco+arrastar: mover | G grade | V foco | Z zoom
Ctrl+Z / Ctrl+Y desfazer/refazer | Ctrl+S salvar | F5 testar | Esc menu

## Onde ficam os dados
Mapas em `maps/`, personagens importados em `characters/` e `settings.json` na pasta de dados do LÖVE
(Linux: `~/.local/share/love/smb_synz_remaster`, Windows: `%APPDATA%\LOVE\smb_synz_remaster`).

## Limitacoes
- O editor ainda nao coloca canos de warp, plataformas moveis, barras de fogo nem cipos (propriedades vazias).
- Os quadros dos personagens Mari0 sao mapeados por inferencia; se algum quadro parecer errado, confira na tela de personagens.
