import VertepLean.WellFormed
import Harel.Core
import Harel.Tape
import Harel.Scxml

/-!
# The hareL4 bridge

`Vertep.Chart.toHarel` translates a Vertep chart to a hareL4 chart over the Tape datamodel of the
chart's datamodel language, under `Variant.appendixD` (design R3 of change `hareL4-rebase`). It
builds what hareL4's SCXML import builds from the document vertep's writer prints, except that
hareL4 must ask the Tape the questions the Rust core asked:

* expressions and locations are kept as their source text (the Tape datamodel's `Expr` and `Loc`
  are `String`);
* an attribute pair such as `event` / `eventexpr` becomes a `LitOrExpr`, and `id` /
  `idlocation` an `IdSpec`;
* the body of `<data>`, `<assign>`, `<send>` and `<donedata>` content is passed verbatim as
  text: hareL4 hands markup to the datamodel as text anyway, but renders it again (trimmed, with
  `>` unescaped), while the Tape records the text Rust handed over;
* the body of an `<invoke>`'s `<content>` is markup (parsed when it begins with `<` and parses
  as XML in the SCXML namespace, else one text node), since vertep and hareL4 both pass an
  inline child document on without asking the datamodel;
* an element extension is parsed into an `XNode`; one that does not parse is kept as text, which
  hareL4's `Extension.wf` rejects, so the chart is refused rather than changed;
* the extensions of executable content other than `<send>` are dropped: hareL4's actions do not
  carry them and the semantics ignores them;
* a `<script>` without a body (an unresolved `src`) is left out, as vertep runs nothing for it.

`Vertep.Chart.toWFChart` checks hareL4's `WellFormed` of the translation with hareL4's proven
decision procedure. hareL4 checks more than Vertep's `WellFormed`: state and data ids are XML
`NCName`s, event names are not empty, and extensions are in a foreign namespace and well formed.
The theorem that Vertep's `WellFormed` with those rules gives hareL4's `WellFormed` of the
translation is task 2.2 of change `hareL4-rebase`.
-/

namespace Vertep.Bridge

open Harel.Core

/-- The Tape datamodel a Vertep chart runs under: the language is its `datamodel` attribute. -/
abbrev Dm (c : Vertep.Chart) : Harel.Core.Datamodel := Harel.Tape.Tape c.datamodel

/-- The variant vertep's charts run under (design R3). -/
def variant : Variant := .appendixD

/-- Whether text looks like XML markup (it begins, after white space, with `<`). -/
def looksLikeMarkup (s : String) : Bool :=
  match (s.toList.dropWhile Harel.Xml.isWs) with
  | '<' :: _ => true
  | _ => false

/-- The children of inline markup, read as the children of an SCXML element (unprefixed names
are in the SCXML namespace unless the markup declares otherwise). `none` when the text is not
markup or does not parse. -/
def markupKids (s : String) : Option (List XNode) :=
  if looksLikeMarkup s then
    match Harel.Xml.parse s!"<content xmlns=\"{scxmlNs}\">{s}</content>" with
    | .ok (.elem _ _ _ kids) =>
      if kids.any (fun k => match k with | .elem .. => true | .text _ => false) then
        some (Harel.Scxml.ofXmlList kids)
      else none
    | _ => none
  else none

variable {lang : String}

/-- The body of an `<invoke>`'s inline content, which vertep passes on without asking the
datamodel: markup when it parses as markup, else one text node of markup, which hareL4 passes on
the same way. -/
def inlineDocument (s : String) : Harel.Core.Content (Harel.Tape.Tape lang) :=
  match markupKids s with
  | some ns => .markup ns
  | none => .markup [.text s]

/-- `<content>`: its `expr`, else its body, made by `body`. -/
def contentWith (body : String → Harel.Core.Content (Harel.Tape.Tape lang)) (c : Vertep.Content) :
    Harel.Core.Content (Harel.Tape.Tape lang) :=
  match c.expr with
  | some e => .expr e
  | none => body (c.body.getD "")

