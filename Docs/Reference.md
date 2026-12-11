# FigureAgent reference

How the `figure` agent is found, what a call takes and answers, how a description becomes a figure, and how to test
it. What it is for is in the [README](../README.md); the agent standard it follows is in
[Schema/Figure.md](../Schema/Figure.md). The layout, measuring and SVG writing are a library of their own,
`FigureCore` (no Granite), so they can be lifted into anything else.

## How an app finds it

FigureAgent is a `GraniteAgentPackage`, and it carries a record in its binary:

```swift
@used @section("__DATA_CONST,__granite")
let figureRecord: GraniteRoster.Record = { GraniteRoster.record(FigureAgent.self) }
```

In [Craft](https://github.com/riteshpakala/Craft), install it with `craft agents add <this folder>`.

## Where it is available

```swift
public static let phases: [AgentPhase] = [.sourcing, .strategizing, .craft, .test]
public static let makes = [AgentMake(kind: "figure", what: "…", into: ["public/blog-assets/*"], never: "a figure of another name: …")]
public static let actions = [
    AgentAction.acts("draw", reads: […every field but action and directory…],
                     required: ["slug", "name", "layout", "title", "alt", "boxes"],
                     gives: ["markdown", "width", "height"], makes: ["figure"], defaultIn: [.craft, .test]),
    AgentAction.looks("read", reads: ["slug", "name"], required: ["slug", "name"], gives: ["figure", "spec"]),
    AgentAction.looks("check", reads: ["slug"], gives: ["checked", "sound", "figures"], defaultIn: [.sourcing, .strategizing]),
]
```

- **`draw` acts; `read` and `check` look.** A looking action writes nothing and names no file as its own.
- **With no `action`.** In a build (`craft`, `test`) or a turn with no phase, a call is a `draw`. While the host
  gathers or plans (`sourcing`, `strategizing`), a call is a `check`, unless it describes a figure (`boxes`, a
  `layout` or a `title`): that one is treated as the `draw` it is.
- **Nothing is written while a plan is made.** A `draw` in `sourcing` or `strategizing` is refused as `call`: the
  figure goes in the plan as a step.
- It requires nothing (no internet, no model) and keeps nothing (no `keeps`, no support folder).

## A call

| Field | Required | What it is |
| --- | --- | --- |
| `action` | no | `draw`, `read` or `check`; left out, as above |
| `slug` | `draw`, `read` | the post's slug: lower-case letters, digits and hyphens. For `check`, left out means every post |
| `name` | `draw`, `read` | the figure's file name in a few words, made kebab case; its number may be left off |
| `layout` | `draw` | `flow`, `compare`, `code` or `lanes` |
| `title` | `draw` | the line at the figure's head |
| `alt` | `draw` | one sentence saying what the figure shows; it is the `aria-label` and the Markdown line's alt text |
| `boxes` | `draw` | the figure's parts, in reading order (below) |
| `width` | no | `float` (320, the default), `medium` (440) or `wide` (640) |
| `subtitle` | no | one grey line under the title |
| `footer` | no | one or two lines at the foot; a line break in it is kept, otherwise it is broken in two when it must be |
| `desc` | no | a longer description kept in the file's `<desc>`; the `alt` when left out |
| `arrows` | no | the joins between boxes (below) |
| `replace` | no | `true` draws over the figure of the same name and keeps its number |
| `directory` | no | the host's: the site's folder |

A box:

| Field | Read by | What it is |
| --- | --- | --- |
| `id` | all | a short word arrows name it by; `b1`, `b2`, … in order when left out |
| `label` | all | its name. Drawn in capitals in `flow`, `compare` and `code`; as written for a lane |
| `note` | all | one line of plain words under the name |
| `code` | `flow`, `compare` | one line of code, in monospace |
| `tone` | `flow`, `compare`, `code` | `plain` (ink), `accent` (gold), `result` (green), `alert` (red) or `quiet` (dashed). A lane's bars carry their own |
| `row` | `flow` | the row it sits in, from 1. Left out, the row after the box before it |
| `group` | `compare` | the heading of its column |
| `lines` | `code` | the panel's lines of code |
| `bars` | `lanes` | the lane's runs, each `{label, start, end, tone}` with `start` and `end` from 0 to 100 |

An arrow:

| Field | What it is |
| --- | --- |
| `from`, `to` | the ids of the two boxes (a box is found by its label too) |
| `label` | a word or two beside it |
| `kind` | `arrow` (the default), `dashed` (gold, dashed), `line` (no head) or `same` (an ≈ between two boxes side by side) |
| `at` | `lanes` only: a moment across every lane, 0 to 100, with its `label` |

Left out in `flow`, each box points to the next when every row holds one box. An empty list draws none. `compare`
draws only the arrows it is given. `code` takes none.

## The limits

| What | Limit |
| --- | --- |
| Boxes in a figure | 16 |
| Boxes in a row (`flow`), columns (`compare`) | 3 at `float`, 4 at `medium`, 5 at `wide` |
| Panels (`code`) | 2 at `float`, 3 at `medium` and `wide` |
| Lines in a panel | 26, and a line is never wrapped |
| Lanes | 8 |
| A label or a note | two lines |
| A title, a subtitle, a line of code | one line |
| A footer | two lines |
| Figures in a post | 99 |
| A float's height | no limit, but the answer notes a float taller than 380, which the page shows smaller |

## The answer

`granite-answer/1`, held by Granite to the action:

| Key | Action | What it is |
| --- | --- | --- |
| `action` | all | `draw`, `read` or `check` |
| `path`, `paths` | `draw` | the figure, relative to the host's folder. A looking action answers `paths: []` |
| `markdown` | `draw` | the line that places it: `![alt](/blog-assets/<slug>/NN-name.svg "float-right")`; no title for `medium` and `wide` |
| `width`, `height` | `draw` | the figure's size in CSS pixels |
| `made`, `expected` | `draw` | one `figure`, `written` or `rewritten` |
| `interactions` | `draw` | `preview` of the figure when the host has a phase |
| `figure` | `read` | the file read, relative to the host's folder |
| `spec` | `read` | the description it carries: the fields of a `draw`, ready to change and give back |
| `checked`, `sound` | `check` | how many figures were measured, and how many have no finding |
| `figures` | `check` | each as `{file, drawn, width, height, findings}`; `drawn` is `figure` or `hand` |
| `notes` | all | what was done, in a sentence; for `draw`, the Markdown line again |

## Refusals

| Kind | When |
| --- | --- |
| `input` | a required field left out; words that do not fit, with a length that does; too many boxes, panels, lines or lanes; an arrow that names no box, crosses another or runs through a box; a `same` between boxes that are not neighbours; a bar too short for its label, with the `end` that holds it; a name that is taken without `replace`; a slug that is not one; a folder with no `public/`; on `read`, a figure that is not there or was drawn by hand |
| `call` | a `draw` while a plan is made |
| `device` | the file could not be written, or did not read back as it was written (it is then taken away, and a figure it replaced is put back) |

Every refusal is one sentence that ends with what to change. A refused `draw` writes nothing.

## How a description becomes a figure

`Figures.draw(_:in:)` in FigureCore, step by step:

1. **Whole** (`FigureDraft.spec`). Every missing field is named in one sentence.
2. **Where** (`Figures.target`). `public/blog-assets/<slug>/NN-name.svg`: the number of the figure of that name when
   `replace` is said, else the next free one.
3. **Measure** (`FigureMeasure`). A run of words is as wide as CoreText sets it in the widest font of its CSS stack
   that this Mac has, so the figure holds in whichever of them a reader's browser picks.
4. **Fit** (`FigureFit`). One line at the full size; then smaller, a fifth of a pixel at a time, down to a floor;
   then on two lines where the part allows it; then refused. The length a refusal names is found by fitting the
   words' own beginning, so a length it names is one that draws.
5. **Place** (`FlowLayout`, `CompareLayout`, `CodeLayout`, `LanesLayout`). Boxes of one row share a height and are
   centred; arrows run between the edges of the boxes they join. An arrow with a box in its way goes round along the
   card's side when it joins the last (or the first) boxes of two rows, and is refused otherwise. Arrows that would
   cross are refused with the boxes to swap.
6. **Check** (`FigureScene.problems`). Every box inside the card and clear of the others, every word inside its box
   and clear of the others, no arrow through a box or a word. A figure with a problem is refused before it is written.
7. **Write** (`FigureSVG`). One skeleton: root with `viewBox`, `width`, `height`, `role="img"` and `aria-label`;
   `<title>`; `<desc>`; the description as JSON in `<metadata id="figure-spec">`; three font classes; the card; the
   marks. Text is XML-escaped and numbers are written to a tenth. No script and no link out of the file.
8. **Read back** (`FigureFile`). The file is opened again, parsed, and measured: its description must be the one
   given and it must have no finding. If not, it is taken away and the call is refused as `device`.

The same description always gives the same file.

`check` holds a hand-drawn figure to what any picture on a page owes its reader: a `role="img"`, a name (`aria-label`
or `<title>`), a size, a `viewBox` that agrees with it, well-formed XML, and words inside the picture where they can
be measured (text with a size and a font class). A figure that `figure` drew is held to the palette as well.

## The command

```
figure draw <spec.json> [--directory <site>] [--replace]
figure read <figure.svg>
figure check <folder>
```

`spec.json` is the JSON a `draw` call gives. `draw` prints the file, its size and the Markdown line; `read` prints
the description as JSON; `check` prints each figure with its findings. Exit 0 when done (for `check`, when every
figure is sound), 1 when refused or a figure has findings, 2 when the command itself is wrong.

## Tests

```
swift test
FIGURE_BUILD=1 swift test --filter FigureBuildTests
```

`FigureCoreTests` draws invented figures (`Tests/FigureTestSupport`) into a temporary folder:

- measuring and fitting: sizes, wrapping, the floor;
- each layout at every width: soundness, rows and columns, arrow tips on box edges, labels clear of everything;
- the skeleton, escaping, numbers to a tenth, the same file twice;
- numbering, `replace`, names;
- every refusal with its fix, and that the length a refusal names draws;
- reading back, a hand-drawn figure, `check`'s findings.

`FigureAgentTests` covers:

- the record, the declaration (`AgentActionCheck.problems(of:)` is empty) and the schema;
- `draw`, `read` and `check` through `AnyAgentPackage`, the action by phase, a description read and drawn again;
- the refusals: a `draw` while a plan is made, missing fields, words that do not fit, a folder that is no site.

`FigureBuildTests` (gated: a build takes a minute) installs the package with Granite's `AgentInstaller` into a
temporary shelf and calls the runner over the wire: its entry, a `draw`, a `read` through the described package, the
phase default, and refusals.

Nothing of a person's is read.
