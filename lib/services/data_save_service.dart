import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:m_sales/api/api_consts.dart';
import 'package:m_sales/helper/db_helper.dart';
import 'package:m_sales/helper/local_db.dart';
import 'package:m_sales/models/cheque.dart';
import 'package:m_sales/models/customer.dart';
import 'package:m_sales/models/doc_details.dart';
import 'package:m_sales/models/invoice.dart';
import 'package:m_sales/models/invoice_save_body.dart';
import 'package:http/http.dart' as http;
import 'package:m_sales/models/reciept.dart';
import 'package:m_sales/models/reciept_save_body.dart';
import 'package:m_sales/models/setting_types.dart';
import 'package:m_sales/models/settlement_save_body.dart';

enum SaveSendFailure { none, noConnection, rejected }

class SaveDataService {
  DateTime now = DateTime.now();
  DateFormat formatter = DateFormat('yyyy-MM-dd HH:mm:ss');
  SaveSendFailure lastSendFailure = SaveSendFailure.none;

  void _beginSend() {
    lastSendFailure = SaveSendFailure.none;
  }

  void _failRejected() {
    lastSendFailure = SaveSendFailure.rejected;
  }

  void _failUnreachable(Object error) {
    print('Save records unreachable: $error');
    lastSendFailure = SaveSendFailure.noConnection;
  }

  Future<bool> saveInvoices(List<InvoiceSaveBody> bodyList) async {
    _beginSend();
    List body = [];
    bodyList.forEach((itm) {
      body.add(itm.toJson());
    });
    String accessToken = await Settings.getAccessToken();
    final url =
        Uri.parse('$BASER_URL/tapi/$TENENT/mobile/mobileSales/SaveInvoice');
    try {
      final response = await http
          .post(url,
              headers: {
                'Content-Type': 'application/json',
                "Authorization": "Bearer $accessToken"
              },
              body: jsonEncode(body))
          .timeout(const Duration(seconds: 45));
      if (response.statusCode == 200) {
        return true;
      } else {
        print(
            'SaveInvoice FAILED status: ${response.statusCode} body: ${response.body}');
        _logLong('SaveInvoice request JSON: ', jsonEncode(body));
        _failRejected();
        return false;
      }
    } catch (error) {
      _logLong('SaveInvoice request JSON: ', jsonEncode(body));
      _failUnreachable(error);
      return false;
    }
  }

  // Android logcat truncates/interleaves long lines, which garbled the
  // previous single-line payload print.
  void _logLong(String prefix, String text) {
    const int chunkSize = 800;
    for (int i = 0; i < text.length; i += chunkSize) {
      final int end =
          (i + chunkSize < text.length) ? i + chunkSize : text.length;
      print('$prefix[${i ~/ chunkSize}] ${text.substring(i, end)}');
    }
  }

  Future<bool> saveReciepts(List<RecieptSaveBody> bodyList) async {
    _beginSend();
    List body = [];
    bodyList.forEach((itm) {
      body.add(itm.toJson());
    });
    String accessToken = await Settings.getAccessToken();
    final url =
        Uri.parse('$BASER_URL/tapi/$TENENT/mobile/mobileSales/SaveReceipt');
    try {
      final response = await http
          .post(url,
              headers: {
                'Content-Type': 'application/json',
                "Authorization": "Bearer $accessToken"
              },
              body: jsonEncode(body))
          .timeout(const Duration(seconds: 45));
      print(url);
      for (var element in bodyList) {
        print(element.toJson());
      }
      print('SaveReceipt status: ${response.statusCode} body: ${response.body}');
      if (response.statusCode == 200) {
        return true;
      } else {
        _failRejected();
        return false;
      }
    } catch (error) {
      print('SaveReceipt ERROR: $error');
      _failUnreachable(error);
      return false;
    }
  }

  Future<bool> saveSettlements(List<SettlementSaveBody> bodyList) async {
    _beginSend();
    List body = [];
    bodyList.forEach((itm) {
      body.add(itm.toJson());
    });
    if (bodyList.isEmpty) {
      return true;
    }
    String accessToken = await Settings.getAccessToken();
    final url =
        Uri.parse('$BASER_URL/tapi/$TENENT/mobile/mobileSales/SaveSettlement');
    try {
      final response = await http
          .post(url,
              headers: {
                'Content-Type': 'application/json',
                "Authorization": "Bearer $accessToken"
              },
              body: jsonEncode(body))
          .timeout(const Duration(seconds: 45));
      print(url);
      for (var element in bodyList) {
        print(element.toJson());
      }
      print(
          'SaveSettlement status: ${response.statusCode} body: ${response.body}');
      if (response.statusCode == 200) {
        return true;
      } else {
        _failRejected();
        return false;
      }
    } catch (error) {
      print('SaveSettlement ERROR: $error');
      _failUnreachable(error);
      return false;
    }
  }

