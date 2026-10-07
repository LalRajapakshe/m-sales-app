import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:m_sales/Widgets/full_screen_loading.dart';
import 'package:m_sales/helper/db_helper.dart';
import 'package:m_sales/models/vat_invoice.dart';
import 'package:m_sales/screens/print/vat_invoice_pdf.dart';
import 'package:m_sales/screens/print/vat_invoice_print_screen.dart';
import 'package:m_sales/services/vat_invoice_service.dart';

class VatInvoicePage extends StatefulWidget {
  const VatInvoicePage({super.key});

  @override
  State<VatInvoicePage> createState() => _VatInvoicePageState();
}

class _VatInvoicePageState extends State<VatInvoicePage> {
  final VatInvoiceService _service = VatInvoiceService();
  List<VatInvoiceListItem> invoices = [];
  VatInvoiceListItem? selected;
  bool isLoading = true;
  bool isPrinting = false;
  String? loadError;

  @override
  void initState() {
    super.initState();
    _loadInvoices();
  }

  Future<void> _loadInvoices() async {
    try {
      final docs = await DatabaseHelper.instance.getDocDetails();
      final int? repCode = docs.repCode;
      if (repCode == null || repCode == 0) {
        _showError('Rep code was not found');
        return;
      }
      final list = await _service.fetchInvoiceList(repCode);
      if (!mounted) {
        return;
      }
      setState(() {
        invoices = list;
        loadError = null;
        isLoading = false;
      });
    } catch (error) {
      print('VAT_INVOICE list error: $error');
      _showError('Invoice list could not be loaded');
    }
  }

  Future<void> _print() async {
    final VatInvoiceListItem? invoice = selected;
    final String? docNo = invoice?.selectedValue;
    if (invoice == null || docNo == null || docNo.isEmpty) {
      _showError('Select an invoice');
      return;
    }
    setState(() {
      isPrinting = true;
    });
    try {
      final info = await _service.fetchVatInvoiceInfo(docNo);
      final document = await VatInvoicePdf().build(info);
      if (!mounted) {
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => VatInvoicePrintScreen(document: document),
        ),
      );
    } catch (error) {
      print('VAT_INVOICE print error: $error');
      _showError('VAT invoice could not be loaded');
    } finally {
      if (mounted) {
        setState(() {
          isPrinting = false;
        });
      }
    }
  }

  void _showError(String message) {
    if (mounted) {
      setState(() {
        loadError = message;
        isLoading = false;
      });
    }
    Get.snackbar(
      'Error',
      message,
      backgroundColor: Colors.red,
      colorText: Colors.white,
    );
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
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (loadError != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        loadError!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Invoice',
                      border: OutlineInputBorder(),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<VatInvoiceListItem>(
                        isExpanded: true,
                        value: selected,
                        hint: const Text('Select invoice'),
                        items: invoices.map((invoice) {
                          return DropdownMenuItem<VatInvoiceListItem>(
                            value: invoice,
                            child: Text(
                              invoice.text,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            selected = value;
                          });
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: isPrinting ? null : _print,
                    child: Text(
                      isPrinting ? 'Loading...' : 'Vat Invoice Print',
                      style: const TextStyle(fontSize: 16, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
