@moduledoc """
awase (合わせ) — keys, blue's awase: modal key bindings an app declares
and its operator overrides entry by entry. A key is modifiers plus a
named key ("C-r", "cmd+space", "Escape", "z"); a gesture is one key or a
sequence ("z z", or the vim shorthand "zz") finished within a timeout.
A mode binds gestures to the app's typed actions and held keys to its
intents. Every entry carries a rank — builtin, package, distribution,
operator — and the highest rank holds each gesture (Banzuke): an
operator rebinds or unbinds one key and leaves the rest standing. An
entry naming an action the app does not declare is refused alone and
recorded; its siblings stand. load layers the app's default under
/etc/<app>/keys.tlisp and the operator's keys.tlisp the settei way.

    press(keymap([layer(:builtin, "(mode normal (bind \\"zz\\" home))")], %w[home], []), "normal", nil, key_of("z"), 0)[:action].nil?

    key_of("esc") #=> key_of("Escape")
"""

use("jisho", [:get_any])
use("kyohi", [:raised])
use("retsu", [:find_first])
use("settei", %i[file_doc named_layers])

@doc """
ranks: the closed set of ranks, lowest first.

    ranks() == %i[builtin package distribution operator]
"""
def ranks()
  %i[builtin package distribution operator]
end

def rank_index(r)
  find_first((i) -> ranks[i] == r, range(0, count(ranks)))
end

def aliases()
  {
    "esc" => "Escape",
    "escape" => "Escape",
    "space" => "Space",
    "spc" => "Space",
    "enter" => "Enter",
    "return" => "Enter",
    "ret" => "Enter",
    "tab" => "Tab",
    "backspace" => "Backspace",
    "bs" => "Backspace",
    "delete" => "Delete",
    "up" => "ArrowUp",
    "down" => "ArrowDown",
    "left" => "ArrowLeft",
    "right" => "ArrowRight",
    "arrowup" => "ArrowUp",
    "arrowdown" => "ArrowDown",
    "arrowleft" => "ArrowLeft",
    "arrowright" => "ArrowRight",
    "shift" => "Shift",
    "ctrl" => "Control",
    "control" => "Control",
    "alt" => "Alt",
    "opt" => "Alt",
    "option" => "Alt",
    "cmd" => "Super",
    "super" => "Super",
    "meta" => "Super"
  }
end

def mod_names()
  {
    "c" => "ctrl",
    "ctrl" => "ctrl",
    "control" => "ctrl",
    "m" => "alt",
    "alt" => "alt",
    "opt" => "alt",
    "option" => "alt",
    "d" => "cmd",
    "cmd" => "cmd",
    "super" => "cmd",
    "meta" => "cmd",
    "s" => "shift",
    "shift" => "shift"
  }
end

def key_name(text)
  hit = get_any(aliases, [downcase(text)])
  if hit != nil
    hit
  elsif count(text) == 1
    downcase(text)
  else
    text
  end
end

def mod_name(text)
  m = get_any(mod_names, [downcase(text)])
  if m.nil?
    raise(:unknown_modifier, join([text, " is not a modifier"], ""))
  else
    m
  end
end

def sorted_mods(ms)
  filter((m) -> member?(m, ms), %w[ctrl alt cmd shift])
end

@doc """
key_of: a key's text as {key:, mods:} — "C-r" and "ctrl+r" are the same
key; names are case-blind and aliased ("esc" is Escape).

    key_of("C-r") == key_of("ctrl+r")

    key_of("esc") #=> key_of("Escape")
"""
def key_of(text)
  if count(text) > 1 and contains?(text, "+")
    parts = split(text, "+")
    n = count(parts)
    {
      key: key_name(parts[n - 1]),
      mods: sorted_mods(map(mod_name, take(n - 1, parts)))
    }
  else
    prefixed(text, [])
  end
end

def prefixed(text, mods)
  cs = chars(text)
  if count(cs) > 2 and cs[1] == "-"
    prefixed(join(drop(2, cs), ""), append(mods, [mod_name(cs[0])]))
  else
    {key: key_name(text), mods: sorted_mods(mods)}
  end
end

def known_name?(text)
  get_any(aliases, [downcase(text)]) != nil
end

@doc """
gesture_of: a gesture's text as its keys — space-separated, or a run of
plain letters read vim's way ("zz" is z then z).

    count(gesture_of("zz")) == 2

    gesture_of("z z") #=> gesture_of("zz")
"""
def gesture_of(text)
  tokens = filter((t) -> t != "", split(text, " "))
  if count(tokens) == 1 and
      count(text) > 1 and
      not known_name?(text) and
      not contains?(text, "-") and
      not contains?(text, "+") and
      downcase(text) == text
    map(key_of, chars(text))
  else
    map(key_of, tokens)
  end
end

