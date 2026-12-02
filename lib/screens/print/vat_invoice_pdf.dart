import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:m_sales/models/vat_invoice.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class VatInvoicePdf {
  static const double _pageWidth = 4 * PdfPageFormat.inch;

  Future<pw.Document> build(VatInvoiceInfo info) async {
    final bytes = await rootBundle.load('images/lg_logo.png');
    final logo = pw.MemoryImage(bytes.buffer.asUint8List());
    final money = NumberFormat('#,##0.00');
    final title = pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold);
    final name = pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold);
    const body = pw.TextStyle(fontSize: 8);
    const grid = pw.TextStyle(fontSize: 7);
    final gridHead =
        pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold);

    pw.Widget line(String label, String value) {
      return pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 3),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.4)),
        child: pw.Text('$label: $value', style: body),
      );
    }

    pw.Widget cell(String text, pw.TextStyle style,
        {pw.Alignment align = pw.Alignment.centerLeft}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.fromLTRB(2, 2, 1, 2),
        child: pw.Align(
          alignment: align,
          child: pw.Text(text, style: style),
        ),
      );
    }

    final rows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey300),
        children: [
          cell('Reference', gridHead),
          cell('Description of Goods or Service', gridHead),
          cell('Quantity', gridHead, align: pw.Alignment.centerRight),
          cell('Unit Price', gridHead, align: pw.Alignment.centerRight),
          cell('Amount Excluding VAT (Rs.)', gridHead,
              align: pw.Alignment.centerRight),
        ],
      ),
      ...info.items.map(
        (item) => pw.TableRow(
          children: [
            cell(item.reference, grid),
            cell(item.description, grid),
            cell(_quantityText(item.quantity), grid,
                align: pw.Alignment.centerRight),
            cell(money.format(item.unitPrice), grid,
                align: pw.Alignment.centerRight),
            cell(money.format(item.amountExcludingVat), grid,
                align: pw.Alignment.centerRight),
          ],
        ),
      ),
    ];

    final content = <pw.Widget>[
      pw.Center(child: pw.Image(logo, width: 58, height: 60)),
      pw.SizedBox(height: 4),
      pw.Text(info.supplierName, style: name),
      if (info.supplierAddress1.trim().isNotEmpty)
        pw.Text(info.supplierAddress1, style: body),
      if (info.supplierAddress2.trim().isNotEmpty)
        pw.Text(info.supplierAddress2, style: body),
      if (info.supplierAddress3.trim().isNotEmpty)
        pw.Text(info.supplierAddress3, style: body),
      pw.Text(info.supplierTelephone, style: body),
      pw.SizedBox(height: 6),
      pw.Center(
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 8),
          decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
          child: pw.Text('TAX INVOICE', style: title),
        ),
      ),
      pw.SizedBox(height: 6),
      line('Date of Invoice', info.invoiceDate),
      line('Tax Invoice No', info.taxInvoiceNo),
      line("Supplier's TIN", info.supplierTin),
      line("Supplier's Name", info.supplierName),
      line('Address', info.supplierAddress),
      line('Telephone No', info.supplierTelephone),
      line('Date of Supply', info.dateOfSupply),
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 3),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.4)),
        child: pw.Text(' ', style: body),
      ),
      line("Purchaser's TIN", info.purchaserTin),
      line("Purchaser's Name", info.purchaserName),
      line('Address', info.purchaserAddress),
      line('Telephone No', info.purchaserTelephone),
      line('Place of Supply', info.placeOfSupply),
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 3),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.4)),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('Additional Information if Any', style: gridHead),
            pw.SizedBox(height: 2),
            pw.Text(info.additionalInformation, style: body),
          ],
        ),
      ),
      pw.SizedBox(height: 4),
      pw.Table(
        border: pw.TableBorder.all(width: 0.4),
        columnWidths: const {
          0: pw.FlexColumnWidth(1.05),
          1: pw.FlexColumnWidth(1.9),
          2: pw.FlexColumnWidth(0.75),
          3: pw.FlexColumnWidth(0.95),
          4: pw.FlexColumnWidth(1.4),
        },
        children: rows,
      ),
      pw.Table(
        border: pw.TableBorder.all(width: 0.4),
        columnWidths: const {
          0: pw.FlexColumnWidth(2.4),
          1: pw.FlexColumnWidth(1.2),
        },
        children: [
          _totalRow('Total Value of Supply:', money.format(info.totalValueOfSupply), body),
          _totalRow(
              'VAT Amount (Total Value of Supply 18% Vat Rate)',
              money.format(info.vatAmount),
              body),
          _totalRow(
              'Total Amount/Consideration including VAT',
              money.format(info.totalAmount),
              gridHead),
        ],
      ),
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(3),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.4)),
        child: pw.Text(
          'Total Amount in Words: ${amountInWords(info.totalAmount)}',
          style: body,
        ),
      ),
      pw.Container(
        width: double.infinity,
        constraints: const pw.BoxConstraints(minHeight: 28),
        padding: const pw.EdgeInsets.all(3),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.4)),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('Mode of Payment', style: gridHead),
            pw.SizedBox(height: 2),
            pw.Text(info.paymentMode, style: body),
          ],
        ),
      ),
      pw.SizedBox(height: 8),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(child: _signatureBox('Customer')),
          pw.SizedBox(width: 8),
          pw.Expanded(child: _signatureBox('Rep')),
        ],
      ),
    ];

    final double pageHeight = _pageHeight(info);
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(_pageWidth, pageHeight),
        margin: const pw.EdgeInsets.fromLTRB(0, 8, 40, 8),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: content,
        ),
      ),
    );
    return pdf;
  }
}

