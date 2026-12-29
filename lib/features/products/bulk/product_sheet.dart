import 'dart:convert';
import 'dart:io' as io;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:csv/csv.dart';
import 'package:xml/xml.dart';

const sheetHeaders = [
  'SKU',
  'Nama',
  'Harga jual',
  'Kategori',
  'Stok',
  'Harga beli',
  'Barcode',
  'Satuan'
];
const priceHeaders = ['SKU', 'Nama', 'Harga jual'];
const maxSheetBytes = 4 * 1024 * 1024;
const maxSheetRows = 2000;
const _maxXmlBytes = 6 * 1024 * 1024;

class SheetError implements Exception {
  const SheetError(this.message);
  final String message;
  @override
  String toString() => message;
}

List<List<String>> readProductSheet(Uint8List bytes, {required bool excel}) {
  if (bytes.isEmpty || bytes.length > maxSheetBytes) {
    throw const SheetError('Pilih berkas berisi data hingga 4 MB.');
  }
  try {
    final rows = excel ? _readExcel(bytes) : _readCsv(utf8.decode(bytes));
    if (rows.length > maxSheetRows + 1) {
      throw const SheetError(
          'Pisahkan data menjadi berkas berisi maksimal 2.000 produk.');
    }
    if (rows.length < 2 ||
        !rows.skip(1).any((r) => r.any((s) => s.trim().isNotEmpty))) {
      throw const SheetError('Tambahkan produk di bawah judul kolom.');
    }
    return rows;
  } on SheetError {
    rethrow;
  } catch (_) {
    throw const SheetError(
        'Berkas tidak terbaca. Gunakan templat Excel satu lembar atau CSV UTF-8.');
  }
}

List<List<String>> _readCsv(String raw) {
  final first = const LineSplitter().convert(raw).first;
  final sep = ['\t', ';', ','].firstWhere(first.contains, orElse: () => ',');
  final reader = CsvToListConverter(
      fieldDelimiter: sep,
      eol: '\n',
      shouldParseNumbers: false,
      allowInvalid: false);
  final result = <List<String>>[];
  for (final line in const LineSplitter().convert(raw)) {
    if (result.length > maxSheetRows || line.length > 8192) {
      throw const SheetError(
          'Gunakan maksimal 2.000 produk dengan teks singkat.');
    }
    if (line.trim().isEmpty) {
      result.add([]);
      continue;
    }
    try {
      final row = reader.convert<String>(line).single;
      if (row.length > 16) throw const FormatException();
      result.add(row);
    } catch (_) {
      throw SheetError(
          'Baris ${result.length + 1} tidak terbaca. Periksa tanda kutip dan pemisah kolom.');
    }
  }
  return result;
}

// Never extract files or follow external relationships. Limit actual output
// in addition to checking the size declared in the zip directory.
class _LimitedSink implements Sink<List<int>> {
  final bytes = BytesBuilder();
  @override
  void add(List<int> chunk) {
    if (bytes.length + chunk.length > _maxXmlBytes) {
      throw const SheetError(
          'Lembar Excel terlalu besar. Bagi menjadi beberapa berkas.');
    }
    bytes.add(chunk);
  }

  @override
  void close() {}
}

XmlDocument _xml(ZipFileHeader entry) {
  if (entry.uncompressedSize > _maxXmlBytes ||
      entry.generalPurposeBitFlag.isOdd ||
      entry.file!.flags.isOdd ||
      !const [0, 8].contains(entry.compressionMethod)) {
    throw const SheetError('Gunakan Excel tanpa sandi, maksimal 2.000 produk.');
  }
  final raw = entry.file!.getStream(decompress: false).toUint8List();
  final output = _LimitedSink();
  if (entry.compressionMethod == 0) {
    output.add(raw);
  } else {
    final z = io.ZLibDecoder(raw: true).startChunkedConversion(output);
    z.add(raw);
    z.close();
  }
  final bytes = output.bytes.takeBytes();
  if (bytes.length != entry.uncompressedSize ||
      getCrc32(bytes) != entry.crc32) {
    throw const SheetError('Isi Excel rusak. Simpan ulang dari sumber.');
  }
  final value = utf8.decode(bytes);
  if (value.contains('<!DOCTYPE') ||
      value.contains('<!ENTITY') ||
      '<'.allMatches(value).length > 300000) {
    throw const SheetError('Gunakan lembar sederhana tanpa objek tambahan.');
  }
  return XmlDocument.parse(value);
}

