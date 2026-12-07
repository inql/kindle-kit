-- Highlights export (built-in exporter): Markdown into <KOReader folder>/clipboard.
-- Not in the library, or the files would show up as books.
return {
    reader = { exporter = { markdown = { enabled = true } } },
}