pw.TableRow _totalRow(String label, String amount, pw.TextStyle style) {
  return pw.TableRow(
    children: [
      pw.Padding(
        padding: const pw.EdgeInsets.all(2),
        child: pw.Text(label, style: style),
      ),
      pw.Padding(
        padding: const pw.EdgeInsets.fromLTRB(2, 2, 1, 2),
        child: pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(amount, style: style),
        ),
      ),
    ],
  );
}

pw.Widget _signatureBox(String label) {
  return pw.Container(
    height: 52,
    padding: const pw.EdgeInsets.all(4),
    decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.6)),
    child: pw.Column(
      mainAxisAlignment: pw.MainAxisAlignment.end,
      children: [
        pw.Text('----------------', style: const pw.TextStyle(fontSize: 8)),
        pw.SizedBox(height: 2),
        pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
      ],
    ),
  );
}

double _pageHeight(VatInvoiceInfo info) {
  double height = 720;
  height += _lines(info.supplierName, 28) * 12;
  height += _lines(info.supplierAddress, 32) * 12;
  height += _lines(info.purchaserName, 28) * 12;
  height += _lines(info.purchaserAddress, 32) * 12;
  height += _lines(amountInWords(info.totalAmount), 34) * 12;
  for (final item in info.items) {
    final int lines = _lines(item.description, 12);
    height += 18 + (lines * 10);
  }
  return height;
}

int _lines(String text, int perLine) {
  final String trimmed = text.trim();
  if (trimmed.isEmpty || perLine <= 0) {
    return 1;
  }
  return (trimmed.length / perLine).ceil();
}

String _quantityText(double quantity) {
  final text = quantity.toStringAsFixed(3);
  return text.replaceFirst(RegExp(r'\.?0+$'), '');
}

String amountInWords(double amount) {
  final bool negative = amount < 0;
  final double absAmount = amount.abs();
  final int rupees = absAmount.floor();
  int cents = ((absAmount - rupees) * 100).round();
  int whole = rupees;
  if (cents == 100) {
    whole += 1;
    cents = 0;
  }
  final String rupeeWords = _intToWords(whole);
  final String centWords =
      cents == 0 ? '' : ' And Cents ${_intToWords(cents)}';
  final String words = '$rupeeWords$centWords Only';
  return negative ? 'Minus $words' : words;
}

String _intToWords(int value) {
  if (value == 0) {
    return 'Zero';
  }
  final parts = <String>[];
  final int billions = value ~/ 1000000000;
  final int millions = (value ~/ 1000000) % 1000;
  final int thousands = (value ~/ 1000) % 1000;
  final int rest = value % 1000;
  if (billions > 0) {
    parts.add('${_belowThousand(billions)} Billion');
  }
  if (millions > 0) {
    parts.add('${_belowThousand(millions)} Million');
  }
  if (thousands > 0) {
    parts.add('${_belowThousand(thousands)} Thousand');
  }
  if (rest > 0) {
    parts.add(_belowThousand(rest));
  }
  return parts.join(' ');
}

String _belowThousand(int value) {
  const ones = [
    '',
    'One',
    'Two',
    'Three',
    'Four',
    'Five',
    'Six',
    'Seven',
    'Eight',
    'Nine',
    'Ten',
    'Eleven',
    'Twelve',
    'Thirteen',
    'Fourteen',
    'Fifteen',
    'Sixteen',
    'Seventeen',
    'Eighteen',
    'Nineteen',
  ];
  const tens = [
    '',
    '',
    'Twenty',
    'Thirty',
    'Forty',
    'Fifty',
    'Sixty',
    'Seventy',
    'Eighty',
    'Ninety',
  ];
  if (value < 20) {
    return ones[value];
  }
  if (value < 100) {
    final String ten = tens[value ~/ 10];
    final int one = value % 10;
    return one == 0 ? ten : '$ten ${ones[one]}';
  }
  final String hundred = '${ones[value ~/ 100]} Hundred';
  final int rest = value % 100;
  return rest == 0 ? hundred : '$hundred ${_belowThousand(rest)}';
}