@doc """
event_key: a window's key event as a key — the key's name and the
modifiers held; shift is folded into a letter, not kept beside it.

    event_key("Z", {"shift" => true}) == key_of("z")
"""
def event_key(name, mods)
  k = key_name(name)
  held = filter(
    (m) -> mods != nil and get_any(mods, [m]) == true,
    %w[ctrl alt cmd shift]
  )
  kept = if count(k) == 1
    filter((m) -> m != "shift", held)
  else
    held
  end
  {key: k, mods: sorted_mods(kept)}
end

@doc """
layer: one ranked source of a keymap — its rank and its tatara-lisp text.

    layer(:operator, "")[:rank] == :operator
"""
def layer(rank, text)
  if rank_index(rank).nil?
    raise(:unknown_rank, join([to_s(rank), " is not a rank"], ""))
  else
    {rank:, forms: read_forms(text)}
  end
end

def entries_of(l)
  reduce(
    fn(acc, f)
      if to_s(f[0]) != "mode"
        append(
          acc,
          [{refused: join(["a keymap holds modes, not ", to_s(f[0])], "")}]
        )
      else
        mode = to_s(f[1])
        append(
          acc,
          map(
            fn(b)
              {
                mode:,
                kind: to_s(b[0]),
                gesture: gesture_of(b[1]),
                target: if count(b) > 2
                  to_s(b[2])
                end,
                rank: l[:rank]
              }
            end,
            filter((x) -> not keyword?(x) and list?(x), drop(2, f))
          )
        )
      end
    end,
    [],
    l[:forms]
  )
end

def why_not(e, actions, intents)
  if e[:refused] != nil
    e[:refused]
  elsif e[:kind] == "bind" and not member?(e[:target], actions)
    join(
      [
        "mode ",
        e[:mode],
        " binds ",
        e[:target],
        ", which the app does not declare"
      ],
      ""
    )
  elsif e[:kind] == "hold" and not member?(e[:target], intents)
    join(
      [
        "mode ",
        e[:mode],
        " holds ",
        e[:target],
        ", which the app does not declare"
      ],
      ""
    )
  elsif not member?(e[:kind], %w[bind hold unbind])
    join(["a mode holds bind, hold and unbind, not ", e[:kind]], "")
  end
end

def same_slot?(a, b)
  a[:mode] == b[:mode] and
    a[:gesture] == b[:gesture] and
    (a[:kind] == "unbind" or b[:kind] == "unbind" or a[:kind] == b[:kind])
end

def standing(entries)
  reduce(
    fn(acc, e)
      rivals = filter((x) -> same_slot?(x, e), acc)
      beaten = any?((x) -> rank_index(x[:rank]) > rank_index(e[:rank]), rivals)
      if beaten
        acc
      else
        append(filter((x) -> not same_slot?(x, e), acc), [e])
      end
    end,
    [],
    entries
  )
end

@doc """
keymap: the layers adjudicated into the keymap — per mode and gesture
the highest rank holds (a later entry of the same rank replaces an
earlier one), an unbind holds its gesture empty, and each entry naming
an undeclared action or intent is refused alone into :refused.

    keymap([layer(:builtin, "(mode n (bind \\"x\\" boom))")], [], [])[:refused] != []
"""
def keymap(layers, actions, intents, timeout_ms?)
  all = reduce((acc, l) -> append(acc, entries_of(l)), [], layers)
  refused = filter(
    (w) -> w != nil,
    map((e) -> why_not(e, actions, intents), all)
  )
  good = filter((e) -> why_not(e, actions, intents).nil?, all)
  {
    entries: filter((e) -> e[:kind] != "unbind", standing(good)),
    refused:,
    timeout_ms: if timeout_ms.nil?
      1000
    else
      timeout_ms
    end
  }
end

def binds(km, mode)
  filter((e) -> e[:mode] == mode and e[:kind] == "bind", km[:entries])
end

def starts?(g, seq)
  count(g) > count(seq) and take(count(seq), g) == seq
end

@doc """
press: one key pressed in a mode — answers the action a finished gesture
makes (nil while a longer one may follow) and the pending keys with
their time. A pending sequence older than the keymap's timeout is
dropped; a key that continues nothing starts over on its own.

    press(keymap([], [], []), "normal", nil, key_of("q"), 0)[:pending].nil?
"""
def press(km, mode, pending, key, now)
  live = if pending.nil? or now - pending[:at] > km[:timeout_ms]
    []
  else
    pending[:keys]
  end
  seq = append(live, [key])
  bs = binds(km, mode)
  exact = find_first((b) -> b[:gesture] == seq, bs)
  longer = find_first((b) -> starts?(b[:gesture], seq), bs)
  if exact != nil
    {action: exact[:target], pending: nil}
  elsif longer != nil
    {action: nil, pending: {keys: seq, at: now}}
  elsif count(live) > 0
    press(km, mode, nil, key, now)
  else
    {action: nil, pending: nil}
  end
end

@doc """
intents_of: the intents the held keys make in a mode, once each, in the
keymap's order. A hold matches the key alone: modifiers held with it do
not change what is held.

    intents_of(keymap([], [], []), "walk", []) == []
"""
def intents_of(km, mode, held)
  reduce(
    fn(acc, e)
      if e[:mode] == mode and
          e[:kind] == "hold" and
          member?(e[:gesture][0][:key], map((k) -> k[:key], held)) and
          not member?(e[:target], acc)
        append(acc, [e[:target]])
      else
        acc
      end
    end,
    [],
    km[:entries]
  )
