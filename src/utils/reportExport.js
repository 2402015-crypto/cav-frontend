const XLSX_MIME_TYPE = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'

function escapeXml(value) {
  return String(value ?? '')
    .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F]/g, '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;')
}

function columnName(index) {
  let name = ''
  let value = index
  while (value > 0) {
    const remainder = (value - 1) % 26
    name = String.fromCharCode(65 + remainder) + name
    value = Math.floor((value - 1) / 26)
  }
  return name
}

function cellXml(reference, value, isHeader = false) {
  const text = String(value ?? '')
  const preserveSpace = /^\s|\s$/.test(text) ? ' xml:space="preserve"' : ''
  return `<c r="${reference}" t="inlineStr"${isHeader ? ' s="1"' : ''}><is><t${preserveSpace}>${escapeXml(text)}</t></is></c>`
}

export async function createExcelBlob({ columns, rows, sheetName = 'Reporte' }) {
  if (!Array.isArray(columns) || columns.length === 0 || !Array.isArray(rows)) {
    throw new TypeError('Se requieren columnas y filas válidas para crear el archivo Excel.')
  }

  const { strToU8, zipSync } = await import('fflate')
  const safeSheetName = String(sheetName).replace(/[\[\]*?/\\:]/g, ' ').slice(0, 31) || 'Reporte'
  const allRows = [
    columns.map(column => column.label),
    ...rows.map(row => columns.map(column => row[column.key])),
  ]
  const lastCell = `${columnName(columns.length)}${Math.max(allRows.length, 1)}`
  const sheetRows = allRows.map((row, rowIndex) => {
    const cells = row.map((value, columnIndex) => cellXml(
      `${columnName(columnIndex + 1)}${rowIndex + 1}`,
      value,
      rowIndex === 0,
    )).join('')
    return `<row r="${rowIndex + 1}">${cells}</row>`
  }).join('')
  const columnWidths = columns.map((column, index) => {
    const width = Math.min(60, Math.max(8, Number(column.width) || 18))
    return `<col min="${index + 1}" max="${index + 1}" width="${width}" customWidth="1"/>`
  }).join('')
  const files = {
    '[Content_Types].xml': `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>`,
    '_rels/.rels': `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>`,
    'xl/workbook.xml': `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="${escapeXml(safeSheetName)}" sheetId="1" r:id="rId1"/></sheets></workbook>`,
    'xl/_rels/workbook.xml.rels': `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>`,
    'xl/styles.xml': `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><color rgb="FFFFFFFF"/><sz val="11"/><name val="Calibri"/></font></fonts><fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FF355B50"/><bgColor indexed="64"/></patternFill></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/></cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>`,
    'xl/worksheets/sheet1.xml': `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><dimension ref="A1:${lastCell}"/><sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews><cols>${columnWidths}</cols><sheetData>${sheetRows}</sheetData><autoFilter ref="A1:${lastCell}"/></worksheet>`,
  }

  const encodedFiles = Object.fromEntries(
    Object.entries(files).map(([path, content]) => [path, strToU8(content)]),
  )

  return new Blob([zipSync(encodedFiles, { level: 6 })], { type: XLSX_MIME_TYPE })
}

export async function createPdfBlob({ title, period, columns, rows }) {
  if (!Array.isArray(columns) || columns.length === 0 || !Array.isArray(rows)) {
    throw new TypeError('Se requieren columnas y filas válidas para crear el archivo PDF.')
  }

  const [{ jsPDF }, { default: autoTable }] = await Promise.all([
    import('jspdf'),
    import('jspdf-autotable'),
  ])
  const document = new jsPDF({ orientation: 'landscape', unit: 'mm', format: 'a4' })
  const margin = { top: 28, right: 10, bottom: 14, left: 10 }

  document.setProperties({ title, subject: period })
  autoTable(document, {
    head: [columns.map(column => column.label)],
    body: rows.map(row => columns.map(column => String(row[column.key] ?? '—'))),
    theme: 'grid',
    margin,
    showHead: 'everyPage',
    pageBreak: 'auto',
    rowPageBreak: 'auto',
    styles: {
      font: 'helvetica',
      fontSize: 7,
      cellPadding: 2,
      overflow: 'linebreak',
      valign: 'middle',
    },
    headStyles: { fillColor: [53, 91, 80], textColor: 255, fontStyle: 'bold' },
    didDrawPage: () => {
      const page = document.internal.getCurrentPageInfo().pageNumber
      document.setFontSize(12)
      document.text(title, margin.left, 13)
      document.setFontSize(8)
      document.text(`Periodo: ${period}`, margin.left, 19)
      document.text(
        `Página ${page}`,
        document.internal.pageSize.getWidth() - margin.right,
        document.internal.pageSize.getHeight() - 5,
        { align: 'right' },
      )
    },
  })

  return document.output('blob')
}

export function downloadBlob(blob, filename) {
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = filename
  link.click()
  link.remove()
  window.setTimeout(() => URL.revokeObjectURL(url), 1000)
}
