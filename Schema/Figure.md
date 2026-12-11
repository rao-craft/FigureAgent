# craft-agent/1 · figure

Draws a diagram for a post from a short description (a title, boxes, arrows, one of four layouts): it measures every word, places everything itself and writes one SVG into public/blog-assets/<slug>/.

figure's copy of Craft's agent standard (`craft-agent/1`, Craft's `Schema/Agent.md`), written by
`craft agents schema figure` from its record. Everything above **Changes** is written again each time; Changes is
figure's own log.

| File | What it holds |
| --- | --- |
| [`figure.input.schema.json`](figure.input.schema.json) | What it takes, as JSON Schema |
| [`figure.answer.schema.json`](figure.answer.schema.json) | What it answers: `granite-answer/1` with its own kinds |

## What it takes

| Field | Required | What it is |
| --- | --- | --- |
| `action` | no | draw (write a figure), read (give back the description a drawn figure carries) or check (measure a post's figures again); left out, draw in a build and check while a plan is made |
| `slug` | no | the post's slug: the figure goes into public/blog-assets/<slug>/ |
| `name` | no | the figure's file name in kebab case, without a number, like path-of-a-send; the next free two-digit number is put before it |
| `width` | no | float (320, beside the text; the default), medium (440, in the column) or wide (640, across it) |
| `layout` | no | flow (boxes in rows joined by arrows), compare (columns side by side, one per group), code (panels of code lines) or lanes (a timeline of bars) |
| `title` | no | the line at the figure's head, a few words |
| `alt` | no | one sentence saying what the figure shows, for a reader who cannot see it |
| `subtitle` | no | one short grey line under the title |
| `footer` | no | one or two short lines at the foot, the point of the figure in the author's words |
| `desc` | no | a longer description kept inside the file; the alt when left out |
| `boxes` | no | the figure's parts, in reading order. Each has `label` (one to three words) and may have `id` (a short word arrows name it by), `note` (one short line), `code` (one short line of code), `tone` (plain, accent for the part the figure is about, result for what comes out, alert for what goes wrong, quiet for optional). flow: `row` (boxes that share a row sit side by side; left out, each box is under the one before). compare: `group` (the heading of its column). code: `lines` (the panel's code, each under about 30 characters in a float). lanes: `bars`, each with `label`, `start` and `end` from 0 to 100 and a `tone` |
| `arrows` | no | the joins: `from` and `to` are box ids, `label` a word or two beside it, `kind` is arrow, dashed, line (no head) or same (an ≈ between neighbours). Left out in flow, each box points to the next. In lanes an arrow is a moment: `at` (0 to 100) and `label` |
| `replace` | no | true draws over the figure of the same name and keeps its number; without it a name that is taken is refused |

`directory` is filled by Craft with the project folder. The person's request and the host's model are offered
beside the call, never in it.

## Where it is available

Craft's model may call it on its own choice in: `sourcing`, `strategizing`, `craft`, `test` (`phases`). The person's `$figure`
runs it in a question whatever it lists. Each call is handed the phase it was made in (`host.phase`), and does
what matters there.
A call made in `sourcing` or `strategizing` changes nothing: no file in the project's folder, nothing outside this Mac.

## What it makes

| Kind | What | Into | Never |
| --- | --- | --- | --- |
| `figure` | an SVG diagram for a post, drawn from a description it carries inside it | `public/blog-assets/*` | a figure of another name: a taken name is drawn over only when the call says `replace` |

## What it answers

A `granite-answer/1` answer (Granite's `Schema/GraniteAgent.md` §4.2): `paths`, `made` against `expected` by kind and
name, `problems` for what it could only do in part, `payloads` for files that keep a standard of their own,
`interactions` for what it asks a client to do with its files (`preview`: Canvas, in Craft), and its own keys beside
them. Craft measures each call by what it made of what it expected.

## How it refuses

With an `AgentRefusal`: a kind and reasons, each with its fix. `input` and `call` are the call's to correct; `build`,
`device`, `reach`, `model` and `host` what stood in the way; `answer` and `parse` its own bug.

## Changes

Each change made to make this agent more precise, dated, with the regime run that measured it and what it
made of what it was asked before and after (`TESTING.md`). Newest first.