end

@doc """
load: an app's keymap — its default as the builtin layer, then
/etc/<app>/keys.tlisp and the operator's keys.tlisp (<APP>_KEYS, else
XDG, else ~/.config) as settei finds them.

    count(load("zz-no-such-app", "", [], [])[:entries]) == 0
"""
def load(app, default_text, actions, intents)
  files = map(
    (r) -> {rank: r[:rank], forms: file_doc(r[:path], :tlisp)},
    named_layers(app, "keys", "tlisp")
  )
  keymap(append([layer(:builtin, default_text)], files), actions, intents)
end

def demo()
  layer(
    :builtin,
    join(
      [
        "(mode normal (bind \"zz\" home) (bind \"f\" frame) (bind \"Escape\" normal))",
        "(mode walk (bind \"Escape\" normal) (hold \"w\" forward) (hold \"Shift\" run))"
      ],
      line_break
    )
  )
end

test "key spellings meet: C-r, ctrl+r, esc and Escape"
  assert key_of("C-r") == {key: "r", mods: ["ctrl"]}
  assert key_of("cmd+shift+P") == {key: "p", mods: %w[cmd shift]}
  assert key_of("esc") == key_of("Escape")
  assert gesture_of("z z") == gesture_of("zz")
  assert count(gesture_of("Escape")) == 1
end

test "zz waits for its second z, and a stale z is dropped"
  km = keymap([demo], %w[home frame normal], %w[forward run])
  first = press(km, "normal", nil, key_of("z"), 0)
  assert first[:action].nil?
  assert press(km, "normal", first[:pending], key_of("z"), 400)[:action] ==
    "home"
  assert press(km, "normal", first[:pending], key_of("z"), 5000)[:action].nil?
  assert press(km, "normal", first[:pending], key_of("f"), 400)[:action] ==
    "frame"
end

test "the operator rebinds and unbinds one key; the rest stand"
  op = layer(:operator, "(mode normal (bind \"g g\" home) (unbind \"f\"))")
  km = keymap([demo, op], %w[home frame normal], %w[forward run])
  assert get(
    press(
      km,
      "normal",
      press(km, "normal", nil, key_of("g"), 0)[:pending],
      key_of("g"),
      10
    ),
    :action
  ) == "home"
  assert press(km, "normal", nil, key_of("f"), 0)[:action].nil?
  assert press(km, "normal", nil, key_of("Escape"), 0)[:action] == "normal"
end

test "a lower rank cannot take a key a higher rank holds"
  op = layer(:operator, "(mode normal (bind \"f\" home))")
  pkg = layer(:package, "(mode normal (bind \"f\" normal))")
  km = keymap([demo, op, pkg], %w[home frame normal], [])
  assert press(km, "normal", nil, key_of("f"), 0)[:action] == "home"
end

test "an undeclared action is refused alone; its siblings stand"
  bad = layer(:operator, "(mode normal (bind \"q\" explode) (bind \"h\" home))")
  km = keymap([demo, bad], %w[home frame normal], %w[forward run])
  assert count(km[:refused]) == 1
  assert press(km, "normal", nil, key_of("h"), 0)[:action] == "home"
end

test "held keys make intents; shift folds into a letter"
  km = keymap([demo], %w[home frame normal], %w[forward run])
  held = [
    event_key("W", {"shift" => true}),
    event_key("Shift", {"shift" => true})
  ]
  assert intents_of(km, "walk", held) == %w[forward run]
  assert raised(() -> layer(:root, "")) == :unknown_rank
end

test "a long key name stands as written and an unknown modifier is refused"
  assert key_of("PageUp") == {key: "PageUp", mods: []}
  assert key_of("Z") == {key: "z", mods: []}
  assert raised(() -> key_of("hyper+r")) == :unknown_modifier
end

test "a form that is not a mode, and an undeclared intent, are refused alone"
  odd = layer(
    :operator,
    "(theme dark) (mode walk (hold \"q\" fly) (hold \"w\" forward))"
  )
  km = keymap([demo, odd], %w[home frame normal], %w[forward run], 250)
  assert count(km[:refused]) == 2
  assert km[:timeout_ms] == 250
  wrong = keymap(
    [layer(:operator, "(mode normal (press \"x\" home))")],
    ["home"],
    []
  )
  assert wrong[:refused] == ["a mode holds bind, hold and unbind, not press"]
  assert intents_of(km, "walk", [event_key("w", {})]) == ["forward"]
end

test "load layers the app's default under files no one wrote"
  km = load(
    "awase-no-such-app",
    "(mode normal (bind \"h\" home))",
    ["home"],
    []
  )
  assert km[:refused] == []
  assert press(km, "normal", nil, key_of("h"), 0)[:action] == "home"
end