List<List<String>> _readExcel(Uint8List bytes) {
  final directory = ZipDirectory()..read(InputMemoryStream(bytes));
  final entries = {for (final f in directory.fileHeaders) f.filename: f};
  final sheets = entries.keys
      .where((n) => RegExp(r'^xl/worksheets/[^/]+\.xml$').hasMatch(n));
  if (entries.length != directory.fileHeaders.length ||
      entries.length > 128 ||
      sheets.length != 1 ||
      !entries.containsKey('xl/workbook.xml') ||
      entries.keys.any(
          (n) => n.endsWith('.bin') || n.startsWith('xl/externalLinks/'))) {
    throw const SheetError(
        'Gunakan satu lembar XLSX tanpa makro atau tautan luar.');
  }
  String rich(XmlElement e) =>
      e.findAllElements('t').map((t) => t.innerText).join();
  final strings = entries['xl/sharedStrings.xml'];
  final shared = strings == null
      ? <String>[]
      : _xml(strings).findAllElements('si').map(rich).toList();
  final doc = _xml(entries[sheets.single]!);
  final table = <List<String>>[];
  for (final row in doc.findAllElements('row')) {
    final line = int.parse(row.getAttribute('r')!);
    if (line <= table.length || line > maxSheetRows + 1) {
      throw const SheetError(
          'Gunakan baris 1 untuk judul dan isi hingga 2.000 produk.');
    }
    while (table.length < line) {
      table.add([]);
    }
    final cells = table.last;
    for (final cell in row.findElements('c')) {
      final ref = cell.getAttribute('r')!;
      final col = ref.codeUnitAt(0) - 65;
      if (col < cells.length || col >= 16 || ref.substring(1) != '$line') {
        throw SheetError(
            'Susunan kolom baris $line tidak sesuai. Salin data ke templat.');
      }
      if (cell.findElements('f').isNotEmpty) {
        throw SheetError(
            'Sel $ref berisi rumus. Tempel sebagai nilai terlebih dahulu.');
      }
      final type = cell.getAttribute('t') ?? 'n';
      final value = cell.getElement('v')?.innerText ?? '';
      final raw = switch (type) {
        'inlineStr' => rich(cell),
        's' => shared[int.parse(value)],
        'str' || 'n' => value,
        _ => throw SheetError('Ubah sel $ref menjadi teks atau angka biasa.'),
      };
      if (type == 'n' &&
          raw.isNotEmpty &&
          table.length > 1 &&
          table.first.length > col &&
          const {'sku', 'kode', 'kode produk', 'barcode', 'kode batang'}
              .contains(table.first[col].trim().toLowerCase())) {
        throw SheetError(
            'Sel $ref harus berupa teks. Periksa angka nol di depan kode dan masukkan kembali sebagai teks.');
      }
      while (cells.length < col) {
        cells.add('');
      }
      cells.add(raw);
    }
  }
  if (table.isNotEmpty) {
    for (final row in table.skip(1)) {
      while (row.length < table.first.length) {
        row.add('');
      }
    }
  }
  return table;
}

bool unsafeCell(String v) =>
    RegExp(r'^[=+@\-＝＋＠－]|[\x00-\x1f\x7f\uFFFD]').hasMatch(v.trim());

