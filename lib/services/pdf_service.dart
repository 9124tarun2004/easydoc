import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/document_model.dart';

/// Service for generating and sharing PDF documents in EasyDoc.
class PdfService {
  /// Generates a professional PDF from a [DocumentModel] and
  /// opens the system share/print dialog.
  Future<void> generateAndSharePdf(DocumentModel document) async {
    final pdf = pw.Document();

    // Load a built-in font (no external font files needed)
    final regularFont = await PdfGoogleFonts.interRegular();
    final boldFont = await PdfGoogleFonts.interBold();
    final titleFont = await PdfGoogleFonts.poppinsBold();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        header: (context) => _buildHeader(document, titleFont, boldFont),
        footer: (context) => _buildFooter(context, regularFont),
        build: (context) => [
          _buildMetaSection(document, boldFont, regularFont),
          pw.SizedBox(height: 20),
          _buildDivider(),
          pw.SizedBox(height: 16),
          _buildContent(document.content, regularFont, boldFont),
        ],
      ),
    );

    // Open the system print/share dialog
    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: '${_sanitizeFilename(document.title)}.pdf',
    );
  }

  /// Generates a PDF and opens the print preview dialog.
  Future<void> generateAndPrintPdf(DocumentModel document) async {
    final pdf = pw.Document();

    final regularFont = await PdfGoogleFonts.interRegular();
    final boldFont = await PdfGoogleFonts.interBold();
    final titleFont = await PdfGoogleFonts.poppinsBold();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        header: (context) => _buildHeader(document, titleFont, boldFont),
        footer: (context) => _buildFooter(context, regularFont),
        build: (context) => [
          _buildMetaSection(document, boldFont, regularFont),
          pw.SizedBox(height: 20),
          _buildDivider(),
          pw.SizedBox(height: 16),
          _buildContent(document.content, regularFont, boldFont),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: '${_sanitizeFilename(document.title)}.pdf',
    );
  }

  // ─── Private PDF Builder Methods ──────────────────────────────────────────

  pw.Widget _buildHeader(
    DocumentModel document,
    pw.Font titleFont,
    pw.Font boldFont,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 12),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.indigo, width: 2),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                document.title,
                style: pw.TextStyle(
                  font: titleFont,
                  fontSize: 18,
                  color: PdfColors.indigo700,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                document.documentType,
                style: pw.TextStyle(
                  font: boldFont,
                  fontSize: 10,
                  color: PdfColors.grey600,
                ),
              ),
            ],
          ),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: pw.BoxDecoration(
              color: PdfColors.indigo50,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Text(
              'EasyDoc AI',
              style: pw.TextStyle(
                font: boldFont,
                fontSize: 10,
                color: PdfColors.indigo700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildMetaSection(
    DocumentModel document,
    pw.Font boldFont,
    pw.Font regularFont,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          _metaItem('Topic', document.topic, boldFont, regularFont),
          _metaItem('Type', document.documentType, boldFont, regularFont),
          _metaItem('Date', document.formattedDate, boldFont, regularFont),
          _metaItem('Words', '~${document.wordCount}', boldFont, regularFont),
        ],
      ),
    );
  }

  pw.Widget _metaItem(
    String label,
    String value,
    pw.Font boldFont,
    pw.Font regularFont,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            font: boldFont,
            fontSize: 8,
            color: PdfColors.grey600,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(
            font: boldFont,
            fontSize: 10,
            color: PdfColors.grey800,
          ),
        ),
      ],
    );
  }

  pw.Widget _buildDivider() {
    return pw.Divider(color: PdfColors.grey300, thickness: 1);
  }

  pw.Widget _buildContent(
    String content,
    pw.Font regularFont,
    pw.Font boldFont,
  ) {
    // Split content into lines and render each line
    final lines = content.split('\n');
    final widgets = <pw.Widget>[];

    for (final line in lines) {
      if (line.trim().isEmpty) {
        widgets.add(pw.SizedBox(height: 6));
        continue;
      }

      // Detect section headers (all caps lines or lines ending with ━)
      final isHeader = line.trim() == line.trim().toUpperCase() &&
          line.trim().length > 3 &&
          !line.trim().startsWith('•') &&
          !line.trim().startsWith('-') &&
          RegExp(r'^[A-Z0-9\s\.\:\/\-]+$').hasMatch(line.trim());

      final isDivider = line.contains('━') || line.contains('─');

      if (isDivider) {
        widgets.add(pw.Divider(color: PdfColors.grey400, thickness: 0.5));
      } else if (isHeader) {
        widgets.add(pw.SizedBox(height: 8));
        widgets.add(pw.Text(
          line.trim(),
          style: pw.TextStyle(
            font: boldFont,
            fontSize: 12,
            color: PdfColors.indigo700,
          ),
        ));
        widgets.add(pw.SizedBox(height: 4));
      } else {
        widgets.add(pw.Text(
          line,
          style: pw.TextStyle(
            font: regularFont,
            fontSize: 10,
            lineSpacing: 4,
            color: PdfColors.grey800,
          ),
        ));
      }
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: widgets,
    );
  }

  pw.Widget _buildFooter(pw.Context context, pw.Font regularFont) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Generated by EasyDoc AI',
            style: pw.TextStyle(
              font: regularFont,
              fontSize: 8,
              color: PdfColors.grey500,
            ),
          ),
          pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: pw.TextStyle(
              font: regularFont,
              fontSize: 8,
              color: PdfColors.grey500,
            ),
          ),
        ],
      ),
    );
  }

  /// Sanitizes a string to be safe for use as a filename
  String _sanitizeFilename(String name) {
    return name
        .replaceAll(RegExp(r'[^\w\s\-]'), '')
        .replaceAll(RegExp(r'\s+'), '_')
        .toLowerCase();
  }
}
