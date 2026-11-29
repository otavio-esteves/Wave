# Arte e áudio da Rua das Jabuticabeiras

## Rua

A geometria da pista, dos edifícios, das calçadas e da vegetação é criada pelos geradores do projeto em `scripts/tools/build_jabuticabeiras*.gd`. O arquivo de proveniência reúne as texturas originais geradas por imagem, os nomes dos arquivos e os prompts usados para o céu, os revestimentos, os interiores das lojas e as plantas. Os letreiros da padaria, da oficina, da loja de ferragens e do armazém compartilham um atlas de pintura. As janelas usam outro atlas, com quatro cômodos vistos da rua. [Texturas da rua](../assets/textures/jabuticabeiras/provenance.json)

## Gol 1000

A carroceria, o volante, os bancos e as rodas são modelados no gerador do projeto. Os bancos usam uma amostra original de jacquard mesclado com pequenos fios em azul, ocre e bordô. O courvin reveste as abas inferiores e as costas. O tapete tem uma amostra própria com canais, apoio para o calcanhar e relevo. O sentido do tecido acompanha o corte de cada peça do estofamento. O vinil, a borracha e as lentes partem de amostras de material. O gerador lança raios de cada vértice da cabine para medir a sombra de contato, a fração de luz que entra pelos vidros e a direção predominante dessa luz. O segundo canal UV guarda a direção de entrada da luz, e um atributo adicional guarda a cor refletida uma vez pelas superfícies internas. No perfil de qualidade, um mapa de profundidade local inclui o volante em movimento na sombra da cabine. [Texturas e preparação dos materiais](../assets/textures/hatch_1000/provenance.json)

| Alteração de autoria | Como atualizar |
| --- | --- |
| Mostradores, inscrições do console, gravação dos vidros laterais, placa e laterais dos pneus | `python3 scripts/tools/build_hatch_prints.py` com Pycairo |
| Relevo e rugosidade dos revestimentos e do tapete | `python3 scripts/tools/build_hatch_relief.py` com PyGObject e GdkPixbuf |
| Reflexo do painel no para-brisa e da cabine nos vidros laterais e traseiro | Após reconstruir o carro, `godot --path . --script res://scripts/tools/build_hatch_windscreen.gd` |
| Panorama da pintura, dos vidros e da luz da cabine | Após reconstruir a rua, `godot --path . --script res://scripts/tools/build_jabuticabeiras_car_reflections.gd` |

Os dois últimos comandos usam uma janela de renderização. Importe novamente as texturas com `godot --headless --path . --import` após gerá-las. A captura da rua amostra oito posições à altura do carro, com 20 m entre elas. Para os vidros, o gerador fotografa o painel de cima e a cabine em seis direções. As aberturas das janelas ficam transparentes no panorama interno. A projeção leva em conta a posição do olho em relação à porta, ao piso e ao teto. No aro do volante, as aberturas deixam passar o reflexo da rua e as partes opacas devolvem a cor dos bancos e do forro. Os retrovisores usam o panorama externo no perfil Econômico. No Equilibrado e em Qualidade, os espelhos visíveis alternam capturas feitas no próprio carro. O retrovisor central reflete a posição do olho do motorista no plano do espelho. [Reconstrução das malhas](../README.md#construir-e-testar)

## Créditos

As músicas do rádio são composições do Wave. As gravações usadas nos efeitos de motor, pneus e impacto estão identificadas por autor e origem, junto das instruções para refazer a edição. [Créditos de áudio](../assets/audio/credits.md)

O código e a documentação usam a licença MIT. A licença de distribuição da arte original segue pendente de definição pelo projeto. [Licença do projeto](../LICENSE)
