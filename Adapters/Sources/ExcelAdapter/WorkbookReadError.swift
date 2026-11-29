/// Why the workbook was not read: a kind only, never a sheet name, a path, a cell or the error of
/// a library underneath (CLAUDE.md rule 5). Any of them fails the whole read, so nothing stored
/// from the workbook is removed (`docs/specs/phase-2-plan.md` § Rules this phase adds).
public enum WorkbookReadError: String, Error, Equatable, Sendable, CaseIterable {
  // The file (`BoundedFile`).
  case fileMissing
  case fileUnreadable
  case fileTooLarge
  // The archive (the pre-read).
  case notAnArchive
  case tooManyEntries
  /// A link, a path that is empty, absolute, too long or climbs out, or a repeated path.
  case unsupportedEntry
  case entryTooLarge
  case archiveTooLarge
  /// A checksum or inflate error.
  case corruptEntry
  /// A part CoreXLSX would parse that is not plain UTF-8 XML without a DTD, or too large.
  case xmlNotAllowed
  // The workbook, by stage.
  /// `_rels/.rels` is missing or does not decode (an unknown relationship type included).
  case packageRelationships
  /// Not exactly one workbook document.
  case documentCount
  /// The workbook part is missing or does not decode.
  case workbookPart
  // The sheet list.
  case tooManySheets
  case duplicateMonth
}
