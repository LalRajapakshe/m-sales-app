import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:m_sales/helper/db_helper.dart';
import 'package:m_sales/helper/local_db.dart';
import 'package:m_sales/models/customer.dart';
import 'package:m_sales/models/gin_response.dart';
import 'package:m_sales/models/invoice.dart';
import 'package:m_sales/models/item.dart';
import 'package:flutter/services.dart';
import 'package:m_sales/models/setting_types.dart';

class ShopReturnPage extends StatefulWidget {
  final Customer customer;
  const ShopReturnPage({super.key, required this.customer});

  @override
  State<ShopReturnPage> createState() => _ShopReturnPageState();
}

class _ShopReturnPageState extends State<ShopReturnPage> {
  static const List<String> returnReasons = <String>[
    'Fresh',
    'Expired',
    'Damaged',
    'Discoloration',
    'Bag damage',
  ];

  String? userId = '';
  List<ItemTableItem> itemList = [];
  List<Map<String, String>> selectedItemData = [];
  List<Map<String, String>> selectedItemDataTemp = [];
  List<LineItemsSelected> allItems = [];
  SettingTypes settingType = SettingTypes.empty();
  bool _saving = false;

  // Controllers for TextFields
  List<TextEditingController> batchNoControllers = [];
  List<TextEditingController> itemQuantityControllers = [];
  List<TextEditingController> itemRateControllers = [];
  GinResponse ginResponse = GinResponse.empty();
  String? ginStuHdrFgnRefCode;
  @override
  void initState() {
    super.initState();
    getData();
  }

  getData() async {
    userId = await Settings.getUserID();
    settingType = await DatabaseHelper.instance.getSettingType();
    if (userId != null) {
      fetchItems();
    }
  }

  void _applyReturnReason(Map<String, String> item, String reason) {
    item['returnReason'] = reason;
    item['fresh'] = reason == 'Fresh' ? 'YES' : 'NO';
    item['isExpired'] = reason == 'Expired' ? 'YES' : 'NO';
    item['isDamaged'] = reason == 'Damaged' ? 'YES' : 'NO';
  }

  double? _positiveNumber(String text) {
    final double? value = double.tryParse(text.trim());
    if (value == null || value <= 0) {
      return null;
    }
    return value;
  }

