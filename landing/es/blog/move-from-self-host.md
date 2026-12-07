---
title: Pasar del church-staff-pwa autoalojado a Martha, sit
date: 2026-11-10
description: El church-staff-pwa autoalojado ya no se actualiza. Pasa a las personas de tu equipo, las programaciones y los cultos a Martha, sit en unos diez minutos.
---

El church-staff-pwa autoalojado ya no se actualiza. Martha, sit es la misma app de programación, pero alojada por nosotros: no tienes que ocuparte de Firebase ni de Cloudflare, y hay apps para el teléfono. Esta guía es para el administrador que montó el sitio de tu iglesia y lleva unos diez minutos.

El traslado solo lee los datos de tu sitio anterior. Allí no se cambia ni se elimina nada, así que todos pueden seguir usando el sitio anterior hasta que termines.

Usa un ordenador. El archivo de traslado se crea y se descarga en tu ordenador, así que lo más fácil es subirlo desde el mismo.

## Qué se traslada

- Nombres, correos, permisos, cultos y grupos pequeños de las personas del equipo
- Todas las programaciones, las ocasiones y el orden de las personas del equipo
- Cultos, funciones y tus ocasiones habituales

Las contraseñas, las notificaciones push, las notificaciones de LINE, el devocional diario y la conexión con el calendario no se trasladan. Las personas del equipo que entran en Martha, sit con el mismo correo recuperan sus propios datos. Vuelve a conectar tu calendario después del traslado.

## 1. Crear el archivo de traslado

Inicia sesión con la cuenta de Google con la que se montó tu sitio y [abre Cloud Shell](https://shell.cloud.google.com/cloudshell/editor?cloudshell_git_repo=https%3A%2F%2Fgithub.com%2Fhansli112%2Fchurch-staff-pwa&cloudshell_git_branch=selfhost&cloudshell_workspace=.&cloudshell_tutorial=docs%2Fmove-to-martha.md&show=terminal). Si tu navegador tiene abierta otra cuenta, ábrelo igualmente; puedes cambiar después de ejecutarlo, como se explica abajo. Cuando **Open in Cloud Shell** lo pregunte, marca **Trust repo** y haz clic en **Confirm**. Cuando aparezca **Authorize Cloud Shell**, haz clic en **Authorize**: es una ventana de Google que permite a Cloud Shell leer los datos de tu sitio anterior con tu cuenta. Haz clic en **Authorize** otra vez cada vez que vuelva a aparecer.

A la derecha se abre una guía (en chino tradicional). Haz clic en el icono del terminal, arriba a la derecha del comando del paso 1, y pulsa Intro en el terminal de abajo.

Cuando termina, dice cuántas personas del equipo y cuántas programaciones encontró. Comprueba los números.

- Si dice que encontró varios proyectos (找到好幾個同工助手的專案), añade `--project PROJECT_ID` antes de `--out move.json` al final del comando y ejecútalo otra vez, con uno de los ID de proyecto que enumera.
- Si dice que no encuentra un proyecto (找不到同工助手的專案) o que no puede leer uno (讀不到), Cloud Shell no está usando la cuenta de Google con la que se montó tu sitio. Cambia a esa:
  1. Escribe `gcloud auth login` en el terminal y pulsa Intro.
  2. Cuando pregunte si continuar (`Y/n`), escribe `Y` y pulsa Intro.
  3. Haz clic en el enlace del terminal, inicia sesión con la cuenta con la que se montó tu sitio (elige **Use another account** si no aparece en la lista) y haz clic en **Allow**.
  4. Copia el código de la página, pégalo en el terminal y pulsa Intro.
  5. Haz clic otra vez en el icono del terminal del paso 1 de la guía y pulsa Intro en el terminal.

## 2. Descargar el archivo de traslado

Ejecuta esto en el terminal:

```sh
cloudshell download "$HOME/move.json"
```

Tu navegador descarga `move.json`. Contiene los nombres y los correos de tu equipo, así que no lo publiques en un grupo ni se lo envíes a nadie. Elimínalo cuando lo hayas subido.

## 3. Subirlo a Martha, sit

1. <span data-from-app="hide">Abre la [versión web](/home) e </span>inicia sesión con Google o con el correo. Si te registras con el correo, abre antes el enlace del correo de verificación.
2. En **Únete a tu iglesia**, elige **Crear una iglesia** y toca **Trasladar desde la versión anterior** abajo.
3. Toca **Elegir archivo de traslado** y elige el `move.json` que descargaste.
4. Comprueba el número de personas del equipo y de programaciones.
5. En **¿Cuál eres tú?**, elígete a ti para traer tus servicios y tus grupos pequeños del sitio anterior a tu cuenta. Quien tenga el correo con el que iniciaste sesión ya está elegido.
6. Rellena **Nombre de la iglesia** abajo y toca **Crear iglesia y trasladar**. Quien sube el archivo es el administrador de la nueva iglesia.

![Elige el archivo de traslado, comprueba lo que contiene, rellena el nombre de la iglesia y toca Crear iglesia y trasladar](media:move)

## 4. Que tu equipo se una

Hasta que inicien sesión, las personas del equipo trasladadas aparecen en **Sin cuenta**, abajo en **Configuración** → **Equipo**, y aun así puedes ponerlas en la programación. Ve a **Configuración** → **Invitaciones**, crea un enlace de invitación y envíalo al grupo de tu equipo.

- A las personas del equipo que inician sesión con el mismo correo que en el sitio anterior se les pregunta si quieren unirse a tu iglesia. Al tocar **Unirme**, se llevan sus servicios.
- Las contraseñas anteriores no funcionan. Quien entraba con correo y contraseña debe registrarse otra vez con el mismo correo o iniciar sesión con Google.
- A las personas del equipo que no tenían correo en el sitio anterior se les pregunta si un nombre es suyo cuando se unen con el enlace de invitación usando el mismo nombre que en la programación.
- Para quien usa otro correo, el administrador toca **Combinar con alguien del equipo sin cuenta** en la página de esa persona.

## Después del traslado

El traslado se hace una vez. Los cambios que se hagan después en el sitio anterior no se trasladan, así que elige un día y di a tu equipo que use Martha, sit a partir de entonces.

Puedes conservar el sitio anterior como copia de seguridad, o eliminarlo tú mismo desde las consolas de Firebase y Cloudflare.

Para configurar el resto, mira [Primeros pasos: crea tu iglesia e invita a tu equipo](/es/blog/getting-started/) y [Organizar la programación: varias semanas a la vez, arrastra para cambiar](/es/blog/plan-weeks/).
