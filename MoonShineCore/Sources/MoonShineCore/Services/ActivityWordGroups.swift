import Foundation

/// Common words, RU and EN, in groups that mean one thing (LT2c-5 brief § 3; plan revision 2,
/// change A). Generic and invented: no word comes from the owner or his files (rule 5).
///
/// Two kinds of entry. A **stem** of 4 letters or more matches a word that starts with it
/// (`прогул` → `прогулка`, `прогуляться`). A **whole word** matches only itself on a name's side,
/// so each form is listed (`run`, `runs`, `running`): every English entry is one, and so is every
/// entry of 3 letters or fewer (`бег`, `сон`), so `run` never lists `Runner` and `rest` never lists
/// `Restaurant`. Everything is folded as completion folds names (`ActivityLines.folded`).
enum ActivityWordGroups {
  struct Group {
    /// Matched by a word's start; 4 letters or more.
    let stems: [String]
    /// Matched whole on a name's side, with their forms listed.
    let words: [String]
  }

  /// The table as written; `entries` is its folded form.
  static let table: [Group] = [
    // Reading.
    Group(
      stems: ["чита", "чтен", "книг", "книж"],
      words: ["read", "reads", "reading", "book", "books", "audiobook", "audiobooks", "novel"]),
    // A walk.
    Group(
      stems: ["прогул", "гуля", "пешк", "пешеход"],
      words: ["walk", "walks", "walking", "stroll", "hike", "hiking"]),
    // Sport.
    Group(
      stems: ["спорт", "трениров", "растяж", "зарядк", "пробеж", "плава", "йога", "качалк"],
      words: [
        "sport", "sports", "workout", "workouts", "gym", "run", "runs", "running", "jog", "jogging",
        "stretch", "stretching", "yoga", "swim", "swimming", "exercise", "exercises", "бег",
        "бегом",
      ]),
    // Cooking and food.
    Group(
      stems: ["готов", "обед", "ужин", "завтрак", "кухн", "перекус"],
      words: [
        "cook", "cooks", "cooking", "food", "eat", "eating", "meal", "meals", "lunch", "dinner",
        "breakfast", "supper", "еда", "еду", "еды", "едой",
      ]),
    // Work.
    Group(
      stems: ["работ", "встреч", "созвон", "совещ", "митинг"],
      words: ["work", "works", "working", "job", "meeting", "meetings", "office"]),
    // Music practice.
    Group(
      stems: ["музык", "репетиц", "гитар", "пиани", "скрипк", "вокал"],
      words: [
        "music", "practice", "practise", "guitar", "piano", "violin", "singing", "rehearsal",
      ]),
    // News.
    Group(
      stems: ["новост", "газет"],
      words: ["news", "newsletter", "newsletters", "newspaper"]),
    // Rest and entertainment.
    Group(
      stems: ["отдых", "фильм", "кино", "сериал", "развлеч", "ютуб"],
      words: [
        "rest", "relax", "relaxing", "film", "films", "movie", "movies", "series", "show",
        "shows", "game", "games", "gaming", "youtube", "tv", "игра", "игры", "игру", "игре",
        "игрой", "игр", "играть", "играл",
      ]),
    // Sleep.
    Group(
      stems: ["поспа", "дрем", "засыпа"],
      words: ["sleep", "sleeping", "nap", "naps", "bed", "сон", "сна", "сну", "сном", "спать"]),
    // Hygiene.
    Group(
      stems: ["гигиен", "ванн", "умыва", "брить"],
      words: ["shower", "bath", "hygiene", "shave", "shaving", "teeth", "душ"]),
    // House.
    Group(
      stems: ["уборк", "убира", "посуд", "стирк", "продукт", "покупк"],
      words: [
        "clean", "cleaning", "dishes", "laundry", "chores", "tidy", "tidying", "housework",
        "shopping", "groceries",
      ]),
    // Transport.
    Group(
      stems: ["транспорт", "метро", "автобус", "трамва", "поезд", "такси", "электрич"],
      words: [
        "commute", "commuting", "bus", "tram", "metro", "train", "drive", "driving", "taxi",
        "transport", "travel",
      ]),
    // Study.
    Group(
      stems: ["учёб", "учеб", "лекци", "урок", "изуча", "курсы"],
      words: [
        "study", "studying", "course", "courses", "lecture", "lectures", "homework", "learn",
        "learning", "lesson", "lessons", "курс",
      ]),
    // A language.
    Group(
      stems: ["англ", "язык", "испан", "немец", "немецк", "француз", "итальян"],
      words: [
        "english", "spanish", "german", "french", "italian", "language", "languages", "vocabulary",
      ]),
    // Family and children.
    Group(
      stems: ["семь", "семей", "ребён", "ребен", "дочк", "дочер", "родител"],
      words: [
        "family", "kids", "kid", "children", "child", "son", "daughter", "parents", "mom", "dad",
        "дети", "детей", "детьми", "детям", "сын", "сына", "сыну", "сыном", "дочь", "мама", "папа",
      ]),
    // Planning and review.
    Group(
      stems: ["планир", "обзор", "ревью", "дневник", "рефлекс"],
      words: [
        "planning", "plan", "plans", "review", "weekly", "retro", "retrospective", "journal",
        "journaling", "diary", "план", "плана", "планы", "итоги",
      ]),
  ]

  /// Every entry folded, with its group: stems and whole words apart.
  private static let entries: (stems: [(String, Int)], words: [(String, Int)]) = {
    var stems: [(String, Int)] = []
    var words: [(String, Int)] = []
    for (index, group) in table.enumerated() {
      stems += group.stems.map { (ActivityLines.folded($0), index) }
      words += group.words.map { (ActivityLines.folded($0), index) }
    }
    return (stems, words)
  }()

  /// The fewest letters a typed text needs to mean a group.
  static let minimumTyped = 3

  /// The groups a typed text means (folded): a stem it starts with or a whole word it equals, the
  /// longest of them deciding; else every group with an entry that starts with it.
  static func groups(typed text: String) -> Set<Int> {
    guard text.count >= minimumTyped else { return [] }
    let held = entries.stems.filter { text.hasPrefix($0.0) } + entries.words.filter { $0.0 == text }
    if let longest = held.map(\.0.count).max() {
      return Set(held.filter { $0.0.count == longest }.map(\.1))
    }
    return Set((entries.stems + entries.words).filter { $0.0.hasPrefix(text) }.map(\.1))
  }

  /// The groups a name's word (folded) belongs to: the longest stem it starts with or a whole word
  /// it equals.
  static func groups(word: String) -> Set<Int> {
    let held = entries.stems.filter { word.hasPrefix($0.0) } + entries.words.filter { $0.0 == word }
    guard let longest = held.map(\.0.count).max() else { return [] }
    return Set(held.filter { $0.0.count == longest }.map(\.1))
  }
}