  Future<bool> getDocAttribute() async {
    String accessToken = await Settings.getAccessToken();
    // int? lastInvId = await getLastInvoiceId();
    // int? lastRecieptId = await getLastRecieptId();
    String? userId = await Settings.getUserID();

    final url = Uri.parse(
        '$BASER_URL/tapi/$TENENT/mobile/mobileSales/SyncDocAttributeMaster?RepId=$userId');
    try {
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          "Authorization": "Bearer $accessToken"
        },
      );
      print(url);
      // for (var element in bodyList) {
      //   print(element.toJson());
      // }
      print(response.body);
      if (response.statusCode != 200) {
        print('DOC SYNC - failed');
        print('DOC SYNC - URL: $url');
        print('DOC SYNC - status: ${response.statusCode}');
        print('DOC SYNC - body: ${response.body}');
        return false;
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        print('DOC SYNC - invalid response shape');
        print('DOC SYNC - URL: $url');
        print('DOC SYNC - status: ${response.statusCode}');
        print('DOC SYNC - body: ${response.body}');
        return false;
      }
      final DocDetails serverDoc =
          DocDetails.fromJson(Map<String, dynamic>.from(decoded));
      if (serverDoc.repCode == null || serverDoc.repCode == 0) {
        print('DOC SYNC - response has no rep code');
        print('DOC SYNC - URL: $url');
        print('DOC SYNC - status: ${response.statusCode}');
        print('DOC SYNC - body: ${response.body}');
        return false;
      }
      DocDetails localDocDetails =
          await DatabaseHelper.instance.getDocDetails();
      final bool hasLocalRow =
          localDocDetails.repCode != null && localDocDetails.repCode != 0;
      final bool sameRep = hasLocalRow &&
          serverDoc.repCode != null &&
          localDocDetails.repCode == serverDoc.repCode;

