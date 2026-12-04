const { PDFDocument } = require('pdf-lib');

// Recorta páginas de um PDF.
// Modo simples: ?url=...&pages=1,2 (ou &page=1).
// Modo junto: ?parts=[{"url":"...","pages":[1,2]},{"url":"...","pages":[5]}]
//   junta num PDF só, na ordem dada (contracheque + 13º 1ª parcela + 13º 2ª parcela).
module.exports = async (req, res) => {
  try {
    const { url, page, pages, parts } = req.query;

    let list = [];
    if (parts) {
      try { list = JSON.parse(parts); } catch { return res.status(400).send('parts precisa ser JSON'); }
      if (!Array.isArray(list)) return res.status(400).send('parts precisa ser uma lista');
    } else {
      if (!url) return res.status(400).send('Missing url parameter');
      let pageList = [];
      if (pages) pageList = pages.split(',').map(p => parseInt(p.trim(), 10));
      else if (page) pageList = [parseInt(page, 10)];
      else return res.status(400).send('Missing page or pages parameter');
      list = [{ url, pages: pageList }];
    }

    const newPdf = await PDFDocument.create();
    const cache = {};
    for (const part of list) {
      if (!part || !part.url || !Array.isArray(part.pages)) continue;
      if (!cache[part.url]) {
        const response = await fetch(part.url);
        if (!response.ok) return res.status(500).send('Failed to fetch PDF');
        cache[part.url] = await PDFDocument.load(await response.arrayBuffer());
      }
      const pdfDoc = cache[part.url];
      for (const pageNum of part.pages.map(Number)) {
        if (pageNum < 1 || pageNum > pdfDoc.getPageCount()) continue;
        const [copiedPage] = await newPdf.copyPages(pdfDoc, [pageNum - 1]);
        newPdf.addPage(copiedPage);
      }
    }
    if (newPdf.getPageCount() === 0) return res.status(400).send('Nenhuma página válida');

    const outputBytes = await newPdf.save();

    res.setHeader('Content-Type', 'application/pdf');
    res.setHeader('Content-Disposition', 'attachment; filename=page.pdf');
    res.send(Buffer.from(outputBytes));
  } catch (err) {
    res.status(500).send('Error: ' + err.message);
  }
};
