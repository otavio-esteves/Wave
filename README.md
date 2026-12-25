# Wave

O **Pátio do Gol** é a primeira etapa de desenvolvimento do Wave. O Gol 1000 quadrado de 1993 pode ser dirigido e observado em um pátio plano de asfalto de 48 × 64 m. A vista inicial mostra a traseira e a lateral esquerda para comparar a pintura, os vidros, as lanternas e as rodas com a [referência primária](docs/references/primary/Pasted%20image.png).

## Dirigir

Abra `project.godot` na Godot **4.7.2** e pressione **F5**. No menu inicial, escolha **Pátio do Gol** ou **Rua das Jabuticabeiras**. Durante a condução, **Esc → Voltar ao menu** permite trocar de cenário. Para entrar na cabine a partir da câmera inicial, pressione **V** duas vezes. Com o controle PlayStation, pressione **Quadrado** duas vezes.

| Ação | Teclado e mouse | Controle PlayStation |
| --- | --- | --- |
| Acelerar | W ou ↑ | R2 |
| Frear e engatar a ré | S ou ↓ | L2 |
| Virar | A/D ou ←/→ | Analógico esquerdo |
| Usar o freio de mão | Espaço | Cruz |
| Alternar câmera | V | Quadrado |
| Girar a vista | Mouse | Analógico direito |
| Olhar para trás | Segurar C | Segurar Triângulo |
| Acender ou apagar os faróis | L | L1 |
| Recolocar o carro na saída | R | Círculo |
| Mostrar os controles | H | Direcional esquerdo |
| Abrir a pausa | Esc | Options |

Na cabine, segure **C** ou **Triângulo** para olhar pelo vidro traseiro. Ao soltar, a vista retorna ao volante.

Novos perfis de desktop começam em **Equilibrado**, com os materiais detalhados e as sombras da rua em 720p. Em **Pausa → Gráficos**, o preset **Qualidade** usa 1080p fixo, MSAA 2× e sombras solares em tempo real. A resolução 3D adaptativa é opcional e pode reduzir a escala até 67% do alvo. Com as sombras solares em tempo real desativadas, a rua reaproveita as sombras pré-calculadas. **F4** registra o tempo dos quadros e a resolução interna em `user://performance`.

O jogo usa o renderizador Compatibility e a física Jolt. Para abrir a partir de uma cópia nova pelo terminal, importe os recursos na raiz do projeto e inicie o jogo.

```sh
godot --headless --path . --import
godot --path .
```

## Rua das Jabuticabeiras

A rua tem uma descida de cerca de 214 m, medida pelo centro da pista, do casario até a curva da baía. O Gol 1000 parte do largo em frente à Padaria Ipê e passa pela faixa junto à escadaria. A pista tem dois sentidos e se alarga nas pontas para a manobra de retorno.

Veja o trecho na câmera de perseguição. [Comparação nos mesmos enquadramentos](docs/rua-antes-e-depois.jpg) · [Curva em 1080p](docs/curva-da-baia-1080p.jpg) · [Vídeo da descida](docs/rua-das-jabuticabeiras.mp4)

## Construir e testar

O pátio fica em `scenes/garage/drive_gol.tscn`. Para testar o piso, a pintura, o enquadramento e a condução do Gol, execute o teste dedicado.

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/gol_yard_smoke.gd
```

Para comparar o desempenho no Linux, rode o percurso automático com uma janela visível. O Gol parte do largo da padaria, busca 41 km/h e mede o trecho entre as estações 34 e 160 do traçado. O exemplo abre a cabine no preset médio e grava o JSON e os CSVs na pasta temporária indicada no terminal. Repita com o mesmo preset, câmera e resolução. Os presets aceitos são `economy`, `legacy`, `medium` e `high`. Use `--view=0` para a câmera externa ou `--fullscreen` para tela cheia.

```sh
wave_bench_data=$(mktemp -d)
XDG_DATA_HOME="$wave_bench_data" godot --path . --audio-driver Dummy --script res://scripts/tools/benchmark_drive.gd -- --preset=medium --view=2 --resolution=1280x720
```

O mapa pronto está em `scenes/city/jabuticabeiras/jabuticabeiras_map.scn`. A pista, as fachadas, as árvores, as colisões e a iluminação estática são produzidas antes de abrir o jogo. O traçado e o ponto de partida ficam em `scripts/city/jabuticabeiras_layout.gd`. Depois de alterar um dos geradores da rua, reconstrua o mapa e valide a cena.

```sh
godot --headless --path . --script res://scripts/tools/build_jabuticabeiras.gd
godot --headless --path . --script res://tests/jabuticabeiras_smoke.gd
```

O gerador do Gol recria a carroceria com a cabine, o volante, a sombra e as rodas usados na rua em `assets/models/hatch_1000/`.

```sh
godot --headless --path . --script res://scripts/tools/build_hatch_car.gd
godot --headless --path . --script res://tests/car_visual_smoke.gd
```

Para rodar a suíte completa e testar a reconstrução da rua em uma pasta temporária, use `bash scripts/tools/check_project.sh`. Os documentos de arte reúnem as receitas dos materiais, dos grafismos e dos reflexos e as referências da rua e do Gol. [Arte e áudio](docs/assets.md) · [Referências visuais](docs/design-references.md)

## Exportar

Com os templates de exportação da Godot 4.7.2 instalados, execute `bash scripts/tools/export_builds.sh`. Se o executável tiver outro nome, indique o caminho em `GODOT_BIN`. Cada diretório de plataforma contém o executável e seu pacote `.pck` em `builds/linux/` ou `builds/windows/`.
