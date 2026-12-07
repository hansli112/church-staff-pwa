---
title: Passar do church-staff-pwa autoalojado para o Martha, sit
date: 2026-11-10
description: O church-staff-pwa autoalojado já não é atualizado. Passe os colaboradores, as escalas e os cultos para o Martha, sit em cerca de dez minutos.
---

O church-staff-pwa autoalojado já não é atualizado. O Martha, sit é a mesma aplicação de escalas, mas alojada por nós: não tem de tratar do Firebase nem da Cloudflare, e há aplicações para o telemóvel. Este guia é para o administrador que montou o site da sua igreja e demora cerca de dez minutos.

A transferência apenas lê os dados do seu site antigo. Lá não se altera nem se elimina nada, por isso todos podem continuar a usar o site antigo até terminar.

Use um computador. O ficheiro de transferência é criado e descarregado no computador, por isso é mais fácil carregá-lo a partir do mesmo.

## O que é transferido

- Nomes, emails, permissões, cultos e pequenos grupos dos colaboradores
- Todas as escalas, as ocasiões e a ordem dos colaboradores
- Cultos, funções e as suas ocasiões habituais

As palavras-passe, as notificações push, as notificações do LINE, o devocional diário e a ligação ao calendário não são transferidos. Os colaboradores que entram no Martha, sit com o mesmo email recuperam os seus próprios dados. Volte a ligar o calendário depois da transferência.

## 1. Criar o ficheiro de transferência

Inicie sessão com a conta Google com que o seu site foi montado e [abra o Cloud Shell](https://shell.cloud.google.com/cloudshell/editor?cloudshell_git_repo=https%3A%2F%2Fgithub.com%2Fhansli112%2Fchurch-staff-pwa&cloudshell_git_branch=selfhost&cloudshell_workspace=.&cloudshell_tutorial=docs%2Fmove-to-martha.md&show=terminal). Se o navegador tiver outra conta aberta, abra na mesma; pode mudar depois de executar, como explicado abaixo. Quando o **Open in Cloud Shell** perguntar, assinale **Trust repo** e clique em **Confirm**. Quando aparecer o **Authorize Cloud Shell**, clique em **Authorize**: é uma janela da Google, que permite ao Cloud Shell ler os dados do seu site antigo com a sua conta. Clique em **Authorize** outra vez sempre que voltar a aparecer.

À direita abre-se um guia (em chinês tradicional). Clique no ícone do terminal, no canto superior direito do comando do passo 1, e prima Enter no terminal em baixo.

Quando terminar, diz quantos colaboradores e quantas escalas encontrou. Confira os números.

- Se disser que encontrou vários projetos (找到好幾個同工助手的專案), acrescente `--project PROJECT_ID` antes de `--out move.json` no fim do comando e execute-o outra vez, com um dos IDs de projeto que lista.
- Se disser que não encontra um projeto (找不到同工助手的專案) ou que não consegue ler um (讀不到), o Cloud Shell não está a usar a conta Google com que o seu site foi montado. Mude para essa:
  1. Escreva `gcloud auth login` no terminal e prima Enter.
  2. Quando perguntar se quer continuar (`Y/n`), escreva `Y` e prima Enter.
  3. Clique na ligação no terminal, inicie sessão com a conta com que o seu site foi montado (escolha **Use another account** se não estiver na lista) e clique em **Allow**.
  4. Copie o código da página, cole-o no terminal e prima Enter.
  5. Clique outra vez no ícone do terminal no passo 1 do guia e prima Enter no terminal.

## 2. Descarregar o ficheiro de transferência

Execute isto no terminal:

```sh
cloudshell download "$HOME/move.json"
```

O navegador descarrega o `move.json`. Tem os nomes e os emails dos seus colaboradores, por isso não o publique num grupo nem o envie a ninguém. Elimine-o depois de o carregar.

## 3. Carregá-lo no Martha, sit

1. <span data-from-app="hide">Abra a [versão web](/home) e </span>inicie sessão com o Google ou com o email. Se se registar com o email, abra primeiro a ligação no email de verificação.
2. Em **Junte-se à sua igreja**, escolha **Criar uma igreja** e toque em **Transferir da versão antiga** em baixo.
3. Toque em **Escolher ficheiro de transferência** e escolha o `move.json` que descarregou.
4. Confira o número de colaboradores e de escalas.
5. Em **Qual destas pessoas é você?**, escolha-se a si para trazer as suas escalas e os seus pequenos grupos do site antigo para a sua conta. Quem tem o email com que iniciou sessão já está escolhido.
6. Preencha **Nome da igreja** em baixo e toque em **Criar igreja e transferir**. Quem carrega o ficheiro é o administrador da nova igreja.

![Escolha o ficheiro de transferência, confira o que contém, preencha o nome da igreja e toque em Criar igreja e transferir](media:move)

## 4. Faça a sua equipa entrar

Até iniciarem sessão, os colaboradores transferidos aparecem em **Sem conta**, no fim de **Definições** → **Colaboradores**, e pode na mesma pô-los na escala. Vá a **Definições** → **Convites**, crie uma ligação de convite e envie-a ao grupo da sua equipa.

- Aos colaboradores que iniciam sessão com o mesmo email do site antigo é perguntado se querem juntar-se à sua igreja. Ao tocar em **Juntar-me**, levam consigo as suas escalas.
- As palavras-passe antigas não funcionam. Quem entrava com email e palavra-passe deve registar-se de novo com o mesmo email ou iniciar sessão com o Google.
- Aos colaboradores que não tinham email no site antigo é perguntado se um nome é deles quando entram com a ligação de convite usando o mesmo nome da escala.
- Para quem usa outro email, o administrador toca em **Juntar a um colaborador sem conta** na página dessa pessoa.

## Depois da transferência

A transferência faz-se uma vez. As alterações feitas depois no site antigo não são transferidas, por isso escolha um dia e diga à sua equipa para usar o Martha, sit a partir daí.

Pode manter o site antigo como cópia de segurança, ou eliminá-lo você mesmo nas consolas do Firebase e da Cloudflare.

Para configurar o resto, veja [Primeiros passos: crie a sua igreja e convide a sua equipa](/pt-PT/blog/getting-started/) e [Organizar a escala: várias semanas de uma vez, arraste para trocar](/pt-PT/blog/plan-weeks/).
