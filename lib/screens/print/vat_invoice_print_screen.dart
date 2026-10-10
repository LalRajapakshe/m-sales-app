import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:get/get.dart';
import 'package:m_sales/Widgets/full_screen_loading.dart';
import 'package:m_sales/models/printer_device.dart';
import 'package:m_sales/services/printer_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf_image_renderer/pdf_image_renderer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

class VatInvoicePrintScreen extends StatefulWidget {
  final pw.Document document;
  const VatInvoicePrintScreen({super.key, required this.document});

  @override
  State<VatInvoicePrintScreen> createState() => _VatInvoicePrintScreenState();
}

class _VatInvoicePrintScreenState extends State<VatInvoicePrintScreen> {
  late File file;
  final List<File> filesToPrint = [];
  bool isLoading = true;
  String? loadError;
  final PrinterService bluetoothPrint = PrinterService();
  final List<PrinterDevice> _devices = [];
  String _devicesMsg = '';
  PrinterDevice? selectedDevice;
  StreamSubscription? _printerDiscoverySubscription;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initPrinter();
    });
    try {
      await _writePreview();
    } catch (error) {
      print('VAT_INVOICE preview error: $error');
      if (!mounted) {
        return;
      }
      setState(() {
        loadError = 'VAT invoice could not be loaded';
        isLoading = false;
      });
    }
  }

  Future<void> _writePreview() async {
    final output = await getTemporaryDirectory();
    file = File('${output.path}/vat_invoice.pdf');
    await file.writeAsBytes(await widget.document.save());

    final pdf = PdfImageRendererPdf(path: file.path);
    await pdf.open();
    final int pageCount = await pdf.getPageCount();
    for (var i = 0; i < pageCount; i++) {
      await pdf.openPage(pageIndex: i);
      final size = await pdf.getPageSize(pageIndex: i);
      final img = await pdf.renderPage(
        pageIndex: i,
        x: 0,
        y: 0,
        width: size.width,
        height: size.height,
        scale: 4,
        background: Colors.white,
      );
      final fileToPrint = File('${output.path}/vat_invoice_$i.png');
      await fileToPrint.writeAsBytes(img!);
      filesToPrint.add(fileToPrint);
      await pdf.closePage(pageIndex: i);
    }
    pdf.close();
    if (!mounted) {
      return;
    }
    setState(() {
      isLoading = false;
    });
  }

  Future<void> _initPrinter() async {
    await Permission.bluetooth.request();
    await Permission.bluetoothConnect.request();
    await Permission.bluetoothScan.request();
    bluetoothPrint.discoverPrinters();
    if (!mounted) {
      return;
    }
    await _printerDiscoverySubscription?.cancel();
    _printerDiscoverySubscription = bluetoothPrint.printerDiscoveryStream.listen(
      (val) {
        setState(() {
          if (!_devices.any((element) => element.address == val.address)) {
            _devices.add(val);
          }
          if (_devices.isEmpty) {
            _devicesMsg = 'No Devices';
          }
        });
      },
      onError: (e) => log(e.toString()),
    );
  }

  Future<void> _startPrint(PrinterDevice device) async {
    try {
      await bluetoothPrint.printPdf(
          filesToPrint.map((e) => e.path).toList(), device.address);
    } catch (e) {
      log(e.toString());
    }
  }

  Future<void> _shareToWhatsApp() async {
    try {
      await Share.shareXFiles(
        [
          XFile(
            file.path,
            mimeType: 'application/pdf',
            name: 'vat_invoice.pdf',
          ),
        ],
      );
    } catch (e) {
      log(e.toString());
      Get.snackbar(
        'Error',
        'Could not open WhatsApp',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  @override
  void dispose() {
    _printerDiscoverySubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.orange,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Vat Invoice Print',
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: isLoading
          ? const FullScreenLoading()
          : loadError != null
              ? Center(
                  child: Text(
                    loadError!,
                    style: const TextStyle(color: Colors.red),
                  ),
                )
              : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(15),
                  child: SizedBox(
                    height: 60,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.bluetooth),
                        labelText: 'Bluetooth Device',
                        border: OutlineInputBorder(),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<PrinterDevice>(
                          isExpanded: true,
                          value: selectedDevice,
                          hint: Text(_devicesMsg),
                          onChanged: (PrinterDevice? newValue) {
                            setState(() {
                              selectedDevice = newValue;
                            });
                          },
                          items: _devices.map((PrinterDevice value) {
                            return DropdownMenuItem<PrinterDevice>(
                              value: value,
                              child: Text(value.name),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: PDFView(
                    filePath: file.path,
                    fitPolicy: FitPolicy.WIDTH,
                    enableSwipe: true,
                    autoSpacing: false,
                    pageFling: false,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            if (selectedDevice == null) {
                              Get.snackbar(
                                'Error',
                                'Select Device',
                                backgroundColor: Colors.red,
                                colorText: Colors.white,
                              );
                              return;
                            }
                            _startPrint(selectedDevice!);
                          },
                          child: const Text(
                            'Print',
                            style: TextStyle(fontSize: 15, color: Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange.shade100,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text(
                            'Close',
                            style: TextStyle(fontSize: 15, color: Colors.black),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _initPrinter,
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: IconButton(
                    onPressed: _shareToWhatsApp,
                    iconSize: 36,
                    color: const Color(0xFF25D366),
                    icon: const Icon(Icons.chat),
                  ),
                ),
              ],
            ),
    );
  }
}
