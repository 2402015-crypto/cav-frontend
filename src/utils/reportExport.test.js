import assert from 'node:assert/strict'
import test from 'node:test'
import { unzipSync, strFromU8 } from 'fflate'
import { createExcelBlob, createPdfBlob } from './reportExport.js'

test('creates a valid XLSX package with escaped Unicode text and safe inline cells', async () => {
  const blob = await createExcelBlob({
    sheetName: 'Bitácora / empresas',
    columns: [{ key: 'name', label: 'Nombre', width: 24 }],
    rows: [{ name: '=HYPERLINK("https://example.com") áéíóú' }],
  })
  const archive = unzipSync(new Uint8Array(await blob.arrayBuffer()))
  const sheet = strFromU8(archive['xl/worksheets/sheet1.xml'])

  assert.equal(blob.type, 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')
  assert.ok(archive['[Content_Types].xml'])
  assert.match(sheet, /t="inlineStr"/)
  assert.match(sheet, /&quot;https:\/\/example\.com&quot;/)
  assert.match(sheet, /áéíóú/)
  assert.match(sheet, /<pane ySplit="1" topLeftCell="A2"/)
})

test('creates a multipage PDF for long report data', async () => {
  const rows = Array.from({ length: 100 }, (_, index) => ({
    id: `RE-${index + 1}`,
    action: `Acción administrativa ${index + 1}`,
  }))
  const blob = await createPdfBlob({
    title: 'Historial de registros',
    period: '2026-01-01 a 2026-01-31',
    columns: [
      { key: 'id', label: 'ID' },
      { key: 'action', label: 'Acción' },
    ],
    rows,
  })
  const pdf = await blob.text()

  assert.equal(blob.type, 'application/pdf')
  assert.ok(pdf.startsWith('%PDF-'))
  assert.ok((pdf.match(/\/Type \/Page\b/g) || []).length > 1)
})
