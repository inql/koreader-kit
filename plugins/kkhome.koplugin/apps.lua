-- The apps on the home screen and the app page, in this order. An app is shown
-- only when its plugin (or KOReader module) is loaded.
--   module  name of the plugin or module in KOReader's file manager
--   event   event that opens it, sent to the file manager
--   method  or: the plugin's method that opens it
--   fact    a number from stats.lua in place of the icon; only shown in the row when chosen
-- Folders come from the setting kkhome.folders: { { id = "news", label = "News", path = "..." } },
-- with an icon file for the id. They are shown when the folder exists.
return {
    { id = "sudoku", label = "Sudoku", module = "sudokuplus", event = "OpenSudokuPlus" },
    { id = "minesweeper", label = "Minesweeper", module = "minesweeper", method = "showGame" },
    { id = "notes", label = "Notes", module = "ink-away", event = "InkAwayLibrary" },
    { id = "stats", label = "Reading days", module = "statistics", event = "ShowCalendarView" },
    { id = "manga", label = "Manga", module = "rakuyomi", event = "StartLibraryView" },
    { id = "dictionary", label = "Dictionary", module = "dictionary", event = "ShowDictionaryLookup" },
    { id = "words", label = "My words", module = "vocabbuilder", event = "ShowVocabBuilder" },
    { id = "timer", label = "Timer", module = "readtimer", event = "ShowTimer" },
    { id = "catalog", label = "Get books", module = "opds", event = "ShowOPDSCatalog" },
    { id = "search", label = "Search", module = "filesearcher", event = "ShowFileSearch" },
    { id = "appstore", label = "App Store", module = "appstore", event = "OpenAppStoreMenu" },
    { id = "today", label = "Read today", module = "statistics", event = "ShowCalendarDayView", fact = true },
    { id = "streak", label = "Days in a row", module = "statistics", event = "ShowCalendarView", fact = true },
}
