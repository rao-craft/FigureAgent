# FigureAgent

Draw a diagram for a post by saying what is in it. You give `figure` a title, a few boxes and the arrows between
them, and one of four layouts. It measures every word with the fonts on your Mac, places every box and arrow itself,
and writes one SVG into your site's `public/blog-assets/<post>/`. It answers the Markdown line that puts the figure
in the post. It needs no model, uses no internet, and keeps nothing.

A model cannot see a picture, so a diagram it writes as raw SVG overlaps and runs off the page without its knowing.
With `figure` the model (or you) says what, never where: no call carries a coordinate.

## Where you use it

- **In a chat or a build.** Ask for it by name, or let Craft's model call it while it works on a post:

```
$figure a flow for my-post: send, reduce, state
$figure check my-post
```

- **While a plan is made.** `read` and `check` work in every phase. `draw` writes a file, so it is refused until the
  plan is carried out: the figure goes in the plan as a step.
- **By hand, in a terminal.** The package builds a `figure` command that takes the same JSON:

```
figure draw <spec.json> [--directory <site>] [--replace]
figure read <figure.svg>
figure check <folder>
```

## The four layouts

Each call gives `slug` (the post), `name` (the file's name, without a number), `layout`, `title`, `alt` (one sentence
for a reader who cannot see the figure) and `boxes`. Everything else is optional.

**`flow`**: steps, top to bottom. Boxes that share a `row` sit side by side.

```json
{"slug":"my-post","name":"path-of-a-send","layout":"flow","title":"The Path of a Send",
 "alt":"A send passes through reduce to the state",
 "boxes":[{"id":"send","code":"send(payload)","tone":"quiet"},
          {"id":"reduce","label":"Reduce","note":"your function","tone":"accent"},
          {"id":"state","label":"State","tone":"result"}],
 "arrows":[{"from":"send","to":"reduce"},{"from":"reduce","to":"state","label":"always"}]}
```

**`compare`**: two or more things with the same shape, in columns. Each box names its column in `group`.

```json
{"slug":"my-post","name":"reducer-and-agent","layout":"compare","title":"The Same Shape, Twice",
 "alt":"A reducer and an agent each take one value in and run one function",
 "boxes":[{"id":"p","group":"Reducer","label":"Payload"},{"id":"r","group":"Reducer","label":"Reduce"},
          {"id":"i","group":"Agent","label":"Input"},{"id":"n","group":"Agent","label":"Run"}],
 "arrows":[{"from":"p","to":"r"},{"from":"i","to":"n"},{"from":"p","to":"i","kind":"same"}]}
```

**`code`**: panels of code side by side, for a before and an after. Each box gives its `lines`.

```json
{"slug":"my-post","name":"uikit-to-swiftui","layout":"code","title":"Two Lines, Then One",
 "alt":"A text field set up in UIKit beside the same field declared in SwiftUI",
 "boxes":[{"label":"UIKit","lines":["let field = UITextField()","view.addSubview(field)"]},
          {"label":"SwiftUI","tone":"accent","lines":["TextField(\"Name\", text: $name)"],"note":"views within views"}]}
```

**`lanes`**: what happens over time. Each box is a lane, and its `bars` run from `start` to `end` on a scale of 0 to
100. An arrow with `at` marks a moment across every lane.

```json
{"slug":"my-post","name":"a-second-send","layout":"lanes","width":"wide","title":"A Second Send, While One Runs",
 "alt":"One lane: the second send is dropped while the first run finishes",
 "boxes":[{"label":".drop","note":"ignore this send",
           "bars":[{"label":"run A","start":0,"end":80},{"label":"B, dropped","start":35,"end":55,"tone":"quiet"}]}],
 "arrows":[{"at":35,"label":"second send"}]}
```

## What you get

- **One file, numbered.** `public/blog-assets/<slug>/NN-name.svg`, with the next free two-digit number.
- **The line that places it.** `![alt](/blog-assets/<slug>/NN-name.svg "float-right")` for a figure 320 wide, which
  floats beside the text; a `medium` (440) or `wide` (640) figure stands in the column and gets no float.
- **One look.** A paper card with a serif title, ink boxes, gold for the part the figure is about (`accent`), green
  for what comes out (`result`), red for what goes wrong (`alert`) and a dashed outline for what is optional
  (`quiet`). Every figure keeps to one small palette, so a page shown in the dark can invert it.
- **A refusal you can act on.** Words that do not fit are shrunk a little, then wrapped, then refused before anything
  is written, with a length that does fit:

```
The label of box `reduce` ("Reduce the payload into the next state") is 38 characters and about 22 fit
at `float`: shorten it to about 22 characters, give the box a row of its own or use a wider `width`.
```

- **A figure you can change.** The description is kept inside the file. `read` gives it back, and `draw` with
  `"replace": true` draws it again under the same number.
- **A second measurement.** After it writes a figure, `figure` opens the file, parses it and measures it again.
  `check` does the same for every figure of a post, including ones drawn by hand.

## What it does not do

- It does not draw anything outside its four layouts. An illustration, a chart or a figure with its own composition
  stays hand-made; `check` still measures it.
- It does not draw arrows that cross each other or run through a box. It says which boxes to swap.
- It does not wrap a line of code. A line that is too long is refused with the length that fits.
- It does not write over a figure unless the call says `replace`.
- It does not edit the post. It answers the Markdown line, and the writer places it.
- It does not send anything off your Mac.

## Get it

In Craft, open the Agent Store and Get `figure`. Or, from a copy of this folder, run `craft agents add <the folder>`,
or `craft agents add https://github.com/rao-craft/FigureAgent.git`. Then say `$figure` in a request.

To use the command without Craft: `swift build -c release`, then `.build/release/figure`.

## Requirements

- A Mac on macOS 14 or later.
- A site that keeps its pictures under `public/`, such as a Next.js site.
- Calling it without `$figure` in a question or while a plan is written needs a Craft whose engine reads an agent's
  phases.
- MIT licensed.

## For developers

What a call takes and answers, every limit, and how to test it are in the [reference](Docs/Reference.md). The layout,
measuring and SVG writing are a library of their own, `FigureCore` (no Granite), so they can be lifted into anything
else. The agent standard it follows is [Schema/Figure.md](Schema/Figure.md).