Uint8List productFile(List<List<String>> rows, {required bool excel}) {
  if (!excel) {
    if (rows.expand((r) => r).any(unsafeCell)) {
      throw const SheetError(
          'Ada teks yang berisiko menjadi rumus CSV. Gunakan ekspor Excel dan periksa teks produk.');
    }
    return utf8.encode('\uFEFF${const ListToCsvConverter().convert(rows)}');
  }
  return _writeExcel(rows);
}

Uint8List _writeExcel(List<List<String>> rows) {
  final archive = Archive();
  void part(String name, String xml) {
    archive.addFile(
        ArchiveFile.string(name, '<?xml version="1.0" encoding="UTF-8"?>$xml'));
  }

  const ns = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  const rel =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const pkg = 'http://schemas.openxmlformats.org/package/2006/relationships';
  const mime = 'application/vnd.openxmlformats-officedocument.spreadsheetml';
  part(
      '[Content_Types].xml',
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
          '<Default Extension="xml" ContentType="application/xml"/>'
          '<Override PartName="/xl/workbook.xml" ContentType="$mime.sheet.main+xml"/>'
          '<Override PartName="/xl/styles.xml" ContentType="$mime.styles+xml"/>'
          '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="$mime.worksheet+xml"/></Types>');
  part('_rels/.rels',
      '<Relationships xmlns="$pkg"><Relationship Id="rId1" Type="$rel/officeDocument" Target="xl/workbook.xml"/></Relationships>');
  part('xl/workbook.xml',
      '<workbook xmlns="$ns" xmlns:r="$rel"><sheets><sheet name="Produk" sheetId="1" r:id="rId1"/></sheets></workbook>');
  part(
      'xl/_rels/workbook.xml.rels',
      '<Relationships xmlns="$pkg"><Relationship Id="rId1" Type="$rel/worksheet" Target="worksheets/sheet1.xml"/>'
          '<Relationship Id="rId2" Type="$rel/styles" Target="styles.xml"/></Relationships>');
  part(
      'xl/styles.xml',
      '<styleSheet xmlns="$ns"><fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><color rgb="FFFFFFFF"/><sz val="11"/><name val="Calibri"/></font></fonts>'
          '<fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FFAD1328"/><bgColor indexed="64"/></patternFill></fill></fills>'
          '<borders count="1"><border/></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
          '<cellXfs count="3"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
          '<xf numFmtId="49" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
          '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFill="1" applyFont="1"/></cellXfs>'
          '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>');
  final out = StringBuffer(
      '<worksheet xmlns="$ns"><sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews><cols>');
  const widths = [22, 36, 18, 24, 14, 18, 24, 16, 15, 22, 14, 18];
  for (var c = 0; c < rows.first.length; c++) {
    final style = c == 0 || c == 6 ? ' style="1"' : '';
    out.write(
        '<col min="${c + 1}" max="${c + 1}" width="${widths[c]}" customWidth="1"$style/>');
  }
  out.write('</cols><sheetData>');
  for (var i = 0; i < rows.length; i++) {
    out.write('<row r="${i + 1}"${i == 0 ? ' ht="24" customHeight="1"' : ''}>');
    for (var c = 0; c < rows[i].length; c++) {
      final ref = '${String.fromCharCode(65 + c)}${i + 1}', value = rows[i][c];
      if (value.isEmpty) continue;
      if (i > 0 &&
          const [2, 4, 5].contains(c) &&
          RegExp(r'^\d+$').hasMatch(value)) {
        out.write('<c r="$ref"><v>$value</v></c>');
      } else {
        final style = i == 0 ? 2 : (c == 0 || c == 6 ? 1 : 0);
        out.write(
            '<c r="$ref" s="$style" t="inlineStr"><is><t xml:space="preserve">${XmlText(value).toXmlString()}</t></is></c>');
      }
    }
    out.write('</row>');
  }
  part('xl/worksheets/sheet1.xml', '$out</sheetData></worksheet>');
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
