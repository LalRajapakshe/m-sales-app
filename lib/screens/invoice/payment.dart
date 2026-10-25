import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:m_sales/Widgets/custome-components/custome_text_field.dart';
import 'package:m_sales/helper/app_helper.dart';
import 'package:m_sales/helper/db_helper.dart';
import 'package:m_sales/helper/local_db.dart';
import 'package:m_sales/models/bank.dart';
import 'package:m_sales/models/cheque.dart';
import 'package:m_sales/models/customer.dart';
import 'package:m_sales/models/gin_response.dart';
import 'package:m_sales/models/invoice.dart';
import 'package:m_sales/models/reciept.dart';
import 'package:m_sales/models/setting_types.dart';
import 'package:m_sales/screens/print/pdf_create.dart';
import 'package:m_sales/services/cart_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PaymentPage extends StatefulWidget {
  final int invoiceId;
  final Customer customer;
  final Function callBack;
  final Function callBackForBack;
  const PaymentPage(
      {super.key,
      required this.invoiceId,
      required this.customer,
      required this.callBackForBack,
      required this.callBack});

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  double netTotal = 0.00;
  final cashController = TextEditingController();
  final chqAmountController = TextEditingController();
  final chqAccNoController = TextEditingController();
  final chqNoController = TextEditingController();
  final bankController = TextEditingController();
  final dateController = TextEditingController();
  final creditController = TextEditingController();
  final menuBankController = TextEditingController();
  final menuBranchController = TextEditingController();
  double balance = 0.00;
  double cashBalance = 0.00;
  double creditBalance = 0.00;
  List<LineItemsSelected> allItems = [];
  SettingTypes settingType = SettingTypes.empty();
  double grossTotal = 0.00;
  double tax = 0.00;
  double qty = 0.00;
  String priceType = 'Cash';
  String? selectedBank;
  String selectedBankCode = '';
  String selectedBranchCode = '';
  List<BankAndCode> bankFilteredList = [];
  List<Bank> bankBarnchNameList = [];
  Timer? _branchSearchTimer;
  int _branchSearchToken = 0;
  bool _suppressBranchSearch = false;
  bool _branchSearchSettled = false;
  String selectedDate = '';
  DateTime date = DateTime.now();
  List<Cheque> chequeList = [];
  String? userId = '';
  double chequePaid = 0.00;
  double tempBalCashController = 0.00;
  double tempBalCreditController = 0.00;
  final _formKey = GlobalKey<FormState>();
  bool isBankError = false;
  bool isBranchError = false;
  bool isVisibleBranchList = false;

  Invoice? finalInvoiceToPrint;
  List<Reciept> finalRecieptListToPrint = [];

  String checkerr = 'NO';

  bool _isToggled = false;
  bool _isSaving = false;
  String _savedCash = '';
  String _savedCredit = '';
  List<Cheque> _savedCheques = [];
  double _savedChequePaid = 0;

  @override
  void initState() {
    super.initState();

    getData();
  }

  @override
  void dispose() {
    _branchSearchTimer?.cancel();
    super.dispose();
  }

  void _loadCartLines() {
    allItems = [];
    final List<List<LineItemsSelected>> cart =
        Provider.of<CartService>(context, listen: false).cart;
    for (final List<LineItemsSelected> group in cart) {
      for (final LineItemsSelected line in group) {
        if ((line.selectedQuantity ?? 0) != 0) {
          allItems.add(line);
        }
      }
    }
  }

  getData() async {
    _loadCartLines();
    final SharedPreferences sharedPrefs = await SharedPreferences.getInstance();
    checkerr = sharedPrefs.getString('invCheck')!;

    netTotal = Provider.of<CartService>(context, listen: false).netTotal;
    grossTotal = Provider.of<CartService>(context, listen: false).grossTotal;
    tax = Provider.of<CartService>(context, listen: false).tax;
    userId = await Settings.getUserID();
    bankFilteredList =
        await DatabaseHelper.instance.getDistinctBanksByUserId(userId!);
    settingType = await DatabaseHelper.instance.getSettingType();
    priceType = Provider.of<CartService>(context, listen: false).getPriceType;
    if (priceType == 'Credit') {
      creditController.text = netTotal.toStringAsFixed(2);
      creditBalance = netTotal;
    }
    _loadCartLines();
    qty = 0;
    getTotalQty();
    setState(() {});
  }

  String _branchLabel(Bank bank) {
    final String name = bank.branchName?.split('~').last.trim() ?? '';
    final String code = bank.branchNo ?? '';
    if (name.isEmpty) {
      return code;
    }
    if (code.isEmpty) {
      return name;
    }
    return '$name - $code';
  }

  void _clearBranchSearch() {
    _branchSearchTimer?.cancel();
    _branchSearchToken++;
    bankBarnchNameList = [];
    menuBranchController.text = '';
    selectedBranchCode = '';
    _branchSearchSettled = false;
  }

  void _scheduleBranchSearch(
    String value,
    BuildContext dialogContext,
    void Function(void Function()) setPopUpState,
  ) {
    _branchSearchTimer?.cancel();
    final String query = value.trim();
    final int token = ++_branchSearchToken;
    if (dialogContext.mounted) {
      setPopUpState(() {
        bankBarnchNameList = [];
        _branchSearchSettled = false;
      });
    }
    if ((userId ?? '').isEmpty ||
        selectedBankCode.isEmpty ||
        query.length < 2) {
      return;
    }
    _branchSearchTimer = Timer(const Duration(milliseconds: 300), () async {
      final List<Bank> matches =
          await DatabaseHelper.instance.searchBranchesByName(
        userId: userId!,
        bankNo: selectedBankCode,
        branchQuery: query,
      );
      if (!mounted || !dialogContext.mounted || token != _branchSearchToken) {
        return;
      }
      setPopUpState(() {
        bankBarnchNameList = matches;
        _branchSearchSettled = true;
      });
    });
  }

  getTotalQty() {
    for (var item in allItems) {
      qty = qty + (item.selectedQuantity ?? 0);
    }
    setState(() {});
  }

  double? _readAmount(String text) {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return double.tryParse(trimmed);
  }

  /// Empty cash is zero. Text that is not a number is rejected.
  double? _readAmountOrZero(String text) {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      return 0;
    }
    return double.tryParse(trimmed);
  }

  bool _moneyEquals(double a, double b) => (a - b).abs() < 0.009;

  double _cashValue() => double.tryParse(cashController.text.trim()) ?? 0;

  double _paidValue() {
    if (priceType == 'Cash') {
      return _cashValue();
    }
    if (priceType == 'Cheque') {
      return chequePaid;
    }
    return _cashValue() + chequePaid;
  }

  void _showError(String message) {
    Get.snackbar(
      'Error',
      message,
      backgroundColor: Colors.red,
      colorText: Colors.white,
    );
  }

  onPressedSave() async {
    if (_isSaving) {
      return;
    }
    if (allItems.isEmpty) {
      _loadCartLines();
    }
    if (allItems.isEmpty) {
      _showError('Invoice items are not ready');
      return;
    }
    if (priceType != 'Cash' &&
        priceType != 'Cheque' &&
        priceType != 'Credit') {
      _showError('Invoice must be Cash, Cheque or Credit');
      return;
    }
    if (_isToggled && priceType != 'Credit') {
      _showError('Receipt is required for a cash or cheque invoice');
      return;
    }
    if (priceType == 'Cash') {
      final double? cash = _readAmount(cashController.text);
      if (cash == null || !_moneyEquals(cash, netTotal)) {
        _showError('Cash receipt must equal the invoice net amount');
        return;
      }
    } else if (priceType == 'Cheque') {
      if (!_moneyEquals(chequePaid, netTotal)) {
        _showError('Cheque receipt must equal the invoice net amount');
        return;
      }
    } else {
      final double? cash = _readAmountOrZero(cashController.text);
      if (cash == null) {
        _showError('Enter a valid cash amount');
        return;
      }
    }

    setState(() {
      _isSaving = true;
    });
    try {
      await save();
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  save() async {
    final String? userId = await Settings.getUserID();
    final DateTime now = DateTime.now();
    final DateFormat formatter = DateFormat('yyyy-MM-dd HH:mm:ss');
    final List<LineItemsSelected> lines =
        List<LineItemsSelected>.from(allItems);
    final Invoice invoice = Invoice(
        userId: userId,
        vatIncExc: settingType.vattype,
        totalQty: qty,
        items: lines,
        grossTotal: double.tryParse(grossTotal.toStringAsFixed(2)),
        tax: double.tryParse(tax.toStringAsFixed(2)),
        netTotal: double.tryParse(netTotal.toStringAsFixed(2)),
        dateTime: formatter.format(now),
        chtAccAccNo: widget.customer.chtAccAccNo.toString(),
        payMode: priceType,
        isReturn: 'false');
    final List<Reciept> receipts = buildReceipts();
    try {
      final Invoice? saved =
          await DatabaseHelper.instance.saveInvoiceWithReceiptsAndStock(
        invoice: invoice,
        receipts: receipts,
        allowEmptyReceipts: priceType == 'Credit',
      );
      if (saved == null) {
        _showError('Not saved');
        return;
      }
      finalInvoiceToPrint = saved;
      finalRecieptListToPrint = receipts;
      Get.snackbar(
        'Success',
        'saved',
        backgroundColor: const Color.fromARGB(255, 50, 118, 52),
        colorText: Colors.white,
      );
      widget.callBack(saved, receipts);
    } catch (_) {
      _showError('Not saved');
    }
  }

  List<Reciept> buildReceipts() {
    final List<Reciept> recieptList = [];
    final DateTime now = DateTime.now();
    final DateFormat formatter = DateFormat('yyyy-MM-dd HH:mm:ss');
    final double paid = _paidValue();
    final double receiptBalance = paid - netTotal;
    final double? cashAmount = _readAmountOrZero(cashController.text);
    if (chequeList.isNotEmpty) {
      for (final Cheque chq in chequeList) {
        recieptList.add(Reciept(
            balance: receiptBalance,
            dateTime: formatter.format(now),
            priceType: priceType,
            netTotal: netTotal,
            userId: userId,
            payMode: 'Cheque',
            chtAccAccNo: widget.customer.chtAccAccNo,
            chequeAmount: chq.chequeAmount,
            chequeDate: chq.date,
            chequeNo: chq.chequeNo,
            bankCode: chq.bankNo,
            branchCode: chq.branchNo,
            accountNo: chq.accountNo,
            selectedAmount: chq.chequeAmount,
            paid: paid));
      }
    }
    if (priceType != 'Cheque' && cashAmount != null && cashAmount > 0) {
      recieptList.add(Reciept(
          balance: receiptBalance,
          dateTime: formatter.format(now),
          priceType: priceType,
          netTotal: netTotal,
          userId: userId,
          payMode: 'Cash',
          chtAccAccNo: widget.customer.chtAccAccNo,
          cashAmount: cashAmount,
          selectedAmount: cashAmount,
          paid: paid));
    }
    return recieptList;
  }

  String getPaidAmount() => _paidValue().toStringAsFixed(2);

  void _toggle() {
    setState(() {
      if (!_isToggled) {
        _savedCash = cashController.text;
        _savedCredit = creditController.text;
        _savedCheques = List<Cheque>.from(chequeList);
        _savedChequePaid = chequePaid;
        cashController.text = '';
        creditController.text = '';
        chequeList = [];
        chequePaid = 0;
        cashBalance = 0;
        _isToggled = true;
        return;
      }
      cashController.text = _savedCash;
      creditController.text = _savedCredit;
      chequeList = List<Cheque>.from(_savedCheques);
      chequePaid = _savedChequePaid;
      cashBalance = double.tryParse(_savedCash.trim()) ?? 0;
      if (priceType == 'Credit' && creditController.text.trim().isEmpty) {
        creditController.text = netTotal.toStringAsFixed(2);
      }
      creditBalance = double.tryParse(creditController.text.trim()) ?? 0;
      _isToggled = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(
          height: MediaQuery.of(context).size.height - 120,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // First Column
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Net Total',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 20),
                        ),
                        Text(
                          'LKR ${netTotal.toStringAsFixed(2)}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Credit Balance',
                          style: TextStyle(fontSize: 15),
                        ),
                        SizedBox(width: 10),
                        Text(
                          'LKR 0.00',
                          style: TextStyle(fontSize: 15),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // Second Column
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Payment Methods',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                    ),
                    const SizedBox(height: 10),

                    if (priceType != 'Cheque')
                      Row(
                        children: [
                          const Text('Cash'),
                          const SizedBox(width: 35),
                          Expanded(
                            child: CustomTextField(
                              name: 'cash',
                              controller: cashController,
                              hint: "LKR 00.00",
                              readOnly: _isToggled, // Set readOnly here
                              onChange: (v) {
                                setState(() {
                                  cashBalance = double.tryParse(
                                          v?.toString().trim() ?? '') ??
                                      0;
                                });
                              },
                              prefixIcon: Icons.monetization_on_outlined,
                              textInputType:
                                  const TextInputType.numberWithOptions(),
                              obscureText: false,
                              textCapitalization: TextCapitalization.words,
                            ),
                          ),
                        ],
                      ),
                    if (priceType != 'Cheque') const SizedBox(height: 10),
                    if (priceType == 'Credit')
                      Row(
                        children: [
                          const Text('Credit:'),
                          const SizedBox(width: 30),
                          Expanded(
                            child: IgnorePointer(
                              ignoring: true,
                              child: CustomTextField(
                                controller: creditController,
                                name: "credit",
                                prefixIcon: Icons.monetization_on_outlined,
                                readOnly: _isToggled,
                                textInputType:
                                    const TextInputType.numberWithOptions(),
                                onChange: (v) {
                                  setState(() {
                                    creditBalance = (double.tryParse(
                                            creditController.text) ??
                                        0.00);
                                    // tempBalCreditController =
                                    //     double.tryParse(creditController.text) ??
                                    //         0.00;
                                    // balance = balance.abs() +
                                    //     (double.tryParse(creditController.text) ??
                                    //         0.00) -
                                    //     netTotal -
                                    //     tempBalCashController;
                                  });
                                },
                                obscureText: false,
                                textCapitalization: TextCapitalization.words,
                              ),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 10),
                    if (priceType != 'Cash')
                      Row(
                        children: [
                          const Text('Cheque'),
                          IconButton(
                            onPressed: () {
                              if (_isToggled == false) {
                                openDialog();
                              }
                            },
                            icon: const Icon(
                              Icons.add_box_sharp,
                              color: Colors.orange,
                            ),
                          )
                        ],
                      ),
                    // const SizedBox(height: 10),
                    // // Text area
                    // TextFormField(
                    //   maxLines: null, // Allows multiple lines of text
                    //   decoration: InputDecoration(
                    //     hintText: 'Enter additional information...',
                    //     border: OutlineInputBorder(),
                    //   ),
                    // ),
                  ],
                ),
              ),
              (chequeList.isNotEmpty)
                  ? Expanded(
                      child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: chequeList.length,
                          itemBuilder: (context, index) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 5.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  color: Colors.orange[50],
                                  border: Border(
                                    bottom:
                                        BorderSide(color: Colors.grey.shade300),
                                  ),
                                ),
                                child: ListTile(
                                    title: Text(
                                      '${chequeList[index].bankNo ?? ''} - ${chequeList[index].branchNo ?? ''}',
                                      style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.orange),
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                            'Cheque No  - ${chequeList[index].chequeNo ?? ''}'),
                                        Text(
                                            'Account No - ${chequeList[index].accountNo ?? ''}')
                                      ],
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const SizedBox(
                                              height: 8,
                                            ),
                                            Text(
                                              'LKR ${chequeList[index].chequeAmount?.toStringAsFixed(2) ?? ''}',
                                              style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.bold),
                                            ),
                                            Text(
                                              chequeList[index].date ?? '',
                                              style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(width: 10),
                                        IconButton(
                                            onPressed: () {
                                              onClickDeleteCheque(index);
                                            },
                                            icon: const Icon(Icons.delete))
                                      ],
                                    )),
                              ),
                            );
                          }),
                    )
                  : const Spacer(),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (checkerr == 'YES')
                          Row(
                            children: [
                              Switch(
                                value: _isToggled,
                                activeColor: Colors.yellow,
                                onChanged: (value) {
                                  _toggle();
                                },
                              ),
                              Text(_isToggled
                                  ? 'Without Reciept'
                                  : 'With Reciept'),
                            ],
                          ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Net Total",
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text('LKR ${netTotal.toStringAsFixed(2)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Paid",
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text('LKR ${getPaidAmount()}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Balance",
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text(
                                'LKR ${(_paidValue() - netTotal).toStringAsFixed(2)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: <Widget>[
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              const Color.fromARGB(255, 222, 171, 95),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.0),
                          ),
                        ),
                        child: const Text(
                          'Back',
                          style: TextStyle(fontSize: 15.0, color: Colors.white),
                        ),
                        onPressed: () {
                          widget.callBackForBack();
                        },
                      ),
                    ),
                  ),
                  const SizedBox(
                    width: 10,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4.0, vertical: 5),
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
                        onPressed: _isSaving
                            ? null
                            : () {
                                onPressedSave();
                              },
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  onClickOk() {
    if (_formKey.currentState!.validate() &&
        selectedBankCode != '' &&
        selectedBranchCode != '') {
      chequeList.add(Cheque(
          bankNo: selectedBankCode,
          chequeAmount: double.tryParse(chqAmountController.text.trim()),
          chequeNo: chqNoController.text.toString(),
          branchNo: selectedBranchCode,
          date: selectedDate,
          accountNo: chqAccNoController.text.toString(),
          userId: userId));

      setState(() {
        chequePaid = chequePaid +
            (double.tryParse(chqAmountController.text.trim()) ?? 0.00);
        balance = chequePaid + cashBalance - netTotal;

        chqAccNoController.text = "";
        chqAmountController.text = "";
        isVisibleBranchList = false;
        menuBankController.text = '';
        _clearBranchSearch();
        selectedBank = null;
        selectedBankCode = '';
        selectedDate = "";
        chqNoController.text = "";
        dateController.text = "";
        isBankError = false;
        isBranchError = false;
      });

      Get.snackbar(
        'Success',
        'Cheque Added',
        backgroundColor: const Color.fromARGB(255, 50, 118, 52),
        colorText: Colors.white,
      );
      Navigator.of(context).pop();
    }
  }

  onClickDeleteCheque(int index) {
    setState(() {
      chequePaid = chequePaid - chequeList[index].chequeAmount!;
      balance = chequePaid + cashBalance - netTotal;
      chequeList.removeAt(index);
    });
  }

  onCancel() {
    chqAccNoController.text = "";
    chqAmountController.text = "";
    selectedDate = "";
    chqNoController.text = "";
    dateController.text = "";
    isVisibleBranchList = false;
    menuBankController.text = '';
    _clearBranchSearch();
    selectedBank = null;
    selectedBankCode = '';
    isBankError = false;
    isBranchError = false;
  }

  amountValidator(String controller, errorItem) {
    final double? amount = double.tryParse(controller.trim());
    if (amount == null || amount == 0.00) {
      return '$errorItem required';
    }
  }

  Future openDialog() => showDialog(
        barrierDismissible: false,
        context: context,
        builder: (context) =>
            StatefulBuilder(builder: (context, setPopUpState) {
          return AlertDialog(
            title: const Text("Add Cheque Details"),
            content: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonHideUnderline(
                      child: DropdownMenu<BankAndCode>(
                        controller: menuBankController,
                        menuHeight: MediaQuery.of(context).size.height / 2,
                        width: MediaQuery.of(context).size.width - 100,
                        hintText: "Search Bank",
                        requestFocusOnTap: true,
                        enableFilter: true,
                        menuStyle: MenuStyle(
                          backgroundColor: MaterialStateProperty.all<Color>(
                              Colors.orange.shade100),
                        ),
                        label: const Text('Select Bank'),
                        onSelected: (BankAndCode? bank) {
                          setPopUpState(() {
                            _clearBranchSearch();
                            selectedBankCode = bank?.bankCode ?? '';
                            isVisibleBranchList = selectedBankCode.isNotEmpty;
                            isBankError = false;
                          });
                        },
                        dropdownMenuEntries: bankFilteredList.isEmpty
                            ? []
                            : bankFilteredList
                                .map<DropdownMenuEntry<BankAndCode>>(
                                    (BankAndCode bank) {
                                return DropdownMenuEntry<BankAndCode>(
                                  value: bank,
                                  label: '${bank.bankName!} - ${bank.bankCode}',
                                );
                              }).toList(),
                        searchCallback: (entries, query) {
                          if (query.isEmpty) {
                            return null;
                          }
                          final int index = entries.indexWhere(
                              (DropdownMenuEntry<BankAndCode> entry) =>
                                  entry.label == query);

                          return index != -1 ? index : null;
                        },
                      ),
                    ),
                    if (isBankError)
                      const Text(
                        'Bank required',
                        style: TextStyle(color: Colors.red),
                      ),
                    if (isVisibleBranchList)
                      const SizedBox(
                        height: 16,
                      ),
                    if (isVisibleBranchList)
                      TextField(
                        controller: menuBranchController,
                        decoration: const InputDecoration(
                          labelText: 'Branch name',
                          hintText: 'Type branch name',
                        ),
                        onChanged: (String value) {
                          if (_suppressBranchSearch) {
                            return;
                          }
                          selectedBranchCode = '';
                          _scheduleBranchSearch(
                            value,
                            context,
                            setPopUpState,
                          );
                        },
                      ),
                    if (isVisibleBranchList &&
                        menuBranchController.text.trim().isNotEmpty &&
                        menuBranchController.text.trim().length < 2)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text('Type at least 2 letters'),
                      ),
                    if (isVisibleBranchList &&
                        _branchSearchSettled &&
                        selectedBranchCode.isEmpty &&
                        bankBarnchNameList.isEmpty &&
                        menuBranchController.text.trim().length >= 2)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text('No matching branch'),
                      ),
                    if (isVisibleBranchList && bankBarnchNameList.isNotEmpty)
                      SizedBox(
                        height: 180,
                        child: ListView.builder(
                          itemCount: bankBarnchNameList.length,
                          itemBuilder: (BuildContext context, int index) {
                            final Bank branch = bankBarnchNameList[index];
                            final String label = _branchLabel(branch);
                            return ListTile(
                              dense: true,
                              title: Text(label),
                              onTap: () {
                                _branchSearchTimer?.cancel();
                                _branchSearchToken++;
                                _suppressBranchSearch = true;
                                menuBranchController.text = label;
                                _suppressBranchSearch = false;
                                setPopUpState(() {
                                  selectedBranchCode = branch.branchNo ?? '';
                                  bankBarnchNameList = [];
                                  isBranchError = false;
                                });
                              },
                            );
                          },
                        ),
                      ),
                    if (isBranchError && isVisibleBranchList)
                      const Text(
                        'Branch required',
                        style: TextStyle(color: Colors.red),
                      ),
                    TextFormField(
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter a Cheque No';
                        } else if (!RegExp(r'^\d{6}$').hasMatch(value)) {
                          return 'Cheque No must be exactly 6 digits';
                        }
                        return null; // Return null if validation passes
                      },
                      decoration: const InputDecoration(
                        labelText: "Cheque No",
                      ),
                      controller: chqNoController,
                      keyboardType: const TextInputType.numberWithOptions(),
                    ),
                    TextFormField(
                      validator: (v) {
                        return amountValidator(
                            chqAmountController.text, 'Amount');
                      },
                      decoration: const InputDecoration(
                        labelText: "Amount",
                      ),
                      controller: chqAmountController,
                      keyboardType: const TextInputType.numberWithOptions(),
                      onChanged: (v) {},
                    ),
                    TextFormField(
                      validator: (v) {
                        return validator(chqAccNoController.text, 'Account No');
                      },
                      decoration: const InputDecoration(
                        labelText: "Account No",
                      ),
                      controller: chqAccNoController,
                      keyboardType: const TextInputType.numberWithOptions(),
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: () async {
                        DateFormat formatter =
                            DateFormat('yyyy-MM-dd HH:mm:ss');
                        DateTime? pickedDate = await showDatePicker(
                          context: context,
                          initialDate: date,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (pickedDate != null) {
                          setState(() {
                            selectedDate = formatter.format(pickedDate);
                            dateController.text = selectedDate;
                            date = pickedDate;
                          });
                        }
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: "Select Date",
                          suffixIcon: Icon(Icons.calendar_today),
                        ),
                        child: TextFormField(
                          validator: (v) {
                            return validator(dateController.text, 'Date');
                          },
                          controller: dateController,
                          enabled: false,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  onCancel();
                  Navigator.of(context).pop();
                },
                child: const Text(
                  "Cancel",
                  style: TextStyle(color: Colors.orange),
                ),
              ),
              TextButton(
                onPressed: () {
                  if (selectedBankCode == '') {
                    setPopUpState(() {
                      isBankError = true;
                    });
                  }
                  if (selectedBranchCode == '') {
                    setPopUpState(() {
                      isBranchError = true;
                    });
                  }
                  onClickOk();
                },
                child: const Text(
                  "Ok",
                  style: TextStyle(color: Colors.orange),
                ),
              ),
            ],
          );
        }),
      );
}
