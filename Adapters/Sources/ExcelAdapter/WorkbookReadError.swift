/// Why the workbook was not read: a kind only, never a sheet name, a path, a cell or the error of
/// a library underneath (CLAUDE.md rule 5). Any of them fails the whole read, so nothing stored
/// from the workbook is removed (`docs/specs/phase-2-plan.md` § Rules this phase adds).
public enum WorkbookReadError: String, Error, Equatable, Sendable, CaseIterable {
  // The file (`BoundedFile`).
  case fileMissing
  case fileUnreadable
  case fileTooLarge
  case permissionDenied
  // The archive (the pre-read).
  case notAnArchive
  case tooManyEntries
  /// A link, a path that is empty, absolute, too long or climbs out, or a repeated path.
  case unsupportedEntry
  case entryTooLarge
  case archiveTooLarge
  /// A checksum or inflate error.
  case corruptEntry
  /// A part a parser would read that is not plain UTF-8 XML without a DTD, or too large.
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
  // The grid (X1b).
  /// The workbook part's relationships are missing, do not decode, or repeat an `Id`.
  case workbookRelationships
  /// Two sheets with one `r:id`, or two month sheets on one part.
  case duplicateSheetRelationship
  /// The shared-strings table is not the one part CoreXLSX reads, or does not decode.
  case sharedStrings
}
