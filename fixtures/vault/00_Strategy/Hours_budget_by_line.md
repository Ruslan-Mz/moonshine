---
title: Hours budget by line
type: strategic
moonshine: budget
status: active
created: 2026-05-01
updated: 2026-09-28
parent: "[[_index]]"
active_lines: { min: 3, max: 5 }
sleep_h_day: 7.5
lines:
  - id: core
    name: Core practice
    emoji: "🧘"
    block: Foundation
    state: active
    foundation: true
    floor_h_day: 3
    parent: "[[Artifacts_2026]]"
    omnifocus:
      tags: [practice]
  - id: calisthenics
    name: Calisthenics
    emoji: "💪"
    block: Foundation
    state: active
    foundation: true
    floor_h_day: 1
    parent: "[[Artifacts_2026]]"
    omnifocus:
      tags: [calisthenics]
  - id: ai
    name: AI/ML
    emoji: "🤖"
    block: Profession
    state: active
    budget_h_week: 6
    parent: "[[Artifacts_2026]]"
    omnifocus:
      projects: [Eval toolkit, Paper reading, Workshop 2026]
  - id: research
    name: Research
    emoji: "🔬"
    block: Profession
    state: active
    budget_h_week: 3
    parent: "[[Artifacts_2026]]"
    omnifocus:
      tags: [исследование]
  - id: violin
    name: Violin
    emoji: "🎻"
    block: Creative
    state: active
    budget_h_week: 6
    parent: "[[Artifacts_2026]]"
    omnifocus:
      tags: [violin]
      folders: []
      projects: []
  - id: piano
    name: Piano
    emoji: "🎹"
    block: Creative
    state: maintenance
    budget_h_week: 1
    parent: "[[Artifacts_2026]]"
    omnifocus:
      tags: [piano]
  - id: calligraphy
    name: Calligraphy
    emoji: "✒️"
    block: Creative
    state: paused
    omnifocus:
      tags: [calligraphy]
  - id: italian
    name: Italian
    emoji: "🇮🇹"
    block: Languages
    state: active
    budget_h_week: 2
    language: it
    parent: "[[Artifacts_2026]]"
    omnifocus:
      tags: [italian]
  - id: japanese
    name: Japanese
    emoji: "🇯🇵"
    block: Languages
    state: active
    budget_h_week: 1
    language: ja
    parent: "[[Artifacts_2026]]"
    omnifocus:
      tags: [japanese]
  - id: math
    name: Math
    emoji: "📐"
    block: Science
    state: active
    budget_h_week: 4
    floor_h_day: 0.33
    parent: "[[Artifacts_2026]]"
    omnifocus:
      folders: [Study]
  - id: family
    name: Family
    emoji: "👨‍👩‍👧"
    block: Life
    state: active
    parent: "[[Artifacts_2026]]"
    omnifocus:
      folders: [Family]
---

# Hours budget by line

Synthetic fixture (`design/demo-data.md`). The YAML block above is authoritative for MoonShine; this table is for humans and may drift.

| Line             | Block      | h/week            | State             |
| ---------------- | ---------- | ----------------- | ----------------- |
| 🧘 Core practice | Foundation | floor 3/day       | foundation        |
| 💪 Calisthenics  | Foundation | floor 1/day       | foundation        |
| 🤖 AI/ML         | Profession | 6                 | active            |
| 🔬 Research      | Profession | 3                 | active            |
| 🎻 Violin        | Creative   | 6                 | active            |
| 🎹 Piano         | Creative   | 1                 | maintenance       |
| ✒️ Calligraphy   | Creative   | —                 | paused on purpose |
| 🇮🇹 Italian       | Languages  | 2                 | active            |
| 🇯🇵 Japanese      | Languages  | 1                 | active            |
| 📐 Math          | Science    | 4, floor 0.33/day | active            |
| 👨‍👩‍👧 Family        | Life       | —                 | active            |
