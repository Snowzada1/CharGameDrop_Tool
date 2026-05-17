# CharGameDrop

Ferramenta para gerar ou atualizar blocos do `CharGameDrop.lua` usando os nomes dos itens como referencia.

## Como funciona

O script le o bloco de drop de um personagem de origem dentro do `CharGameDrop.lua`, troca o `CharType` para o personagem destino e tenta converter os `ItemID` comparando os arquivos `ItemName`.

Ele procura primeiro o item pelo nome exato. Quando nao encontra, tenta reconhecer a peca do equipamento pelo padrao do nome, como arma, luva, bota, calca, cota, elmo, capa ou pacote. No final, o arquivo `CharGameDrop.lua` e salvo atualizado, um backup e criado automaticamente e um log mostra os itens adicionados, ignorados ou duplicados.

## Arquivos esperados

Deixe estes arquivos na pasta da ferramenta:

```text
CharGameDrop/
  GerarCharDrop.bat
  GerarCharDrop.ps1
  CharGameDrop.lua
  Itemname/
    ItemName_rey.txt
    ItemName_decane.txt
```

O nome do personagem usado no script precisa bater com o final do arquivo. Exemplo: para `rey`, o script procura `ItemName_rey.txt`.

## Como usar

1. Coloque o `CharGameDrop.lua` dentro da pasta `CharGameDrop`.
2. Confira se os arquivos `ItemName_*.txt` estao na pasta `Itemname`.
3. Execute `GerarCharDrop.bat`.
4. Informe o personagem origem, o `CharType` origem, o personagem destino e o `CharType` destino.
5. Confirme com `S` para criar ou atualizar os blocos do destino.

Depois de concluir, a ferramenta cria:

```text
CharGameDrop.lua.bak_AAAAMMDD_HHMMSS
GerarCharDrop_AAAAMMDD_HHMMSS.log
```

## CharTypes cadastrados

O script ja sugere estes valores:

```text
rey    = 20
decane = 21
```

Para usar outro personagem, digite o nome e informe o `CharType` manualmente quando o script pedir.

## Exemplo

Exemplo copiando os drops do personagem `Uno` para criar os drops da `Decanee`:

```text
Personagem origem (ex: rey) [rey]: Uno
CharType origem: 19
Personagem destino (ex: decane) [decane]: Decanee
CharType destino: 20
```

O script vai procurar estes arquivos:

```text
Itemname/ItemName_Uno.txt
Itemname/ItemName_Decanee.txt
CharGameDrop.lua
```

Depois ele mostra a confirmacao:

```text
Origem : C:\...\CharGameDrop\Itemname\ItemName_Uno.txt (CharType 19)
Destino: C:\...\CharGameDrop\Itemname\ItemName_Decanee.txt (CharType 20)
Lua    : CharGameDrop.lua

Criar/atualizar CharType 20 a partir do CharType 19? (S/N): S
```

Durante o processo, a tela fica parecida com isto:

```text
[18:40:10] Lendo nomes da origem...
[18:40:10] Origem carregada: 1250 IDs.
[18:40:10] Lendo nomes do destino...
[18:40:10] Destino carregado: 1248 IDs.
[18:40:11] Lendo CharGameDrop.lua...
[18:40:11] Lua carregado: 3.52 MB em memoria.
[18:40:11] Procurando blocos CharType 19...
[18:40:11] Blocos origem encontrados: 430.
[18:40:11] Procurando blocos CharType 20 existentes...
[18:40:11] Blocos destino existentes encontrados: 0.
[18:40:11] Relacionando origem com destino...
[18:40:11] Convertendo bloco 1 de 430...
[18:40:12] Convertendo bloco 100 de 430...
[18:40:13] Convertendo bloco 200 de 430...
[18:40:14] Convertendo bloco 300 de 430...
[18:40:15] Convertendo bloco 400 de 430...
[18:40:15] Convertendo bloco 430 de 430...
[18:40:15] Aplicando 430 alteracoes no texto...
[18:40:15] Criando backup...
[18:40:15] Salvando CharGameDrop.lua atualizado...
[18:40:16] Salvando log dos itens adicionados...
```

No final, ele mostra um resumo:

```text
Concluido.
Backup criado: CharGameDrop.lua.bak_20260517_184015
Log criado   : GerarCharDrop_20260517_184016.log
Blocos origem encontrados : 430
Blocos destino substituidos: 0
Blocos destino inseridos   : 430
ItemIDs alterados          : 1180
IDs sem nome na origem     : 2
Nomes sem ID no destino    : 5
Itens ignorados sem destino: 5
Nomes duplicados no destino: 12

Primeiros itens adicionados:
+ Adicionado 551020 Pacote Decanee para o chartype 20. Origem: 541020 Pacote Uno. Modo: indice package|uno.
+ Adicionado 551021 Elmo Decanee para o chartype 20. Origem: 541021 Elmo Uno. Modo: indice helm|uno.
+ Adicionado 551022 Cota Decanee para o chartype 20. Origem: 541022 Cota Uno. Modo: indice chest|uno.
- Ignorado 541099 Asa Uno no chartype 20 porque nao achei equivalente no itemname destino.
! ID 541777 nao existe no itemname da origem. Mantido por seguranca no chartype 20.
... veja o restante em GerarCharDrop_20260517_184016.log
```

O arquivo de log fica salvo na pasta da ferramenta e guarda todas as linhas de item adicionado, ignorado ou mantido.
