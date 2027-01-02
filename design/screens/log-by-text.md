---
title: Log by text (in the Add time window)
status: draft-2 (accepted; the owner's answers of 2026-12-24 applied)
date: 2026-12-24
slice: LT4 (`docs/specs/phase-2-plan.md`), over LT1's reading, LT3's call and the shipped Add time window
artboards:
  [
    mockups/LogText.dc.html,
    mockups/LogText-Reading.dc.html,
    mockups/LogText-Rows.dc.html,
    mockups/LogText-Night.dc.html,
    mockups/LogText-Failed.dc.html,
    mockups/LogText-Kept.dc.html,
    mockups/LogText-Setup.dc.html,
    mockups/LogText-Rows-RU.dc.html,
    mockups/LogText-Failed-RU.dc.html,
  ]
related: ["[[add-time]]", "[[time]]", "[[settings]]"]
---

# Log by text (draft-2)

The owner keeps his evenings and early mornings without the phone. In the morning he tells that stretch in one paragraph; a model finds the words, code computes and checks every value, he confirms. **It is the Add time window** (`add-time.md`): the same sheet, the same rows, refusals, total, ⌘↩ and ⌘Z. This note says only what the text adds. It replaces `add-time.md`'s paragraph "Room for Log by text".

Each artboard has a `-Dark` twin. Every name, text and number is invented (`demo-data.md` § Log by text).

It relies on LT3a (PR #123): the capture and its kept reply, `LogByTextFlow`, `AIFailure`, the 7 days of a read text and the newest 20, and the spec's LT4 without a YAML line to add. This note merges after it.

## The idea in five lines

1. **A right row is words, not a form.** Read rows have no boxes until one has the keyboard. Eight right rows look like eight lines of a note.
2. **A dotted underline means "read with an assumption".** It stands under the exact value to look at (a time, a line, a name), not under the row.
3. **Two marks in the left margin, by shape, never by colour:** `●` to answer (blocks ⌘↩), `○` to look at (stored as read). No mark: nothing to do.
4. **The text becomes a three-line strip after Read** and scrolls by itself to the words of the chosen row.
5. **The accent button is always the next step:** Read, then Confirm. After a failure it is the one action that helps.

## Layout (sheet 720 × 600, as Add time)

1. **Header** (48): the day stepper shows where the day comes from: `From the text` before Read, `Thu 4 Feb · from the text` after it, the day alone once the owner sets it with ⌘[ ⌘]. His choice, before or after Read, replaces the text's day; the rows follow at once.
2. **Day band** (32): before Read, `The day comes from the text when it is read · ⌘[ ⌘] sets it here instead`. After Read, the evening's day in one line, as LT2c-2 builds it, with `Whole day ⌘E`. **From Read on the strip of LT2c-4 is not shown:** the rows say their own gaps and overlaps, and the height goes to them. Before Read it stays, so nothing moves with the first letter.
3. **The text**
   - **Before Read** (`LogText`): a field that takes the free height, about 12 lines, then scrolls inside itself. Under it one line on the left, `Read ⇧⌘↩` on the right.
   - **After Read** (`LogText-Rows`): a strip of three lines, read-only. Above it `Read by the assistant · api.anthropic.com`, then `Edit Text ⌥⌘E` and `Discard ⇧⌘⌫`. A 4,000-character text takes the same three lines as a short one, so the rows never move.
   - `Edit Text` opens the field again over the rows. The rows wait underneath; Esc returns to them unchanged. Reading an edited text replaces the rows, and the line beside Read says so first: `Reading again replaces the 8 rows and your 2 changes.` **If that Read brings no rows, the earlier ones stay** underneath until a new reply is there, and their text stays in the store: the edit stands beside it only during the call, then waits in memory as one not read (owner, PR #146 round 1, 2027-01-01). An edit he did not read waits in memory: after Esc the strip says `Your edit waits until you quit · ⌥⌘E`. At quitting the state he left is the one that is kept: the rows, and the edit goes, or the open field, and the edit is stored unread in the read text's place. One evening is never stored twice (owner, 2027-01-01).
4. **Rows**: columns `Activity` 214 · `Line` 196 · `Time` 150 · duration; margin 16 for the mark; row 25, a line of facts 20. Thin dividers name the day (`Thu 4 Feb`, `Fri 5 Feb`), so every row shows its day and no row repeats it.
5. **Footer**: `8 rows · 11 h 35 min · 1 to answer · 2 to look at`, the keys for the row that has the keyboard, `Close Esc`, `Confirm ⌘↩`. The button reads `Close`, not `Cancel`, once there is a text: nothing is cancelled.

With no text the window is Add time: under `Every day`, or the line that offers it, the text field is one line, and the typed rows follow. With the keyboard it opens downwards over the empty rows, three lines, then as many as the text needs: about twelve without the table, eight beside two activities, three beside six; then it scrolls inside itself. Nothing above it moves. Without the keyboard it is one line again, also with a text in it. Kept texts stand there as one line, `2 kept texts`, and open with the keyboard too.

**From Read on the rows need the height, and `Every day` folds to its name.** What was typed in it or as rows waits, and the name says so: `Every day · 2 typed, not stored yet`. ⌘↩ stores the list of the text. With something waiting the window stays and the table opens again: what the text gave stands in it, what he typed stands there as typed over it, and the next ⌘↩ stores that. A value the text gave too waits no longer. While the window stays, its footer says what was stored, in the status's words. (Owner, 2027-01-01. The table, its fold and its cells come with LT4b-4, after U-19b. LT4b-3 builds the same for typed rows: they wait, and the second ⌘↩ stores them.)

**⌘L puts the keyboard in the text field**, or on the first kept text. With `Every day` on, ⌘L again goes to its table, then to the rows, and round; ⇧Tab from the text goes up into the table (owner, 2027-01-01). Until Log by text is set up (no consent or no key) it starts in the table, or without rows chosen in the first typed row, as Add time does, with the text field one ⇧Tab before the rows. A paste or a dictation in a cell that is no time goes to the text field.

**One list at a time.** A row the text forgot is not typed into a read list in the first version: after ⌘↩ the next opening takes it, and the chain then starts from what was stored.

## Where a row came from

- Words that gave a row stand on the `chipFill` tint; the rest of the text has none. What was not used is visible at a glance, and the strip counts it: `1 sentence gave no row`. The rows can show a wrong value but never a forgotten one; this line can.
- **Row → text:** the chosen row's words get the `selection` fill and a 2 pt accent underline, and the strip scrolls their line to the middle. A row with several spans lights them all.
- **Text → row:** a click on tinted words chooses their row. By keyboard, ⇧Tab from the first row goes to the strip; ←→ step through the tinted words, the row follows, ↩ goes to it.
- Sleep has no words of its own. It lights the bedtime and the waking it lies between, with a 1 pt underline.

## Rows

- **Activity**: the owner's words as written. When the assistant chose a name he already uses, that name stands there with the dotted underline and the row says `your words: “the Dante episode”` with `Keep your words`.
- **The name can be edited** (owner, 2027-01-02; built in P2-LT4b-2b, before LT4b-3). A typed name is looked up as Add time does it: the mapping, the history, the lines' names. The line it finds takes the place of the one the reading had, unless he picked the line himself: a pick stays. A name that is not in the text is asked about as the name, not as the time: the assistant's name is an answer, and another can be typed.
- **Time**: `19:20–20:10`; `↳` before a start that is the end of the row above; minutes alone when there is no clock time before them.
- **Bed and waking**: glyphs `bed.double` and `sunrise`, the word he used, one clock time and no duration. The Line column says what is stored: `Thursday’s bedtime`, `Friday’s wake`, or `in the night · not stored`, `back to bed · not stored`, `a nap · not stored`.
- **Sleep** (`LogText-Night`): glyph `moon`, `from bedtime to waking`, its time in secondary text because it is not typed. It moves at once when a neighbour's time changes. Chosen, it says so: `1 h 10 min on Fri, 2 h 40 min on Sat · it follows the rows around it: change 22:50 or 02:40`. A key typed on its time goes nowhere silently: that line is shown in primary text. ⌘⌫ deletes the row, as any other.
- **A gap** stands between the two rows it lies between: a hatched swatch and `no entry · 10 min`.
- **To answer:** the field in question gets the 1.5 pt primary-text ring of a refusal, and the answers stand open on the line under it: `Two lines fit` `[Food · Life ops]` `[👨‍👩‍👧 Family]` `[Not mapped]`. They cover no other row. Typing in the field works as in Add time and is an answer too.

## Reading a list fast

After Read the keyboard goes to the first `●`. With none, the first `○` is chosen; with none of either, nothing is, and ⌘↩ stores the list.

- `↩` picks an answer and goes to the next `●`; after the last one, to the next `○`.
- `⌥⌘↓` and `⌥⌘↑` step through `●` and `○` only; `↑ ↓` through every row.
- A `○` needs no action: ⌘↩ accepts it. Changing the value clears the mark and leaves `changed by you`, except `nightAfterDay`, which stays while the row stands on the morning after the named night (WD-2).
- ⌘↩ with a `●` left stores nothing: `Nothing stored — 1 row needs an answer.`, and the keyboard goes there.

For the night drawn in `LogText-Rows` the whole path is: ⌘L, ⌘V, ⇧⌘↩, ↩, ⌘↩.

**What is `○` and what is quiet.** A fact gets the mark only when a different reading of the same words was possible. How a time was computed is shown but not marked.

## Keys

| Key            | Does                                                                                     |
| -------------- | ---------------------------------------------------------------------------------------- |
| ⇧⌘↩            | Read; after a failure, the one action offered (read again, open Settings, edit the text) |
| ⌥⌘↓ / ⌥⌘↑      | next / previous row to answer or to look at                                              |
| ← → then ↩     | among the open answers: choose, pick                                                     |
| Tab, ↩ / Space | after the time, `Keep your words`: keep them, then the next row to look at               |
| ⌥⌘E            | edit the text                                                                            |
| ⇧⌘⌫            | discard the text and its rows; ⌘Z brings them back until the window closes               |
| Tab            | in the text field: to the first row (it types no tab character)                          |
| ↩              | in the text field: a new line; in a row, from any of its fields: the next row            |
| as in Add time | ⌘L · Tab ⇧Tab · ↑ ↓ · ⌘⌫ · ⌘[ ⌘] · ⌘E · ⌘↩ · Esc · ⌘Z on Time                            |

- ↩ in a row goes to the next row, from any of its fields. This is the rule LT2c-5 brings to Add time (the owner, 2026-12-24); until it lands, `add-time.md` still says ↩ adds a row.
- Return, arrows and Delete are the same keys on Dvorak, on QWERTY and in Russian. The one new letter is **E**, set by letter (`keyboardShortcut("e", …)`), never by key code; it is checked live on Dvorak and with the Russian layout on.
- **⇧⌘↩ and ⌘↩ are a pair, and a slip costs nothing.** ⌘↩ before Read stores what was typed in the table and the rows, and the window stays with the text. With nothing typed there it stores nothing and says `Nothing to store yet — ⇧⌘↩ reads the text.` ⇧⌘↩ after Read does nothing while the text is unchanged, so no second paid call is made by mistake.

## States

1. **Before Read** (`LogText`). Until the first Read, the line under the field is a full sentence: `Read sends the whole text, and the names of your lines and Life ops categories, to api.anthropic.com. What it keeps: Settings → Assistant.` Afterwards it is `to api.anthropic.com`. For a server on this Mac, both use the label of the endpoint rule (`docs/specs/phase-2-plan.md`). With activity names switched on in Settings, the sentence names them too. Over 4,000 characters Read is off: `4,312 characters · one reading takes up to 4,000`. The count is Core's (`TextExtraction.maxTextScalars`, in Unicode scalars), so the window and Core never disagree. Core refuses nothing else but a text with nothing visible, which is no text: Read is off and nothing is said (corrected 2027-01-01; a control character was never refused).
2. **Reading** (`LogText-Reading`). The text dims and is read-only, the button says `Reading…`, the line says `Usually a few seconds. Closing the window keeps the text.` No progress bar: nothing to measure. If the window is closed, the answer is kept with its text.
3. **Rows** (`LogText-Rows`, `LogText-Night`).
4. **No reading** (`LogText-Failed`). The message stands where the privacy line was, the action where Read was. The text stays in the field, editable. Typing rows by hand is one Tab away.
5. **Kept texts** (`LogText-Kept`), below.
6. **No consent or no key** (`LogText-Setup`). Pressing Read lists what is missing, each with its state (`off`, `none`), and `Open Settings → Assistant` on the same key. It opens on the first thing missing (`settings-assistant.md` § Arriving from Log by text). Nothing was sent; the text is kept. When Settings closes with both set, the button is Read again.
7. **Stored.** The sheet closes; Time's status says `Stored 7 entries for Thu 4 and Fri 5 Feb · 11 h 35 min · bed 22:30, wake 06:40 · Undo ⌘Z`, and `· 1 more kept text` when there is one. After ⌘Z the text and its rows are back in the window while the app runs.

### What to do next, by kind

The text is kept in every case. The button is the only accent on the sheet, and ⇧⌘↩ presses it.

| Kind (`AIFailure`, `ExtractionProblem`)   | EN                                                                                                           | RU                                                                                                                                                                         | Button        |
| ----------------------------------------- | ------------------------------------------------------------------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------- |
| offline                                   | `No network. The text is kept on this Mac.`                                                                  | `Нет сети. Текст сохранён на этом Mac.`                                                                                                                                    | Read again    |
| rateLimited, overloaded                   | `The provider is busy. Nothing was read; the text is kept on this Mac.`                                      | `Провайдер занят. Ничего не прочитано, текст сохранён на этом Mac.`                                                                                                        | Read again    |
| timeout                                   | `No answer in time. The text is kept on this Mac.`                                                           | `Ответа вовремя не было. Текст сохранён на этом Mac.`                                                                                                                      | Read again    |
| serverError, noReply, rejected, other     | `The provider couldn’t answer. The text is kept on this Mac.`                                                | `Провайдер не смог ответить. Текст сохранён на этом Mac.`                                                                                                                  | Read again    |
| any `ExtractionProblem` of the reply      | `The answer couldn’t be used. The text is kept on this Mac.`                                                 | `Ответ не удалось использовать. Текст сохранён на этом Mac.`                                                                                                               | Read again    |
| insecure, redirected                      | `The connection to api.anthropic.com couldn’t be trusted, so it was closed.`                                 | `Соединению с api.anthropic.com нельзя доверять, оно закрыто.`                                                                                                             | Read again    |
| mappingUnreadable                         | `The phone app’s mapping can’t be read, so nothing was sent.`                                                | `Сопоставление телефона не читается, поэтому ничего не отправлено.`                                                                                                        | Read again    |
| linesUnreadable                           | `The budget note can’t be read, so nothing was sent.`                                                        | `Заметка бюджета не читается, поэтому ничего не отправлено.`                                                                                                               | Read again    |
| unauthorized                              | `The key was refused.`                                                                                       | `Ключ не принят.`                                                                                                                                                          | Open Settings |
| billing                                   | `Your account with the provider has a billing problem, settled on their site. The text is kept on this Mac.` | `Проблема с оплатой вашего аккаунта у провайдера, решается на его сайте. Текст сохранён на этом Mac.`                                                                      | Read again    |
| keyUnreadable                             | `The key can’t be read from the Keychain.`                                                                   | `Ключ не читается из Связки ключей.`                                                                                                                                       | Open Settings |
| notConfigured, modelNotFound              | `The model chosen for Log by text isn’t available.`                                                          | `Модель, выбранная для записи текстом, недоступна.`                                                                                                                        | Open Settings |
| endpointRefused                           | `The provider’s address can’t be used: it needs HTTPS or a server on this Mac.`                              | `Адрес провайдера не подходит: нужен HTTPS или сервер на этом Mac.`                                                                                                        | Open Settings |
| leftOutUnreadable, leftOutStale           | `The list of lines left out has to be checked, so nothing was sent.`                                         | `Список исключённых линий нужно проверить, поэтому ничего не отправлено.`                                                                                                  | Open Settings |
| noConsent, noKey                          | state 6                                                                                                      | `Ничего не отправлено. Чтобы прочитать текст, ассистенту нужны:` · `ваше согласие отправлять тексты на api.anthropic.com · выключено` · `ключ для api.anthropic.com · нет` | Open Settings |
| refused                                   | `The assistant declined to read this text.`                                                                  | `Ассистент отказался читать этот текст.`                                                                                                                                   | Edit Text     |
| cutOff                                    | `The answer was cut off. A shorter text will fit: read it in two parts.`                                     | `Ответ оборвался. Поместится текст покороче: прочитайте его в две части.`                                                                                                  | Edit Text     |
| what goes changed behind the key's dialog | `You changed what goes while macOS asked for the key, so nothing was sent.`                                  | `Пока macOS спрашивала о ключе, вы изменили, что отправляется. Ничего не отправлено.`                                                                                      | Read again    |
| a Read in Demo                            | `Demo never sends anything.`                                                                                 | `Демо никогда ничего не отправляет.`                                                                                                                                       | none          |

Each `Open Settings` lands on the row that settles it; `endpointRefused` opens the tab on no row until AP2 (`settings-assistant.md`). In Demo no button stands there: no press would read the text.

## Several kept texts

- A text is kept from the moment Read is pressed, or from closing the window with text in the field.
- On opening with kept texts, they are a list where the text would be: the first words, when it was written, what it waits for. Two lines each, the oldest night first, at most three shown, then the list scrolls; more than 20 say `20 newest of 23`.
- The keyboard is on the first. `↩` opens it, `⌘⌫` discards it, Tab goes to the empty text field, and **⌘V from anywhere in the list starts a new text.** The list never stands in the way of a new note.
- A discarded text stays in the list as `Discarded · Undo ⌘Z` until the window closes; only then is it deleted.
- What each says: `8 rows, 1 to answer · kept 5 more days` · `read Fri 5 Feb · kept 5 more days` (after a restart opening it shows its rows again, from the reading kept beside the text; the owner's corrections are not kept, and the marks show again, so the row says nothing about it) · `not read yet · kept until you read or discard it`. On the last day: `kept until 09:20 today`. A read text past its 7 days is deleted when the window opens, as when the app starts, and is never listed, also when that deletion fails.
- After ⌘↩ the others wait for the next opening. Discarding one never touches stored time.
- **A text over 4,000 characters** can't be kept: it stays in memory and says `Too long to keep on this Mac · it stays here until you quit` (owner, 2027-01-01).
- **A save that fails on closing** leaves the text in memory, and Time's status says `Couldn’t keep the text on this Mac · it stays here until you quit`. Quitting tries again (owner, 2027-01-01).
- **Quitting** keeps an unread text and deletes the discarded ones. A quit that is held has deleted none and replaced no read text, so ⌘Z still brings a discarded one back. When a text can't be kept within two seconds, or is too long to be kept, the quit is held once and the window says why, on Time, in a new window when none is open; the next ⌘Q quits. While Demo is shown nothing of Live's comes up: a dialog asks, `Something you typed in Live isn’t stored yet. Quitting loses it.`, with `Don’t Quit` as its default (owner, 2027-01-01). Typed rows hold it by the same rule (`add-time.md` § Data).

## Facts, EN and RU

`○` = marked, with the dotted underline under the value named; blank = quiet. Quiet facts without a place of their own are said when the row is chosen, and always in its tooltip and VoiceOver label.

| Fact (`TextRowFact`)                            |     | Where                          | EN                                                                                       | RU                                                                  |
| ----------------------------------------------- | --- | ------------------------------ | ---------------------------------------------------------------------------------------- | ------------------------------------------------------------------- |
| halfAssumed                                     | ○   | the start                      | `“7:20”: morning or evening isn’t said · taken as 19:20`                                 | `«7:20»: утро или вечер, не сказано · взято 19:20`                  |
| nightAfterDay (WD)                              | ○   | the start                      | `the night after Sat 6 Feb · taken as Sun 7 Feb`                                         | `ночь после сб, 6 февр. · взято вс, 7 февр.`                        |
| modelRead                                       | ○   | the time                       | `“a bit past nine” read by the assistant as 21:05`                                       | `«в начале десятого» прочитал ассистент: 21:05`                     |
| proposed                                        | ○   | the line                       | `line proposed by the assistant`                                                         | `линию предложил ассистент`                                         |
| proposedName (LT3d)                             | ○   | the activity                   | `your words: “the Dante episode”` · `Keep your words`                                    | `ваши слова: «выпуск про Данте»` · `Оставить свои слова`            |
| spansOutOfOrder                                 | ○   | the time                       | `in the text these words stand in another order`                                         | `в тексте эти слова стоят в другом порядке`                         |
| overlap                                         | ○   | the time                       | `⧉ Overlaps the row above by 15 min · both will count`; a stored entry: Add time's words | `⧉ Пересекается со строкой выше на 15 мин · учтутся обе`            |
| bedBeforeEnd                                    | ○   | the bedtime                    | `the row above ends at 23:10, after this · sleep starts at 23:10`                        | `строка выше заканчивается в 23:10, позже · сон начинается в 23:10` |
| sleepGapUnknown                                 | ○   | the waking                     | `no Sleep row: the text doesn’t say when the night began`                                | `строки сна нет: в тексте не сказано, когда началась ночь`          |
| sleepGapTooLong                                 | ○   | the waking                     | `no Sleep row: 15 h 20 min before this waking, more than 14 h`                           | `строки сна нет: до пробуждения 15 ч 20 мин, больше 14 ч`           |
| endAfterWake                                    | ○   | the waking                     | `no Sleep row: the row above ends after this waking`                                     | `строки сна нет: строка выше заканчивается позже пробуждения`       |
| chained                                         |     | `↳` at the time                | `starts when the row above ends`                                                         | `начинается, когда заканчивается строка выше`                       |
| noAnchor                                        |     | under the row                  | `no clock time before it · counted as 25 min`                                            | `времени на часах перед ней нет · учтётся как 25 мин`               |
| gap                                             |     | between the rows               | `no entry · 10 min`                                                                      | `нет записи · 10 мин`                                               |
| splitsAtMidnight                                |     | under the row                  | Add time's words; on Sleep `1 h 10 min on Fri, 2 h 40 min on Sat`                        | на строке сна `1 ч 10 мин в пт, 2 ч 40 мин в сб`                    |
| on the next day                                 |     | the day's divider              | `Fri 5 Feb`                                                                              | `пт, 5 февр.`                                                       |
| derivedSleep                                    |     | the Line column                | `from bedtime to waking`; with no bedtime said, `from the row above to waking`           | `от отбоя до пробуждения`; `от строки выше до пробуждения`          |
| (Sleep chosen)                                  |     | under the row                  | `it follows the rows around it: change 22:50 or 02:40`                                   | `она следует за соседними строками: измените 22:50 или 02:40`       |
| (a boundary stored)                             |     | the Line column                | `Thursday’s bedtime` · `Friday’s wake`                                                   | `отбой, чт` · `пробуждение, пт`                                     |
| nightWaking                                     |     | the Line column                | `in the night · not stored`; on a bed `back to bed · not stored`                         | `ночью · не сохраняется`; `снова лёг · не сохраняется`              |
| laterBed                                        |     | the Line column                | `a later bedtime · not stored`                                                           | `отбой позже первого · не сохраняется`                              |
| daytimeSleep                                    |     | the Line column                | `a nap · not stored`                                                                     | `дневной сон · не сохраняется`                                      |
| riseNotBoundary                                 |     | under the row                  | `the text also says “got up”; the waking is stored`                                      | `в тексте есть и «встал»; сохраняется пробуждение`                  |
| fromHistory                                     |     | under the row                  | `line as last time`                                                                      | `линия как в прошлый раз`                                           |
| notMapped, ignoredByMapping, mappingLineMissing |     | the Line column, under the row | Add time's words                                                                         | слова окна «Добавить время»                                         |
| proposalUnknown, knownNameUnknown (LT3d)        |     | under the row                  | `the assistant named something not on your list; it isn’t used`                          | `ассистент назвал то, чего нет в вашем списке; это не используется` |
| edited                                          |     | under the row                  | `changed by you`                                                                         | `изменено вами`                                                     |

`halfAssumed` and `modelRead` are about a time: a row that has none yet says neither, since its problem asks for one.

`nightAfterDay` (WD-2) stands at the start; on a row with no clock time, at its minutes; after the night's row is deleted, at the start of the first row after it on the morning.

`not stored` is said of the bedtime or the waking. The Sleep row beside it is stored.

**`riseNotBoundary`, later.** When `Got up` is one of his rows and a text says both, the time between them is a row of its own, `Before getting up`, with the name and the line chosen there. Until then the fact stays as it is, and he adds `Got up` in its cell.

## Problems, EN and RU

Each is `●`: the ring on the field, the words in primary text, medium weight, the answers in brackets on the same line.

| Problem (`TextRowProblem`)                                                                       | EN                                                                                                            | RU                                                                                                                       |
| ------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------ |
| subjectAmbiguous                                                                                 | field `Which line?` · `Two lines fit` `[Food · Life ops]` `[👨‍👩‍👧 Family]` `[Not mapped]`; `Three lines fit`     | `Какая линия?` · `Подходят две линии` `[Еда · Быт и система]` `[👨‍👩‍👧 Family]` `[Без сопоставления]`; `Подходят три линии`  |
| valuesDisagree                                                                                   | field `Which time?` · `Read two ways` `[21:15]` `[20:45]`; a length `[40 min]` `[14 min]`                     | `Какое время?` · `Прочитано по-разному` `[21:15]` `[20:45]`; `[40 мин]` `[14 мин]`                                       |
| noTime                                                                                           | `The text gives no time here. Type minutes (25) or a time (22:10–22:30).`                                     | `В тексте здесь нет времени. Введите минуты (25) или время (22:10–22:30).`                                               |
| boundaryWithoutTime                                                                              | `The text gives no time for this waking. Type it (06:40).`; `… for this bedtime`                              | `В тексте нет времени пробуждения. Введите его (06:40).`; `… времени отбоя`                                              |
| spanNotInText                                                                                    | `Some of these words aren’t in the text. Type the time, or delete the row.`                                   | `Части этих слов в тексте нет. Введите время или удалите строку.`                                                        |
| valueUnread                                                                                      | `“twenty-something” can’t be read as a time. Type it.`                                                        | `«минут двадцать с чем-то» не читается как время. Введите его.`                                                          |
| clockNotOnDay                                                                                    | `There is no 02:30 on Sun 28 Mar: the clock moves forward. Type another time.`                                | `В вс, 28 мар. нет времени 02:30: часы переводят вперёд. Введите другое время.`                                          |
| boundaryWordUnread, boundaryWordMismatch                                                         | `“turned in”: a bedtime or a waking?` `[Bedtime]` `[Waking]`; Edit Text (⌥⌘E) and deleting the row still work | `«отрубился»: отбой или пробуждение?` `[Отбой]` `[Пробуждение]`; изменить текст (⌥⌘E) и удалить строку по-прежнему можно |
| endsAfterNow, zero, endBeforeStart, overADay, endsAfterNextMorning, unknownLine, nameNotStorable | Add time's refusals                                                                                           | отказы окна «Добавить время»                                                                                             |
| entry, boundary (any other)                                                                      | `This row can’t be stored as it is. Change it, or delete it.`                                                 | `Эту строку нельзя сохранить в таком виде. Измените её или удалите.`                                                     |

| For the whole list (`TextReadingProblem`) | EN                                                                                                                    | RU                                                                                             |
| ----------------------------------------- | --------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------- |
| dayUnread                                 | in the day band, with the ring on the stepper: `“on Candlemas” can’t be read as a day. Set it with ⌘[ ⌘].`            | `«на Сретение» не читается как день. Задайте его: ⌘[ ⌘].`                                      |
| nothingToStore                            | `The text has nothing with a time.` · Edit Text                                                                       | `В тексте нет ничего со временем.` · Изменить текст                                            |
| list (more than 200)                      | Add time's words                                                                                                      | слова окна «Добавить время»                                                                    |
| mappingUnreadable, after Read             | in the footer, Confirm off: `The phone app’s mapping can’t be read now, so nothing can be stored. The rows are kept.` | `Сопоставление телефона сейчас не читается, поэтому сохранить ничего нельзя. Строки остаются.` |
| linesUnreadable, after Read               | in the footer, Confirm off: `The budget note can’t be read now, so nothing can be stored. The rows are kept.`         | `Заметка бюджета сейчас не читается, поэтому сохранить ничего нельзя. Строки остаются.`        |

Before Read the same two kinds stop the call (§ What to do next, by kind); after Read they come from a recheck, when a file changes under rows already shown, and say so in the footer until it reads again.

## Privacy

- Before the first Read the window says what is sent and where; after it, the host stands in tertiary text beside Read and above the strip. The host is the one the endpoint rule parses, never a brand.
- `Read by the assistant` is a source, like `phone` or `typed`. No confidence figure, no badge, no sparkle glyph.
- No text, word or name from a note goes into a log, a problem report or a PR.

## What the window needs from Core

Read from the code on 2026-12-24 (`TextReading`, `TextReadingChecks`, `LogByTextFlow`). None is a reason to hold LT4's start; 1–3 are drawn. **LT4a (PR #131) brings 1–4 and 6**, as the spec's LT4a entry decides them (owner, 2026-12-26); 5 is LT4b's. The list below is the state it started from.

1. **A gap before a bedtime.** `gap` is set only on activity rows; `LogText-Night` shows `no entry · 30 min` before `Went to bed`.
2. **The two values of `valuesDisagree`.** The case carries none, and the answers are those values.
3. **Overlaps with stored entries.** The reading compares a row with the row before; Add time also compares it with the day's stored time. The words and the "same entry" rule should be the same here.
4. **A bedtime-or-waking answer.** Today a word outside the table can only be settled by editing the text, which is a second paid call, or by deleting the row. Two answers, `[Bedtime]` `[Waking]`, would settle it on the spot.
5. **Keeping an unread text on close.** `saveCapture` runs inside Read; closing the window with a new text has to call it too. It needs no Core change.
6. **Reopening a kept reading.** The reply is stored beside its text with what was sent (LT3a), and the reading is built from it again, with no second call.

`1 sentence gave no row` needs nothing new: sentences come from the text, spans from `TextRow.spans`.

## SwiftUI

- The toolbar button and its glyph are Add time's. `clock.badge.plus` is not a system symbol: LT2c-5 chooses another, and this note takes that name.
- One view: `AddTimeView` gains a text section and a second row type; `LogTextModel` holds the text, the `TextReading`, the flow's outcome and the kept texts. Every correction is a call on `TextReading` (`edit`, `pick`, `delete`, `pin`, `day`) followed by `recheck`; the view computes nothing.
- The field: `TextEditor` with Tab handled by `onKeyPress(.tab)`. System dictation and paste work in it without code.
- The strip: `Text(AttributedString)` in a `ScrollViewReader`, one identifier per line fragment, or an `NSTextView` when the click on a word needs it; read-only and selectable.
- Dotted underline: `.underline(true, pattern: .dot, color: .primary)`. Marks: `Circle` filled or stroked, 8 pt, each with a VoiceOver label (`to answer`, `to look at`), so the shape is never the only carrier.
- A row at rest: `Text`s. The row with the keyboard: the shipped `TextField`s in the same column widths, so nothing moves.
- Answers: a row of `Button`s with one focus; ← → ↩ through `onKeyPress` on the row that holds them (LT4b-2).
- Shortcuts are `keyboardShortcut` on buttons, never `onKeyPress` with a character: with the Russian layout on, `onKeyPress` receives the Cyrillic letter. ⇧⌘⌫ is no letter and is an `onKeyPress`: the Mac’s Backspace is U+007F, which `.keyboardShortcut(.delete)` never matches, and declared as that character the shortcut matches plain ⌘⌫ too, which deletes one row (LT4b-2). `Read`, `Read again`, `Open Settings` and `Edit Text` in a failure are one button with one shortcut.

## Narrow window (1100 × 700, Time's inspector shown): `LogText-Rows-RU`, `LogText-Failed-RU`

- The sheet ends at 656 of 672. All eight rows show without scrolling; from about ten rows on they scroll, and the text strip and the footer stay.
- The Russian answers fit on one line with two candidates. With three they wrap to a second line; the rows below move down once.
- Nothing in the sheet is cut except the text strip, by design.

## Tone

Facts, then at most one question. No percentages, no "are you sure", no apology, no praise. A gap is `no entry · 10 min`. An unread word is a fact about the word, never about the writer.

## Acceptance

- [ ] ⌘L, ⌘V, ⇧⌘↩, then ⌘↩ stores a night in which nothing needs an answer; every other action has a key; no dialog appears.
- [ ] One press of Read makes one call; a press while it runs, and a press on an unchanged read text, make none.
- [ ] A 4,000-character text leaves the rows at the same place as a short one, at 1100 × 700.
- [ ] Choosing a row lights exactly its spans and brings them into view; a click on a tinted word chooses its row.
- [ ] Every `TextRowFact`, `TextRowProblem`, `TextReadingProblem`, `AIFailure` and `ExtractionProblem` has its words in EN and RU; a test walks the cases.
- [ ] The marks and the dotted underline read in greyscale and with VoiceOver; no red, no amber.
- [ ] Changing a time, a line, a name or the day moves every row after it at once, Sleep included; a key on Sleep's time is answered.
- [ ] A waking in the night, a nap and a second bedtime say `not stored`, and no boundary is stored for them.
- [ ] Closing the window, quitting and every failure keep the text; ⌘↩ and Discard are the only ways it goes, besides the 7 days of a read one and what § Several kept texts and § Layout, 3 say of quitting: a text that can’t be kept goes with the second ⌘Q, and an edit left behind its rows goes.
- [ ] Two kept texts are both offered on opening, and ⌘V starts a third without touching them.
- [ ] Nothing typed is left behind unsaid: with a text and cells both typed, one ⌘↩ stores the one, the window stays, and the next stores the other, whichever came first.
- [ ] The first letter of a text, and the tenth line, move neither the table nor the top of the field.
- [ ] The window names the host before the first Read.
- [ ] ⇧⌘↩, ⌥⌘E, ⌥⌘↓ and ⇧⌘⌫ work on Dvorak and with the Russian layout on (live check).
- [ ] With no text, Add time works as before.

## The owner's answers (2026-12-24)

1. **A read text keeps its rows after a restart.** The reply is kept beside its text and deleted with it, so one text is never paid for twice. The owner's corrections need not survive a restart; the row says nothing about it, since the marks show again (§ Several kept texts).
2. **⌘L puts the keyboard in the text field**, or on the first kept text; until Log by text is set up, in the first typed row, with the text field one ⇧Tab away (§ Layout). Confirmed 2027-01-01 for a window with `Every day`; only where it isn't set up does ⌘L start in the table.
3. **A forgotten row is not typed into a read list** in the first version. After ⌘↩ the next opening takes it; the chain then starts from what was stored (§ Layout).
4. **`○` and quiet: as drawn.** A line taken from history is quiet, a line proposed by the assistant is marked.
5. **⇧⌘↩ for Read: yes**, beside ⌘↩ for Confirm.