  saveReturns() async {
    if (_saving) {
      return;
    }
    if (selectedItemData.isEmpty) {
      Get.snackbar(
        'Error',
        'Add Items',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    String? errorMessage;
    for (int i = 0; i < selectedItemData.length; i++) {
      final Map<String, String> item = selectedItemData[i];
      item['batchNo'] = batchNoControllers[i].text.trim();
      item['itemQuantity'] = itemQuantityControllers[i].text.trim();
      item['itemPrice'] = itemRateControllers[i].text.trim();
      if (item['batchNo']!.isEmpty ||
          _positiveNumber(item['itemQuantity']!) == null ||
          _positiveNumber(item['itemPrice']!) == null) {
        errorMessage = 'Fill Values';
        break;
      }
      final String reason = item['returnReason'] ?? '';
      if (!returnReasons.contains(reason)) {
        errorMessage = 'Select return reason';
        break;
      }
    }
    if (errorMessage != null) {
      Get.snackbar(
        'Error',
        errorMessage,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    _saving = true;
    allItems = [];
    try {
      DateTime now = DateTime.now();
      DateFormat formatter = DateFormat('yyyy-MM-dd HH:mm:ss');
      double totalQty = 0.0;
      double grossNetTotal = 0.00;
      final List<LineItems> ginLines = ginResponse.lineItems ?? <LineItems>[];
      for (int i = 0; i < selectedItemData.length; i++) {
        final double qty = _positiveNumber(selectedItemData[i]['itemQuantity']!)!;
        final double rate = _positiveNumber(selectedItemData[i]['itemPrice']!)!;
        totalQty = totalQty + qty;
        grossNetTotal = grossNetTotal + (rate * qty);
        ItemTableItem item = itemList.firstWhere((itm) {
          return itm.itMstCode.toString() == selectedItemData[i]['itemId'];
        });
        double handsOnQty = qty;
        for (final LineItems ginLine in ginLines) {
          if (ginLine.ginBatchNo == selectedItemData[i]['batchNo'] &&
              ginLine.ginStuItemCode.toString() ==
                  selectedItemData[i]['itemId']) {
            handsOnQty = (ginLine.handsOnQty ?? 0) + qty;
            break;
          }
        }
        allItems.add(LineItemsSelected(
            selectedQuantity: qty,
            item: LineItems(
                userId: userId,
                ginStuAlise: item.itMstAlias,
                handsOnQty: handsOnQty,
                ginStuName: item.itMstDescription,
                isFresh: selectedItemData[i]['fresh'],
                isDamaged: selectedItemData[i]['isDamaged'],
                isExpired: selectedItemData[i]['isExpired'],
                returnReason: selectedItemData[i]['returnReason'],
                ginBatchNo: selectedItemData[i]['batchNo'],
                ginStuItemCode:
                    int.tryParse(selectedItemData[i]['itemId'].toString()),
                itMstDefualtPrice: rate)));
      }
      Invoice invoice = Invoice(
          userId: userId,
          vatIncExc: '',
          totalQty: totalQty,
          items: allItems,
          grossTotal: grossNetTotal,
          tax: 0.00,
          netTotal: grossNetTotal,
          dateTime: formatter.format(now),
          chtAccAccNo: widget.customer.chtAccAccNo.toString(),
          payMode: 'N/A',
          isReturn: 'true');
      int? savedId = await DatabaseHelper.instance.insertInvoice(invoice);
      if (savedId != null) {
        setState(() {
          selectedItemData = [];
          allItems = [];
          batchNoControllers = [];
          itemQuantityControllers = [];
          itemRateControllers = [];
        });
        Get.snackbar(
          'Success',
          'saved',
          backgroundColor: const Color.fromARGB(255, 50, 118, 52),
          colorText: Colors.white,
        );
      } else {
        allItems = [];
        Get.snackbar(
          'Error',
          'Not saved',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } catch (error) {
      allItems = [];
      Get.snackbar(
        'Error',
        'Not saved',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      _saving = false;
    }
  }

  Future<void> fetchItems() async {
    itemList = await DatabaseHelper.instance.getItemsByUserId(userId!);
    ginStuHdrFgnRefCode = await Settings.getGinStuHdrFgnRefCode();

    ginResponse = await DatabaseHelper.instance
        .getGinResponses(userId!, ginStuHdrFgnRefCode.toString());
    print(itemList.toString());
    setState(() {});
  }

  // Initialize controllers when adding items
  void initializeControllers() {
    batchNoControllers.clear();
    itemQuantityControllers.clear();
    itemRateControllers.clear();
    for (var item in selectedItemData) {
      batchNoControllers.add(TextEditingController(text: item['batchNo']));
      itemQuantityControllers
          .add(TextEditingController(text: item['itemQuantity']));
      itemRateControllers.add(TextEditingController(text: item['itemPrice']));
    }
  }

  @override
  void dispose() {
    // Dispose of controllers when the widget is removed from the widget tree
    for (var controller in batchNoControllers) {
      controller.dispose();
    }
    for (var controller in itemQuantityControllers) {
      controller.dispose();
    }
    for (var controller in itemRateControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  // Function to show item list in a popup to select from
  void _showAddItemPopup(BuildContext context) {
    final TextEditingController searchController = TextEditingController();
    showDialog(
      context: context,
      builder: (BuildContext context) {
        String query = '';
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            final String needle = query.trim().toLowerCase();
            final List<ItemTableItem> filtered = itemList.where((item) {
              if (needle.isEmpty) {
                return true;
              }
              final String name =
                  (item.itMstDescription ?? '').toLowerCase();
              final String code = item.itMstCode?.toString() ?? '';
              return name.contains(needle) || code.contains(needle);
            }).toList();
            return AlertDialog(
              content: SizedBox(
                width: MediaQuery.of(context).size.width * 0.9,
                height: MediaQuery.of(context).size.height * 0.7,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: TextField(
                        controller: searchController,
                        decoration: const InputDecoration(
                          hintText: 'Search...',
                          prefixIcon: Icon(Icons.search),
                        ),
                        onChanged: (value) {
                          setDialogState(() {
                            query = value;
                          });
                        },
                      ),
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(child: Text('No items'))
                          : ListView.builder(
                              itemCount: filtered.length,
                              itemBuilder: (context, index) {
                                final item = filtered[index];
                                final String price =
                                    item.itMstDefaultPrice?.toString() ?? '';
                                return Card(
                                  color: Colors.orange[50],
                                  child: ListTile(
                                    title: Text(
                                      item.itMstDescription?.toString() ?? '',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                    subtitle:
                                        Text(item.itMstCode?.toString() ?? ''),
                                    trailing: Text(
                                      '$price LKR',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                    onTap: () {
                                      setState(() {
                                        selectedItemData.add({
                                          'itemId':
                                              item.itMstCode?.toString() ?? '',
                                          'itemName': item.itMstDescription
                                                  ?.toString() ??
                                              '',
                                          'fresh': 'NO',
                                          'isExpired': 'NO',
                                          'isDamaged': 'NO',
                                          'returnReason': '',
                                          'itemQuantity': '',
                                          'batchNo': '',
                                          'itemPrice': price,
                                        });
                                        initializeControllers();
                                      });
                                      Navigator.of(context).pop();
                                    },
                                  ),
                                );
                              },
                            ),
                    )
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(searchController.dispose);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.orange,
        title: const Text(
          "Shop Return",
          style: TextStyle(color: Colors.white),
        ),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.question_mark, color: Colors.white),
            tooltip: 'Help',
            onPressed: () {
              // handle the press
            },
          ),
        ],
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(10.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Customer Info Card
              Card(
                color: Colors.orange[50],
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.customer.chtAccName ?? "",
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Returning Items",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          IconButton(
                            onPressed: () {
                              _showAddItemPopup(
                                  context); // Show popup on button press
                            },
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Selected Items List
              if (selectedItemData.isNotEmpty)
                Container(
                  color: Colors.orange[50],
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: selectedItemData.length,
                    itemBuilder: (context, index) {
                      final item = selectedItemData[index];
                      final String reason = item['returnReason'] ?? '';

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item['itemId'] ?? '',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          color: Colors.black,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        item['itemName'] ?? '',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          color: Colors.black,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    setState(() {
                                      selectedItemData
                                          .removeAt(index); // Remove item
                                      batchNoControllers.removeAt(index);
                                      itemQuantityControllers.removeAt(index);
                                      itemRateControllers.removeAt(index);
                                    });
                                  },
                                  icon: const Icon(Icons.close),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.only(right: 16.0),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  SizedBox(
                                    width:
                                        MediaQuery.of(context).size.width / 4,
                                    child: TextField(
                                      controller:
                                          itemQuantityControllers[index],
                                      textAlign: TextAlign.right,
                                      keyboardType: const TextInputType
                                          .numberWithOptions(), // Ensure numeric keyboard is shown
                                      // inputFormatters: [
                                      //   FilteringTextInputFormatter
                                      //       .digitsOnly, // Allow digits only
                                      // ],
                                      decoration: const InputDecoration(
                                        hintText: 'QTY',
                                      ),
                                      onChanged: (value) {
                                        setState(() {
                                          item['itemQuantity'] = value;
                                        });
                                      },
                                    ),
                                  ),

                                  const SizedBox(width: 10),
                                  // Batch No Input
                                  SizedBox(
                                    width:
                                        MediaQuery.of(context).size.width / 4,
                                    child: TextField(
                                      controller: batchNoControllers[index],
                                      textAlign: TextAlign.right,
                                      decoration: const InputDecoration(
                                        hintText: 'Batch No',
                                      ),
                                      onChanged: (value) {
                                        setState(() {
                                          item['batchNo'] = value;
                                        });
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(right: 48.0),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  SizedBox(
                                    width:
                                        MediaQuery.of(context).size.width / 4,
                                    child: TextField(
                                      controller: itemRateControllers[index],
                                      textAlign: TextAlign.right,
                                      keyboardType: const TextInputType
                                          .numberWithOptions(), // Ensure numeric keyboard is shown
                                      // inputFormatters: [
                                      //   FilteringTextInputFormatter
                                      //       .digitsOnly, // Allow digits only
                                      // ],
                                      decoration: const InputDecoration(
                                        hintText: 'Rate',
                                      ),
                                      onChanged: (value) {
                                        setState(() {
                                          item['itemPrice'] = value;
                                        });
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            DropdownButtonFormField<String>(
                              value: returnReasons.contains(reason)
                                  ? reason
                                  : null,
                              decoration: const InputDecoration(
                                labelText: 'Return reason',
                              ),
                              items: returnReasons
                                  .map(
                                    (String option) => DropdownMenuItem<String>(
                                      value: option,
                                      child: Text(option),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (String? value) {
                                if (value == null) {
                                  return;
                                }
                                setState(() {
                                  _applyReturnReason(item, value);
                                });
                              },
                            )
                          ],
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.only(bottom: 8.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: <Widget>[
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                  ),
                  child: const Text(
                    'Save',
                    style: TextStyle(fontSize: 15.0, color: Colors.white),
                  ),
                  onPressed: saveReturns,
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}
