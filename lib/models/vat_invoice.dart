class VatInvoiceListItem {
  final int index;
  final String value;
  final String text;
  final String? selectedValue;
  final String? returnValue;

  VatInvoiceListItem({
    required this.index,
    required this.value,
    required this.text,
    this.selectedValue,
    this.returnValue,
  });

  factory VatInvoiceListItem.fromJson(Map<String, dynamic> json, int index) {
    return VatInvoiceListItem(
      index: index,
      value: _text(json, 'value', 'Value'),
      text: _text(json, 'text', 'Text'),
      selectedValue: _optionalText(json, 'selectedValue', 'SelectedValue'),
      returnValue: _optionalText(json, 'returnValue', 'ReturnValue'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is VatInvoiceListItem && other.index == index;

  @override
  int get hashCode => index.hashCode;
}

class VatInvoiceItem {
  final String reference;
  final String description;
  final double quantity;
  final double unitPrice;
  final double amountExcludingVat;

  VatInvoiceItem({
    required this.reference,
    required this.description,
    required this.quantity,
    required this.unitPrice,
    required this.amountExcludingVat,
  });

  factory VatInvoiceItem.fromJson(Map<String, dynamic> json) {
    return VatInvoiceItem(
      reference: _text(json, 'reference', 'Reference'),
      description: _text(json, 'description', 'Description'),
      quantity: _asDouble(json['quantity'] ?? json['Quantity']),
      unitPrice: _asDouble(json['unitPrice'] ?? json['UnitPrice']),
      amountExcludingVat:
          _asDouble(json['amountExcludingVat'] ?? json['AmountExcludingVat']),
    );
  }
}

class VatInvoiceInfo {
  final String invoiceDate;
  final String taxInvoiceNo;
  final String dateOfSupply;
  final String supplierTin;
  final String supplierName;
  final String supplierAddress1;
  final String supplierAddress2;
  final String supplierAddress3;
  final String supplierTelephone;
  final String purchaserTin;
  final String purchaserName;
  final String purchaserAddress;
  final String purchaserTelephone;
  final String placeOfSupply;
  final String additionalInformation;
  final List<VatInvoiceItem> items;
  final String paymentMode;
  final double totalValueOfSupply;
  final double vatAmount;
  final double totalAmount;

  VatInvoiceInfo({
    required this.invoiceDate,
    required this.taxInvoiceNo,
    required this.dateOfSupply,
    required this.supplierTin,
    required this.supplierName,
    required this.supplierAddress1,
    required this.supplierAddress2,
    required this.supplierAddress3,
    required this.supplierTelephone,
    required this.purchaserTin,
    required this.purchaserName,
    required this.purchaserAddress,
    required this.purchaserTelephone,
    required this.placeOfSupply,
    required this.additionalInformation,
    required this.items,
    required this.paymentMode,
    required this.totalValueOfSupply,
    required this.vatAmount,
    required this.totalAmount,
  });

  factory VatInvoiceInfo.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] ?? json['Items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => VatInvoiceItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <VatInvoiceItem>[];
    return VatInvoiceInfo(
      invoiceDate: _text(json, 'invoiceDate', 'InvoiceDate'),
      taxInvoiceNo: _text(json, 'taxInvoiceNo', 'TaxInvoiceNo'),
      dateOfSupply: _text(json, 'dateOfSupply', 'DateOfSupply'),
      supplierTin: _text(json, 'supplierTin', 'SupplierTin'),
      supplierName: _text(json, 'supplierName', 'SupplierName'),
      supplierAddress1: _text(json, 'supplierAddress1', 'SupplierAddress1'),
      supplierAddress2: _text(json, 'supplierAddress2', 'SupplierAddress2'),
      supplierAddress3: _text(json, 'supplierAddress3', 'SupplierAddress3'),
      supplierTelephone: _text(json, 'supplierTelephone', 'SupplierTelephone'),
      purchaserTin: _text(json, 'purchaserTin', 'PurchaserTin'),
      purchaserName: _text(json, 'purchaserName', 'PurchaserName'),
      purchaserAddress: _text(json, 'purchaserAddress', 'PurchaserAddress'),
      purchaserTelephone:
          _text(json, 'purchaserTelephone', 'PurchaserTelephone'),
      placeOfSupply: _text(json, 'placeOfSupply', 'PlaceOfSupply'),
      additionalInformation:
          _text(json, 'additionalInformation', 'AdditionalInformation'),
      items: items,
      paymentMode: _text(json, 'paymentMode', 'PaymentMode'),
      totalValueOfSupply:
          _asDouble(json['totalValueOfSupply'] ?? json['TotalValueOfSupply']),
      vatAmount: _asDouble(json['vatAmount'] ?? json['VatAmount']),
      totalAmount: _asDouble(json['totalAmount'] ?? json['TotalAmount']),
    );
  }

  String get supplierAddress {
    return [supplierAddress1, supplierAddress2, supplierAddress3]
        .where((part) => part.trim().isNotEmpty)
        .join(' ');
  }
}

double _asDouble(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

String _text(Map<String, dynamic> json, String camel, String pascal) {
  return (json[camel] ?? json[pascal])?.toString() ?? '';
}

String? _optionalText(Map<String, dynamic> json, String camel, String pascal) {
  final value = json[camel] ?? json[pascal];
  if (value == null) {
    return null;
  }
  final text = value.toString();
  return text.isEmpty ? null : text;
}
