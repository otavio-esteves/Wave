# Wave

Jogo de direção na **Rua das Jabuticabeiras**, uma subida de 156 m entre a Padaria Ipê e o mirante. O Gol 1000 começa em frente à padaria. A pista tem dois sentidos e se alarga nas pontas para a manobra de retorno.

## Dirigir

Abra `project.godot` na Godot **4.7.2** e pressione **F5**. Para entrar na cabine a partir da câmera inicial, pressione **V** duas vezes. Com o controle PlayStation, pressione **Quadrado** duas vezes.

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

O jogo usa o renderizador Compatibility e a física Jolt. Para abrir a partir de uma cópia nova pelo terminal, importe os recursos na raiz do projeto e inicie o jogo.

```sh
godot --headless --path . --import
godot --path .
```

## Construir e testar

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
