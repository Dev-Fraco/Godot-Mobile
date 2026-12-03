# Créditos – física da arma e do personagem

A física da arma na mão (`scripts/arma_mola.gd`, aplicada em `scripts/anim_character.gd`) segue padrões de projetos open source. Eles foram lidos como referência: **nenhum trecho foi copiado**; o código do projeto foi escrito do zero.

| Projeto | Autor | Licença | Para que serviu |
|---|---|---|---|
| GodotProceduralRecoil | AceSpectre | MIT | padrão de coice: um impulso que a mola devolve à posição de repouso |
| Godot-simple-FPS-weapon-system | Jeh3no | MIT | padrão de arma que atrasa e balança com o movimento do corpo |
| wigglebone | Simon Schoenenberger (detomon) | MIT | balanço de osso por mola; **não integrado** (depende de SkeletonModifier3D, que não persiste a pose neste projeto) |
| FBIKM | Nino Čandrlić (R3X-G1L6AME5H) | MIT | IK de braço (FABRIK); **não integrado** ainda (pegada da mão esquerda pendente) |

Licença MIT: o aviso de copyright acima é mantido. Os repositórios de referência ficam fora do projeto; nada deles foi adicionado como addon.
