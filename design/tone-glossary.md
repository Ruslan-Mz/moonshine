---
title: Tone glossary and banned words per language
status: draft-3
date: 2026-10-01
---

# Tone glossary (draft-3)

Translators (human or AI) must use these terms; CI greps the catalog per language for the banned list. A language ships only when its row here is complete and owner- or native-reviewed.

## Canonical terms

| Concept                                              | EN                          | RU                             | LV                                       | IT                                         | DE                                     |
| ---------------------------------------------------- | --------------------------- | ------------------------------ | ---------------------------------------- | ------------------------------------------ | -------------------------------------- |
| quiet line                                           | quiet for N days            | тихо N дней                    | klusums N dienas                         | ferma da N giorni                          | seit N Tagen ruhig                     |
| paused on purpose                                    | paused on purpose           | на паузе намеренно             | apzināti pauzēts                         | in pausa di proposito                      | bewusst pausiert                       |
| maintenance                                          | maintenance                 | на поддержании                 | uzturēšana                               | mantenimento                               | Erhaltung                              |
| foundation                                           | foundation                  | фундамент                      | pamats                                   | fondamenta                                 | Fundament                              |
| floor                                                | floor N h/day               | пол N ч/день                   | minimums N st./dienā                     | minimo N h/giorno                          | Untergrenze N Std./Tag                 |
| no activity yet                                      | no activity yet             | пока без активности            | vēl nav aktivitātes                      | ancora nessuna attività                    | noch keine Aktivität                   |
| no completions since                                 | no completions since <date> | нет выполненных задач с <даты> | —                                        | —                                          | —                                      |
| suggested next step                                  | suggested next step         | следующий шаг                  | ieteicamais nākamais solis               | prossimo passo suggerito                   | nächster Schritt                       |
| from earlier                                         | from earlier                | с прошлых дней                 | no iepriekšējām dienām                   | dai giorni scorsi                          | von früher                             |
| rhythm / progress                                    | rhythm / progress           | ритм / продвижение             | ritms / progress                         | ritmo / progresso                          | Rhythmus / Fortschritt                 |
| real due date                                        | Due 18:00                   | Срок 18:00                     | Termiņš 18:00                            | Scadenza 18:00                             | Fällig 18:00                           |
| my take (feature)                                    | My take                     | Мой взгляд                     | Mans skatījums (draft — owner review)    | La mia lettura (draft — owner review)      | Mein Eindruck (draft — owner review)   |
| take: leap                                           | Leap                        | Рывок                          | Lēciens (draft — owner review)           | Balzo (draft — owner review)               | Sprung (draft — owner review)          |
| take: rise                                           | Rise                        | Подъём                         | Kāpums (draft — owner review)            | Salita (draft — owner review)              | Anstieg (draft — owner review)         |
| take: steady                                         | Steady                      | Ровно                          | Stabili (draft — owner review)           | Stabile (draft — owner review)             | Stetig (draft — owner review)          |
| take: dip                                            | Dip                         | Спуск                          | Nokāpums (draft — owner review)          | Discesa (draft — owner review)             | Abstieg (draft — owner review)         |
| take: draft                                          | draft                       | черновик                       | melnraksts (draft — owner review)        | bozza (draft — owner review)               | Entwurf (draft — owner review)         |
| tracked (time)                                       | tracked                     | учтено                         | uzskaitīts (draft — owner review)        | registrato (draft — owner review)          | erfasst (draft — owner review)         |
| by the clock                                         | by the clock                | по часам                       | pēc pulksteņa (draft — owner review)     | sull’orologio (draft — owner review)       | nach der Uhr (draft — owner review)    |
| in parallel                                          | in parallel                 | параллельно                    | paralēli (draft — owner review)          | in parallelo (draft — owner review)        | parallel (draft — owner review)        |
| not tracked                                          | not tracked                 | не учтено                      | neuzskaitīts (draft — owner review)      | non registrato (draft — owner review)      | nicht erfasst (draft — owner review)   |
| day portion                                          | day portion                 | доля дня                       | dienas daļa (draft — owner review)       | quota del giorno (draft — owner review)    | Tagesanteil (draft — owner review)     |
| activity (palette)                                   | activity                    | активность                     | aktivitāte (draft — owner review)        | attività (draft — owner review)            | Aktivität (draft — owner review)       |
| keep running                                         | Keep running                | Не останавливать               | Neapturēt (draft — owner review)         | Continua (draft — owner review)            | Weiterlaufen (draft — owner review)    |
| assistant                                            | Assistant                   | Ассистент                      | Asistents (draft — owner review)         | Assistente (draft — owner review)          | Assistent (draft — owner review)       |
| left out (a line)                                    | left out                    | исключена                      | izslēgta (draft — owner review)          | esclusa (draft — owner review)             | ausgenommen (draft — owner review)     |
| leaks (Life ops)                                     | Leaks                       | Утечки                         | noplūdes (draft — owner review)          | dispersioni (draft — owner review)         | Lecks (draft — owner review)           |
| usual (a week)                                       | usually 7:20–8:20           | обычно 7:20–8:20               | parasti 7:20–8:20 (draft — owner review) | di solito 7:20–8:20 (draft — owner review) | sonst 7:20–8:20 (draft — owner review) |
| still open                                           | still open                  | ещё открыто                    | vēl atvērts (draft — owner review)       | ancora aperto (draft — owner review)       | noch offen (draft — owner review)      |
| horizon (a span of time ahead)                       | horizon                     | горизонт                       | horizonts (draft — owner review)         | orizzonte (draft — owner review)           | Horizont (draft — owner review)        |
| a lifetime (the farthest horizon)                    | a lifetime                  | вся жизнь                      | visa dzīve (draft — owner review)        | una vita (draft — owner review)            | ein Leben (draft — owner review)       |
| in focus (a goal this quarter works on)              | in focus                    | в фокусе                       | fokusā (draft — owner review)            | in primo piano (draft — owner review)      | im Fokus (draft — owner review)        |
| private (a line; the mode)                           | private; Private mode       | приватная; приватный режим     | —                                        | —                                          | —                                      |
| hidden (what private mode or a switch holds back)    | hidden                      | скрыто                         | —                                        | —                                          | —                                      |
| a chat (an assistant's app that reads MoonShine)     | a chat                      | чат                            | —                                        | —                                          | —                                      |
| agreement (what, when and how long, made beforehand) | agreement; to agree on      | договорённость; договориться   | —                                        | —                                          | —                                      |
| the coach (the mode that asks)                       | Coach                       | Коуч («тренер» is ADR-0023's)  | —                                        | —                                          | —                                      |
| checkpoint (facts at a set time)                     | checkpoint                  | контрольная точка              | —                                        | —                                          | —                                      |
| the main thing (of a day, of a week)                 | the main thing              | главное                        | —                                        | —                                          | —                                      |
| where to begin the next time                         | next:                       | дальше:                        | —                                        | —                                          | —                                      |
| to let an agreement go                               | drop it                     | снять                          | —                                        | —                                          | —                                      |
| its time went by (another thing ran over it)         | `When?`, `was 10:10`        | `Когда?`, `было 10:10`         | —                                        | —                                          | —                                      |
| gate (a date and a criterion in a horizon's note)    | gate                        | рубеж                          | —                                        | —                                          | —                                      |
| the overlay (the small panel above other apps)       | overlay                     | оверлей                        | —                                        | —                                          | —                                      |
| focus (a session with the overlay on it)             | Focus                       | фокус                          | —                                        | —                                          | —                                      |
| in the background (an activity under others)         | in the background           | фоном                          | —                                        | —                                          | —                                      |
| record (one interval, from either device)            | record                      | запись                         | —                                        | —                                          | —                                      |
| first steps (what a new person is asked)             | First steps                 | Первые шаги                    | —                                        | —                                          | —                                      |
| to take a name as a line, to pass it                 | take · pass                 | взять · мимо                   | —                                        | —                                          | —                                      |
| a line of a note that MoonShine can't read           | not read yet                | пока не прочитана              | —                                        | —                                          | —                                      |
| to mend (a line of a note)                           | mend                        | поправить                      | —                                        | —                                          | —                                      |
| a name that fits one place by its words              | clear by its words          | понятно по словам              | —                                        | —                                          | —                                      |
| waking                                               | woke up                     | пробуждение                    | —                                        | —                                          | —                                      |
| getting up                                           | got up                      | подъём                         | —                                        | —                                          | —                                      |
| going to bed                                         | went to bed                 | отбой                          | —                                        | —                                          | —                                      |

`left out` / «исключена» is a choice about sending, never a state of the line: it may be said wherever the Assistant's sending is spoken of (Settings → Assistant and Log by text), and never as a state of the line elsewhere (the Assistant round, 2026-12-24; PR #127 round 1).

That a line carries no goal, a goal no step or a note no link is never said, in no language (`horizons.md` § Words). The page shows it by an empty cell, and he may see it or not.

`private` / «приватный» names a mode and a mark on a line. It is never said of the app, of a provider or of what happens to a text: those are facts with their numbers (`screens/settings-assistant.md` § Copy).

LV/IT/DE columns are **AI drafts** (wave 2) — not shipped until reviewed.

## Banned words (intentions, lines, plans)

| Language | Banned                                                                                                                                   |
| -------- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| EN       | overdue · failed · behind · late · missed · skipped · streak broken · you should · warning                                               |
| RU       | просрочено · провал / провалено · отстаёшь / отставание · опоздал · пропущено · серия прервана · ты должен / нужно было · предупреждение |
| LV       | nokavēts · neizdevās · atpaliec · palaists garām · tev vajadzēja                                                                         |
| IT       | in ritardo · fallito · sei indietro · mancato · avresti dovuto                                                                           |
| DE       | überfällig · gescheitert · im Rückstand · verpasst · du hättest sollen                                                                   |

**For the first steps** (`screens/first-setup.md`) also: `step 3 of 7`, `complete`, `almost there`, `recommended`, `realistic`, `too much`, `well done` · «готово на 60 %», «почти всё», «рекомендуем», «реалистично», «слишком много», «молодец». `Leaks` is never proposed by MoonShine.

Exception everywhere: the "due" word is allowed only for a real external due date.

## My take (draft-4)

- The four direction words are the owner's own vocabulary; the app shows them as they are and adds nothing ("only", "just", "unfortunately").
- Names decided by the owner (3 Oct 2026): `My take` / «Мой взгляд»; `Leap · Rise · Steady · Dip` / «Рывок · Подъём · Ровно · Спуск». Rise and Dip replace Forward / «Вперёд» and Back / «Назад».
- `Leaks` / «Утечки», the ninth default Life ops category, is the owner's own word for news and entertainment (owner, 2026-12-22 and 2026-12-24; LT2c-5, PR #126 round 1). Like `Dip`, it is the owner's choice, not a judgement by the app: a plain category name with no warning styling, and the app never writes it into a sentence about the owner's time (no "time leaked"). He may rename it in Settings → Time.
- `Dip` / «Спуск» is not on the banned list: it is a word the owner chooses about his own week, not a judgement by the app. It gets no warning styling. Words the app must not substitute for it: EN regress, worse, declined · RU откат, регресс, хуже · LV regress, sliktāk · IT regresso, peggio · DE Rückschritt, schlechter.
- RU: the feature is «Мой взгляд», not «Моя оценка» — «оценка» is reserved for estimates (`copy.md`).
- IT: the banned phrase is "sei indietro"; make sure the CI grep matches the phrase, not the word "indietro" on its own.
- LV, IT and DE words are AI drafts (wave 2), not shipped until reviewed. Segment widths must fit the longest direction word of the UI language.

## Time (draft-5)

- The timer describes the owner's own day; it never grades it. Banned about time, in addition to the list above: EN wasted · unproductive · overworked · too much work · lost time · distracted · fragmented · focus score · RU потрачено зря · непродуктивно · переработка · слишком много работы · потерянное время · отвлекался · раздробленный · оценка фокуса. LV, IT and DE lists come with wave 2.
- A floor or a day portion not reached is a distance while the day runs (`2 h 10 min to the floor` / `до пола 2 ч 10 мин`) and nothing afterwards; never "missed" / «пропущено».
- RU: «занятие» is a rhythm session (`1 занятие`); a palette tile is «активность». «Напоминание» is ADR-0017's reminder; ADR-0016's nudges are «подсказки».
- `Work` / «Работа» is the owner's label on lines, never a verdict: no "only", "just", "already" / «всего», «уже» next to it.
- The routine (ADR-0023; owner, 2026-11-01): a block is held, shifted by N min, shortened to N of M min, not tracked, or no data; never "skipped" / «пропущено», which are banned above.
- `Leaks` / «Утечки» is a number with its average, in the size and colour of its neighbours, wherever it stands. The app makes no sentence about it, never lists it as a change, and never puts "only", "more" or a sign beside it.
- **`distracted` / «отвлекло другое» has one place:** among the nine reasons the owner chooses from when he answers the coach. It is his word about himself. MoonShine puts no reason into a sentence, a sum or a summary, shows none on a page and writes none to a log. The check of the catalog knows that one key.
- Of a focus only its minutes and its pauses are said (`paused once`), never how often he looked elsewhere. Of a long record it is asked whether it went on; no sentence calls it forgotten.

- A question or an offer, never a statement about him: no "you", in Russian no «вы» and no form with a gender («Начали?», «Да, идёт», «Ещё нет»).
- No praise, no comfort, no apology, no exclamation mark. What is done is `Done: …, 47 min`.
- Without an answer an agreement is `open`, never "missed", "unanswered" or "ignored" / «без ответа», «проигнорировано».
- `good` and `bad` are not said of a reason: in Settings it is `Enough of a reason` / «Достаточная причина».