      if (!hasLocalRow || !sameRep) {
        await DatabaseHelper.instance.insertDoc(serverDoc);
      } else {
        await DatabaseHelper.instance.insertDoc(DocDetails(
          repCode: serverDoc.repCode ?? localDocDetails.repCode,
          invCode: serverDoc.invCode ?? localDocDetails.invCode,
          repName: serverDoc.repName ?? localDocDetails.repName,
          cashReceCode:
              serverDoc.cashReceCode ?? localDocDetails.cashReceCode,
          bankReceCode:
              serverDoc.bankReceCode ?? localDocDetails.bankReceCode,
          returnCode: serverDoc.returnCode ?? localDocDetails.returnCode,
          repShortCode:
              serverDoc.repShortCode ?? localDocDetails.repShortCode,
          docNoLength: serverDoc.docNoLength ?? localDocDetails.docNoLength,
          invLastNo:
              _maxLastNo(localDocDetails.invLastNo, serverDoc.invLastNo),
          cashReceLastNo: _maxLastNo(
              localDocDetails.cashReceLastNo, serverDoc.cashReceLastNo),
          bankReceLastNo: _maxLastNo(
              localDocDetails.bankReceLastNo, serverDoc.bankReceLastNo),
          returnLastNo: _maxLastNo(
              localDocDetails.returnLastNo, serverDoc.returnLastNo),
        ));
      }
      return true;
    } catch (error) {
      print('DOC SYNC - error: $error');
      print('DOC SYNC - URL: $url');
      return false;
    }
  }

  int _maxLastNo(int? localValue, int? serverValue) {
    final int local = localValue ?? 0;
    final int server = serverValue ?? 0;
    return local > server ? local : server;
  }

  // main Functions

  getInvoiceList(String? customerId) async {
    List<Invoice> invoiceList = [];
    String? userId = await Settings.getUserID();
    if (customerId != null) {
      invoiceList = await DatabaseHelper.instance
          .getAllInvoicesByCustomer(userId!, customerId);
    } else {
      invoiceList = await DatabaseHelper.instance.getAllInvoices(userId!);
    }

    SettingTypes settingType = await DatabaseHelper.instance.getSettingType();
    DocDetails docs = await DatabaseHelper.instance.getDocDetails();

    String? tripCode = await Settings.getGinStuHdrFgnRefCode();
    List<InvoiceSaveBody> finalInvoiceList = [];
    for (var inv in invoiceList) {
      Customer customer = await DatabaseHelper.instance
          .getCustomersByCustomerId(inv.chtAccAccNo!);
      List<Item> itemList = [];
      for (var itm in inv.items!) {
        final double unitPrice = itm.item!.itMstDefualtPrice!;
        final double qty = itm.selectedQuantity ?? 0.00;
        final double unitVat = getVatForItem(
            unitPrice, inv.vatIncExc!, inv.tax! != 0.00 ? true : false);
        final bool isReturnLine = inv.isReturn == 'true';
        itemList.add(Item(
            headerId: inv.items!.indexOf(itm),
            itemCode: itm.item!.ginStuAlise,
            itemId: itm.item!.ginStuItemCode,
            itemName: itm.item!.ginStuName,
            unitId: 0,
            unitPrice: unitPrice,
            lineNo: 0,
            quantity: itm.selectedQuantity,
            vatAmount: unitVat * qty,
            grossAmount:
                (inv.tax! != 0.00 ? unitPrice - unitVat : unitPrice) * qty,
            netAmount: unitPrice * qty,
            isSync: true,
            batchNo: isReturnLine ? itm.item!.ginBatchNo : null,
            isFresh: isReturnLine ? itm.item!.isFresh : null,
            isExpired: isReturnLine ? itm.item!.isExpired : null,
            isDamaged: isReturnLine ? itm.item!.isDamaged : null,
            returnReason: isReturnLine ? itm.item!.returnReason : null));
      }
      String? docTime = inv.items!.isNotEmpty ? inv.items!.first.docTime : null;
      if (docTime == null) {
        final DateTime? invoiceSavedAt = DateTime.tryParse(inv.dateTime ?? '');
        if (invoiceSavedAt != null) {
          docTime = DateFormat('HH:mm:ss').format(invoiceSavedAt);
        }
      }
      double balanceAmt = _money(await getBalanceAmountForInvoice(
          inv.invoiceId!, inv.netTotal!));
      finalInvoiceList.add(InvoiceSaveBody(
          invoiceId: invoiceList.indexOf(inv),
          invoiceNo: inv.invoiceId,
          docDate: inv.dateTime,
          docType: inv.isReturn == 'true' ? 'RTN' : 'INV',
          customerId: int.tryParse(inv.chtAccAccNo!),
          customerCode: customer.chtAccAlias,
          customerName: customer.chtAccName,
          docTime: docTime,
          locationId: docs.repCode,
          status: 'ACTIVE',
          tripCode: tripCode,
          payMode: settingType.payModeBase == 'YES' ? inv.payMode : 'N/A',
          printCount: 0,
          lineNo: 0,
          mainAmt: inv.tax! + inv.netTotal!,
          balanceAmt: balanceAmt,
          lineItems: itemList,
          isSync: true));
    }

    return finalInvoiceList;
  }

  /* getAllReceipts() async {
    String? userId = await Settings.getUserID();
    List<Reciept> list = await DatabaseHelper.instance.getAllReciepts();
    List<RecieptSaveBody> finalRecieptList = [];
    // List<Cheque> chequeList = await DatabaseHelper.instance.getAllCheques();
    SettingTypes settingType = await DatabaseHelper.instance.getSettingType();

    list.forEach((element) async {
      Customer customer = await getCustomerByInvoiceId(element.invoiceId!);
      // Cheque cheque = Cheque.empty();
      // if (element.payMode == 'Cheque') {
      //   cheque = chequeList.firstWhere((chq) {
      //     return chq.recieptId == element.recieptId;
      //   });
      // }

      double balanceAmount =
          await getBalanceAmountForReciept(element.recieptId!, element.paid!);
      finalRecieptList.add(RecieptSaveBody(
          receiptId: list.indexOf(element),
          receiptNo: element.recieptId,
          docDate: element.dateTime,
          customerId: customer.chtAccAccNo,
          customerCode: customer.chtAccAlias,
          customerName: customer.chtAccName,
          status: 'ACTIVE',
          payMode: element.payMode,
          chequeDate: element.chequeDate ?? '',
          chequeNo: element.chequeNo ?? '',
          bankCode: element.bankCode ?? '',
          branchCode: element.branchCode ?? '',
          accountNo: element.accountNo ?? '',
          amount: element.selectedAmount,
          balanceAmount: balanceAmount,
          isSync: true));
    });
    return finalRecieptList;
  } */
 Future<List<RecieptSaveBody>> getAllReceipts() async {
  String? userId = await Settings.getUserID();
  final String currentTrip =
      _limitTripCode(await Settings.getGinStuHdrFgnRefCode());

  List<Reciept> list =
      await DatabaseHelper.instance.getAllReciepts();

  List<RecieptSaveBody> finalRecieptList = [];

  for (var element in list) {
    final bool linked = await _receiptInvoiceExists(element.invoiceId);
    final Customer? customer = linked
        ? await getCustomerByInvoiceId(element.invoiceId!)
        : await _customerOnReceipt(element);
    if (customer == null) {
      print(
          'Receipt ${element.recieptId} skipped: customer ${element.chtAccAccNo} not found');
      continue;
    }

    final double balanceAmount = linked
        ? _money(await getBalanceAmountForReciept(
            element.recieptId!,
            element.paid!,
          ))
        : _money(element.selectedAmount ?? 0);

    finalRecieptList.add(
      RecieptSaveBody(
        receiptId: list.indexOf(element),
        receiptNo: element.recieptId,
        docDate: element.dateTime,
        customerId: customer.chtAccAccNo,
        customerCode: customer.chtAccAlias,
        customerName: customer.chtAccName,
        status: 'ACTIVE',
        payMode: element.payMode,
        chequeDate: element.chequeDate ?? '',
        chequeNo: element.chequeNo ?? '',
        bankCode: element.bankCode ?? '',
        branchCode: element.branchCode ?? '',
        accountNo: element.accountNo ?? '',
        amount: _money(element.selectedAmount ?? 0),
        balanceAmount: balanceAmount,
        isSync: true,
        tripCode: _receiptTripCode(element.tripCode, currentTrip),
      ),
    );
  }

  return finalRecieptList;
}

  getSettlementList() async {
    String? userId = await Settings.getUserID();
    final String currentTrip =
        _limitTripCode(await Settings.getGinStuHdrFgnRefCode());
    List<Reciept> list = await DatabaseHelper.instance.getAllReciepts();
    List<SettlementSaveBody> settlementList = [];
    for (var element in list) {
      if (!await _receiptInvoiceExists(element.invoiceId)) {
        continue;
      }
      double? settleAmount = _money(
          await getSettleAmountForReciept(element.recieptId!));
      settlementList.add(SettlementSaveBody(
          settleId: list.indexOf(element),
          invoiceNo: element.invoiceId,
          receiptNo: element.recieptId,
          docDate: element.dateTime,
          settleAmount: settleAmount!,
          tripCode: _receiptTripCode(element.tripCode, currentTrip)));
    }
    return settlementList;
  }

  double _money(num value) {
    return double.parse(value.toStringAsFixed(2));
  }

  String _limitTripCode(String? value) {
    final String code = (value ?? '').trim();
    if (code.length <= 25) {
      return code;
    }
    return code.substring(0, 25);
  }

  String _receiptTripCode(String? storedTrip, String currentTrip) {
    final String stored = _limitTripCode(storedTrip);
    if (stored.isNotEmpty) {
      return stored;
    }
    return currentTrip;
  }

  //support functions

  getVatForItem(double unitPrice, String vatMode, bool isVatEnable) {
    if (isVatEnable) {
      if (vatMode == 'VAT_INCLUDE') {
        return unitPrice * (18 / (100 + 18));
      } else {
        return unitPrice * (18 / (100));
      }
    } else {
      return 0.00;
    }
  }

  getBalanceAmountForInvoice(String invoiceId, double netAmount) async {
    List<Reciept> recieptList =
        await DatabaseHelper.instance.getRecieptsByInvoiceId(invoiceId);
    double settleAmount = 0.00;
    if (recieptList.isNotEmpty) {
      settleAmount = recieptList.last.paid! < recieptList.last.netTotal!
          ? recieptList.last.paid!
          : recieptList.last.netTotal!;
    }
    print('balanceAMT - ${(settleAmount - netAmount).abs()}');
    return (settleAmount - netAmount).abs();
  }

  getSettleAmountForReciept(String recieptId) async {
    Reciept reciept =
        await DatabaseHelper.instance.getRecieptsByRecieptId(recieptId);
    if (reciept.netTotal! > reciept.selectedAmount!) {
      return reciept.selectedAmount!;
    } else {
      return reciept.netTotal!;
    }
  }

  getBalanceAmountForReciept(String recieptId, double recieptAmount) async {
    double settleAmount = await getSettleAmountForReciept(recieptId);
    return (recieptAmount - settleAmount).abs().toDouble();
  }

  getChequeByRecieptId(List<Cheque> chequeList, String recieptId) {
    return chequeList.firstWhere((element) {
      return element.recieptId == recieptId;
    });
  }

  /// A receipt taken without an invoice is stored with invoice id "-" .
  Future<bool> _receiptInvoiceExists(String? invoiceId) async {
    final String id = (invoiceId ?? '').trim();
    if (id.isEmpty || id == '-') {
      return false;
    }
    final String? userId = await Settings.getUserID();
    final List<Invoice> invoices =
        await DatabaseHelper.instance.getAllInvoices(userId!);
    for (final Invoice invoice in invoices) {
      if (invoice.invoiceId == id) {
        return true;
      }
    }
    return false;
  }

  Future<Customer?> _customerOnReceipt(Reciept receipt) async {
    if (receipt.chtAccAccNo == null) {
      return null;
    }
    try {
      return await DatabaseHelper.instance
          .getCustomersByCustomerId(receipt.chtAccAccNo.toString());
    } on StateError {
      return null;
    }
  }

  getCustomerByInvoiceId(String invoiceId) async {
    String? userId = await Settings.getUserID();
    List<Invoice> invoiceList =
        await DatabaseHelper.instance.getAllInvoices(userId!);
    Invoice invoice = invoiceList.firstWhere((inv) {
      return inv.invoiceId == invoiceId;
    });
    Customer customer = await DatabaseHelper.instance
        .getCustomersByCustomerId(invoice.chtAccAccNo!);
    return customer;
  }

  getLastInvoiceId() async {
    String? userId = await Settings.getUserID();
    List<Invoice> invoiceList =
        await DatabaseHelper.instance.getAllInvoices(userId!);
    if (invoiceList.isNotEmpty) {
      invoiceList.sort((a, b) => a.id!.compareTo(b.id!));
      return invoiceList.last.id;
    } else {
      return 0;
    }
  }

  getLastRecieptId() async {
    List<Reciept> recieptList = await DatabaseHelper.instance.getAllReciepts();
    if (recieptList.isNotEmpty) {
      recieptList.sort((a, b) => a.id!.compareTo(b.id!));
      return recieptList.last.id;
    } else {
      return 0;
    }
  }

  Future<bool> verifyTourClose({
  required String ginNo,
  required String dateTime,
  required List<InvoiceSaveBody> invoiceList,
  required List<RecieptSaveBody> receiptList,
  required List<SettlementSaveBody> settlementList,
}) async {
  String accessToken = await Settings.getAccessToken();

  final url = Uri.parse(
      '$BASER_URL/tapi/$TENENT/mobile/mobileSales/TourCloseDocumentVarification');

  final body = {
    'groupGinNo': ginNo,
    'dateTime': dateTime,

    'invoList': invoiceList.map((invoice) {
      return {
        'documentNo': invoice.invoiceNo,
        'totalAmount': invoice.mainAmt ?? 0,
      };
    }).toList(),

    'receList': receiptList.map((receipt) {
      return {
        'receiptNo': receipt.receiptNo,
        'amount': receipt.amount ?? 0,
      };
    }).toList(),

    'settleList': settlementList.map((settlement) {
      return {
        'invoiceNo': settlement.invoiceNo,
        'receiptNo': settlement.receiptNo,
        'settleAmount': settlement.settleAmount ?? 0,
      };
    }).toList(),
  };

  try {
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode(body),
    );

    print('TourCloseDocumentVarification');
    print(url);
    print(jsonEncode(body));
    print(response.body);

    if (response.statusCode != 200) {
      return false;
    }

    final result = int.tryParse(response.body);

    // Server returns a negative value when verification fails.
    if (result != null && result < 0) {
      return false;
    }

    return true;
  } catch (error) {
    print('Tour close verification error: $error');
    return false;
  }
}

Future<bool> updateDocAttributeMaster({
  required int repCode,
  required int invLastNo,
  required int cashReceLastNo,
  required int bankReceLastNo,
  required int returnLastNo,
}) async {
  String accessToken = await Settings.getAccessToken();

  final url = Uri.parse(
      '$BASER_URL/tapi/$TENENT/mobile/mobileSales/UpdateDocAttributeMaster');

  final body = {
    'repCode': repCode,
    'invLastNo': invLastNo,
    'cashReceLastNo': cashReceLastNo,
    'bankReceLastNo': bankReceLastNo,
    'returnLastNo': returnLastNo,
  };

  try {
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode(body),
    );

    print('UpdateDocAttributeMaster');
    print(url);
    print(jsonEncode(body));
    print(response.body);

    if (response.statusCode != 200) {
      return false;
    }

    final result = int.tryParse(response.body);

    if (result != null && result < 0) {
      return false;
    }

    return true;
  } catch (error) {
    print('Update document attributes error: $error');
    return false;
  }
}
}
