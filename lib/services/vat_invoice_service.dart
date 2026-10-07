import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:m_sales/api/api_consts.dart';
import 'package:m_sales/helper/local_db.dart';
import 'package:m_sales/models/vat_invoice.dart';
import 'package:m_sales/services/auth_service.dart';

class VatInvoiceService {
  Future<List<VatInvoiceListItem>> fetchInvoiceList(int repLocationCode) async {
    final url = Uri.parse(
        '${_mobileSalesUrl()}/InvoiceList?repLocationCode=$repLocationCode');
    final response = await _get(url);
    final data = json.decode(response.body);
    if (data is! List) {
      return [];
    }
    final items = data.whereType<Map>().toList();
    return [
      for (var i = 0; i < items.length; i++)
        VatInvoiceListItem.fromJson(Map<String, dynamic>.from(items[i]), i),
    ];
  }

  Future<VatInvoiceInfo> fetchVatInvoiceInfo(String docNo) async {
    final url = Uri.parse(
        '${_mobileSalesUrl()}/vatInvoiceInfo?docNo=${Uri.encodeQueryComponent(docNo)}');
    final response = await _get(url);
    final data = json.decode(response.body);
    if (data is! Map) {
      throw Exception('VAT invoice was not returned');
    }
    return VatInvoiceInfo.fromJson(Map<String, dynamic>.from(data));
  }

  String _mobileSalesUrl() {
    final String base = BASER_URL.endsWith('/') ? BASER_URL : '$BASER_URL/';
    return '${base}tapi/$TENENT/mobile/mobileSales';
  }

  Future<http.Response> _get(Uri url, {bool allowRetry = true}) async {
    final String accessToken = await Settings.getAccessToken();
    final response = await http.get(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
    );
    if (response.statusCode == 401 && allowRetry) {
      final String? userName = await Settings.getUserName();
      final String? password = await Settings.getPassword();
      if (userName != null &&
          userName.isNotEmpty &&
          password != null &&
          password.isNotEmpty) {
        await AuthService().login(userName, password);
        return _get(url, allowRetry: false);
      }
    }
    if (response.statusCode != 200) {
      print('VAT_INVOICE url: $url');
      print('VAT_INVOICE status: ${response.statusCode}');
      print('VAT_INVOICE reason: ${response.reasonPhrase}');
      print('VAT_INVOICE body: ${response.body}');
      throw Exception('Request failed (${response.statusCode})');
    }
    return response;
  }
}
