---
title: "Ligação da página inicial: conteúdo novo todos os dias"
date: 2026-11-19
description: Coloque uma ligação no topo da página inicial de todos. Mantenha-a fixa, ou obtenha todos os dias, a partir de um URL, o título, a descrição e a ligação do dia.
---

Os administradores podem colocar uma ligação no topo da página inicial de todos: a página das ofertas, o boletim, um devocional diário. Fica em Definições → Informação da igreja → Ligação da página inicial.

## Uma ligação fixa

Preencha o título, uma descrição (opcional) e a ligação, e toque em Guardar.

## Conteúdo novo todos os dias

Se tiver algo novo todos os dias, como um devocional diário, preencha o URL do conteúdo. O Martha, sit obtém-no uma vez por dia à hora que definir e substitui o título, a descrição e a ligação pelos desse dia.

O URL tem de devolver um JSON como este:

```json
{
  "date": "2026-11-19",
  "title": "Daily bread",
  "body": "May God’s word be your strength each day",
  "link": "https://example.org/daily/2026-11-19"
}
```

- Exatamente estes quatro campos: `date`, `title`, `body`, `link`.
- `date` é hoje no fuso horário da igreja, como `YYYY-MM-DD`. Qualquer outro dia conta como ainda sem conteúdo para hoje.
- `title` não pode estar vazio e é mostrado até 30 carateres; `body` pode estar vazio e é mostrado até 120.
- `link` e o URL do conteúdo precisam ambos de `https://`.
- O site tem de responder em 15 segundos, com não mais de 64 KB.

Se não for possível obtê-lo ou não estiver neste formato, a página diz porquê e pode tocar em Atualizar agora.

Um URL assim costuma ser feito por alguém com n8n, Make ou código próprio. Se ninguém na igreja programa, basta-lhe uma ligação fixa.
