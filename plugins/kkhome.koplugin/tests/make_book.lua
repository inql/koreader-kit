-- A small EPUB folder with a drawn cover, for the home screen test.
-- usage: luajit make_book.lua <dir> <title> <shape 1-3> <authors, with | between> [series] [number] [description]
local dir, title, shape, authors, series, number = arg[1], arg[2], tonumber(arg[3]), arg[4], arg[5], arg[6]
local extra = authors:gsub("[^|]+", "<dc:creator>%0</dc:creator>"):gsub("|", "")
if series then
    extra = extra .. ('<meta name="calibre:series" content="%s"/><meta name="calibre:series_index" content="%s"/>'):format(series, number)
end
if arg[7] then extra = extra .. "<dc:description>" .. arg[7] .. "</dc:description>" end
local function write(name, s)
    local f = assert(io.open(dir .. "/" .. name, "w"))
    f:write(s)
    f:close()
end
local art = {
    '<rect width="600" height="900" fill="#333"/><circle cx="300" cy="380" r="170" fill="#ddd"/><circle cx="360" cy="340" r="150" fill="#333"/>',
    '<rect width="600" height="900" fill="#ddd"/><path d="M0 640L170 380L300 560L430 300L600 640V900H0z" fill="#444"/>',
    '<rect width="600" height="900" fill="#888"/><path d="M0 500Q150 420 300 500T600 500V900H0z" fill="#eee"/><path d="M0 600Q150 520 300 600T600 600V900H0z" fill="#555"/>',
}
local ink = shape == 1 and "#fff" or "#111"
write("mimetype", "application/epub+zip")
write("META-INF/container.xml", [[<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="book.opf" media-type="application/oebps-package+xml"/></rootfiles></container>]])
write("cover.svg", ([[<svg xmlns="http://www.w3.org/2000/svg" width="600" height="900" viewBox="0 0 600 900">%s<text x="300" y="120" font-size="54" text-anchor="middle" fill="%s">%s</text></svg>]]):format(art[shape], ink, title))
write("book.opf", ([[<?xml version="1.0"?><package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">%s</dc:identifier><dc:title>%s</dc:title>%s<dc:language>en</dc:language><meta name="cover" content="cover"/></metadata><manifest><item id="cover" href="cover.svg" media-type="image/svg+xml"/><item id="c1" href="c1.xhtml" media-type="application/xhtml+xml"/></manifest><spine><itemref idref="c1"/></spine></package>]]):format(title, title, extra))
write("c1.xhtml", ([[<html xmlns="http://www.w3.org/1999/xhtml"><head><title>%s</title></head><body><h1>%s</h1>%s</body></html>]]):format(title, title, ("<p>Test text for the home screen, long enough to fill some pages.</p>"):rep(200)))
