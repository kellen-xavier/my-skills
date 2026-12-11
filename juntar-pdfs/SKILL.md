---
name: juntar-pdfs
description: Junta os PDFs de cada subpasta em um único arquivo, na ordem natural, e comprime o resultado. Use ao mesclar, compilar ou consolidar PDFs organizados em pastas.
---

# Juntar PDFs por Pasta

## Quando usar

Use quando o usuário tiver uma pasta raiz com subpastas, e cada subpasta contiver um ou mais PDFs que devem virar um único arquivo. Exemplo: `Evidências/ID_0001/*.pdf` gera `merged/ID_0001.pdf`.

## O que o script faz

1. Lista as subpastas diretas da pasta raiz, em ordem natural (`ID_1, ID_2, ID_10`).
2. Em cada subpasta, lista os PDFs em ordem natural (`1, 2, 10`, nunca `1, 10, 2`).
3. Junta os PDFs na ordem exata, sem reordenar páginas, usando `qpdf`.
4. Comprime o resultado com `ghostscript`, se disponível. Sem ele, o PDF é salvo sem compressão.
5. Salva cada resultado como `<nome-da-subpasta>.pdf` na pasta de saída (padrão: `merged/` dentro da pasta raiz).

Estrutura de saída:

```
merged/
  ID_0001.pdf
  ID_0002.pdf
  ID_0010.pdf
```

## Uso

```bash
# Saída padrão: <pasta>/merged/
ruby script/juntar_pdfs.rb "caminho/Evidências"

# Saída em outra pasta
ruby script/juntar_pdfs.rb "caminho/Evidências" --output "caminho/saida"
```

## Pré-requisitos

```bash
sudo apt install qpdf ghostscript   # Debian / Ubuntu
```

- `qpdf` é obrigatório.
- `ghostscript` é opcional. Sem ele, o script avisa e salva sem compressão.
- Ruby com a biblioteca padrão. Não são necessárias gems externas.

## Qualidade da compressão

A constante `GS_QUALITY` no topo do script controla o nível:

| Valor     | Uso indicado                          |
|-----------|---------------------------------------|
| `printer` | Padrão. Imagens e capturas de tela    |
| `ebook`   | Documentos com predominância de texto |
| `screen`  | Visualização na web, menor tamanho    |

## Comportamentos

- A pasta de saída nunca é tratada como subpasta de entrada.
- Uma subpasta com erro não interrompe as demais. Ao final, o script lista as falhas e sai com código 1.
- Subpastas sem PDFs são reportadas como aviso e ignoradas.

## Limitações

- Processa apenas uma pasta de nível acima das subpastas. Não desce em árvores mais profundas.
- Não converte outros formatos, como `.docx`. Converta para PDF antes.
- PDFs protegidos por senha não podem ser mesclados pelo `qpdf`. A subpasta correspondente será reportada como falha.