/-- Whether a `<content/>` has neither `expr` nor a body. vertep makes no datamodel request for
it (a `<send>` has no data, a done event's data stays undefined); hareL4 reads it as the empty
string, so the bridge leaves it out (change `hareL4-rebase`, task 2.4). -/
def emptyContent (c : Vertep.Content) : Bool := c.expr.isNone && c.body.isNone

/-- `<content>` whose body the datamodel reads: the body is text. -/
def content (c : Vertep.Content) : Harel.Core.Content (Harel.Tape.Tape lang) :=
  contentWith .text c

/-- An attribute given literally or as an expression. -/
def litOrExpr (lit : Option String) (expr : Option Vertep.Expr) :
    Option (LitOrExpr (Harel.Tape.Tape lang)) :=
  match lit, expr with
  | some s, _ => some (.lit s)
  | none, some e => some (.expr e)
  | none, none => none

/-- An `id` / `idlocation` pair. -/
def idSpec (lit : Option String) (loc : Option Vertep.Expr) : IdSpec (Harel.Tape.Tape lang) :=
  match lit, loc with
  | some s, _ => .lit s
  | none, some l => .loc l
  | none, none => .none

/-- An extension. An element is parsed into an `XNode`; one that does not parse is kept as text,
which `Extension.wf` rejects. -/
def extension (x : Vertep.Extension) : Harel.Core.Extension :=
  { ns := x.ns, name := x.localName, position := x.position,
    value := match x.value with
      | .attribute v => .attr v
      | .element xml =>
        match Harel.Xml.parse xml with
        | .ok t => .elem (Harel.Scxml.ofXml t)
        | .error _ => .elem (.text xml) }

/-- `<param>`: its `expr`, else its `location`. -/
def param (p : Vertep.Param) : Harel.Core.Param (Harel.Tape.Tape lang) :=
  { name := p.name,
    value := match p.expr, p.location with
      | some e, _ => .inl e
      | none, some l => .inr l
      | none, none => .inl "" }

/-- `<send>`, with the extensions of its element. -/
def send (s : Vertep.Send) (xs : List Vertep.Extension) : Harel.Core.Send (Harel.Tape.Tape lang) :=
  { event := litOrExpr s.event s.eventexpr, target := litOrExpr s.target s.targetexpr,
    type := litOrExpr s.type s.typeexpr, id := idSpec s.id s.idlocation,
    delay := litOrExpr s.delay s.delayexpr, namelist := s.namelist,
    params := s.params.map param, content := s.content.filter (!emptyContent ·) |>.map content,
    extensions := xs.map extension }

mutual
/-- One executable content element. -/
def exec : Vertep.Exec → Action (Harel.Tape.Tape lang)
  | .mk k xs => execKind k xs
/-- One executable content element, by kind, with the extensions of its element. -/
def execKind : Vertep.ExecKind → List Vertep.Extension → Action (Harel.Tape.Tape lang)
  | .raise e, _ => .raise e
  | .send s, xs => .send (send s xs)
  | .cancel a b, _ => .cancel ((litOrExpr a b).getD (.lit ""))
  | .log l e, _ => .log l e
  | .assign loc e c, _ =>
    .assign loc (match e, c with
      | some e, _ => .expr e
      | none, some c => .text c
      | none, none => .text "")
  | .script s, _ => .script (s.body.getD "")
  | .if_ bs, _ => .cond (branches bs)
  | .foreach a item idx body, _ => .foreach a item idx (block body)
  | .extension x, _ => .foreign (extension x)
/-- A block of executable content. A `<script>` without a body (its `src` unresolved) does
nothing in vertep and is left out. -/
def block : List Vertep.Exec → List (Action (Harel.Tape.Tape lang))
  | [] => []
  | .mk (.script ⟨_, none⟩) _ :: es => block es
  | e :: es => exec e :: block es
/-- The branches of an `<if>` as clauses. -/
def branches : List (Option Vertep.Expr × List Vertep.Exec) → List (Clause (Harel.Tape.Tape lang))
  | [] => []
  | (g, b) :: bs => .mk g (block b) :: branches bs
end

/-- A transition. -/
def transition (t : Vertep.Transition) : Harel.Core.Transition (Harel.Tape.Tape lang) :=
  { events := t.events, cond := t.cond, targets := t.targets, internal := t.type == .internal,
    body := block t.body, extensions := t.extensions.map extension }

/-- A `<data>` item. -/
def data (d : Vertep.Data) : DataDecl (Harel.Tape.Tape lang) :=
  { id := d.id, expr := d.expr, src := d.src, content := d.content.map .text,
    extensions := d.extensions.map extension }

/-- `<donedata>`. -/
def doneData (d : Vertep.DoneData) : Harel.Core.DoneData (Harel.Tape.Tape lang) :=
  { content := d.content.filter (!emptyContent ·) |>.map content, params := d.params.map param }

/-- `<invoke>`. -/
def invoke (v : Vertep.Invoke) : Harel.Core.Invoke (Harel.Tape.Tape lang) :=
  { type := litOrExpr v.type v.typeexpr, src := litOrExpr v.src v.srcexpr,
    id := idSpec v.id v.idlocation, namelist := v.namelist, params := v.params.map param,
    content := v.content.filter (!emptyContent ·) |>.map (contentWith inlineDocument), autoforward := v.autoforward,
    finalize := block v.finalize, extensions := v.extensions.map extension }

/-- The element of a state as a hareL4 kind. -/
def kind : StateElement → Kind
  | .state => .state
  | .parallel => .parallel
  | .final => .final
  | .history .shallow => .history false
  | .history .deep => .history true

/-- The initial state of a state: its `<initial>` element, else its `initial` attribute. -/
def initial (attr : List String) : Option Vertep.Initial → Option (Harel.Core.Initial (Harel.Tape.Tape lang))
  | some i => some (.elem i.transition.targets (block i.transition.body) (i.extensions.map extension))
  | none => if attr.isEmpty then none else some (.attr attr)

mutual
/-- A state and its descendants. -/
def state : Vertep.State → Harel.Core.State (Harel.Tape.Tape lang)
  | .mk id _ el ini iniEl cs ts en ex ds vs dd xs =>
    .mk id (kind el) (initial ini iniEl) (ts.map transition) (en.map block) (ex.map block)
      (states cs) (ds.map data) (vs.map invoke) (dd.map doneData) (xs.map extension)
/-- A list of sibling states. -/
def states : List Vertep.State → List (Harel.Core.State (Harel.Tape.Tape lang))
  | [] => []
  | s :: ss => state s :: states ss
end

end Vertep.Bridge

namespace Vertep.Chart

open Harel.Core Vertep.Bridge

/-- The hareL4 chart of a Vertep chart, over the Tape datamodel of its language, under
`Variant.appendixD`. -/
-- @tg: implements:: [[openspec:formal-model#hareL4 Bridge]]
def toHarel (c : Vertep.Chart) : Harel.Core.Chart (Dm c) :=
  { name := c.name, initial := c.initial,
    binding := match c.binding with | .early => .early | .late => .late,
    variant := Bridge.variant, data := c.data.map Bridge.data,
    script := c.script.bind (·.body), states := Bridge.states c.states,
    extensions := c.extensions.map Bridge.extension }

/-- The translation as a well-formed hareL4 chart, or the reason it is refused. -/
def toWFChart (c : Vertep.Chart) : Except String (WFChart (Dm c)) :=
  if h : Harel.Core.WellFormed c.toHarel then .ok ⟨c.toHarel, h⟩
  else .error "the chart's translation to hareL4 is not well formed"

end Vertep.Chart
