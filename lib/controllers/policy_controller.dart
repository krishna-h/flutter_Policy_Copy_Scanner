import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';

import '../models/policy.dart';
import '../services/ocr_service.dart';
import '../services/pdf_text_service.dart';
import '../services/policy_parser.dart';

const policyBoxName = 'policies';

/// Step 5: GetX controller that runs the pipeline and fills the TextFields.
class PolicyController extends GetxController {
  final _pdfService = PdfTextService();
  final _ocrService = OcrService();
  final _parser = PolicyParser();
  final Box<Policy> box = Hive.box<Policy>(policyBoxName);

  final formKey = GlobalKey<FormState>();
  final policyNumber = TextEditingController();
  final insurerName = TextEditingController();
  final policyHolderName = TextEditingController();
  final policyType = TextEditingController();
  final startDate = TextEditingController();
  final endDate = TextEditingController();
  final premiumAmount = TextEditingController();
  final sumInsured = TextEditingController();
  final vehicleNumber = TextEditingController();
  final mobile = TextEditingController();
  final email = TextEditingController();

  List<TextEditingController> get _all => [
        policyNumber, insurerName, policyHolderName, policyType, startDate,
        endDate, premiumAmount, sumInsured, vehicleNumber, mobile, email,
      ];

  final isProcessing = false.obs;
  final status = ''.obs;
  final fileName = RxnString();
  final usedOcr = false.obs;
  final extractedText = ''.obs;
  final matchedFields = 0.obs;
  final policies = <Policy>[].obs;

  /// Mirrors [policyType] so labels (IDV / Sum Insured / Sum Assured) update.
  final selectedType = ''.obs;

  /// Set when the uploaded motor policy is third-party only (no IDV).
  final thirdPartyOnly = false.obs;

  String? _filePath;
  Policy? _editing;
  bool get isEditing => _editing != null;

  @override
  void onInit() {
    super.onInit();
    policyType.addListener(() => selectedType.value = policyType.text);
    _loadPolicies();
  }

  void _loadPolicies() {
    policies.assignAll(box.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
  }

  /// Steps 1–5.
  Future<void> pickAndProcessPdf() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    final path = file?.path;
    if (file == null || path == null) return;

    clearForm();
    _filePath = path;
    fileName.value = file.name;
    isProcessing.value = true;

    try {
      status.value = 'Reading PDF text…';
      var text = await _pdfService.extractText(path);

      if (_pdfService.needsOcr(text)) {
        usedOcr.value = true;
        status.value = 'Scanned PDF detected, running OCR…';
        text = await _ocrService.recognizePdf(
          path,
          onProgress: (p, t) => status.value = 'Running OCR on page $p of $t…',
        );
      }
      extractedText.value = text;

      status.value = 'Identifying policy fields…';
      final parsed = _parser.parse(text);
      _populate(parsed);
      thirdPartyOnly.value = parsed.thirdPartyOnly;
      matchedFields.value = parsed.matchedCount;
      status.value = parsed.matchedCount == 0
          ? 'No fields recognised. Please fill the form manually.'
          : '${parsed.matchedCount} of 11 fields auto-filled. Please review.';
    } catch (e) {
      status.value = 'Could not read this PDF: $e';
    } finally {
      isProcessing.value = false;
    }
  }

  void _populate(ParsedPolicy p) {
    policyNumber.text = p.policyNumber ?? '';
    insurerName.text = p.insurerName ?? '';
    policyHolderName.text = p.policyHolderName ?? '';
    policyType.text = p.policyType ?? '';
    startDate.text = p.startDate ?? '';
    endDate.text = p.endDate ?? '';
    premiumAmount.text = p.premiumAmount ?? '';
    sumInsured.text = p.sumInsured ?? '';
    vehicleNumber.text = p.vehicleNumber ?? '';
    mobile.text = p.mobile ?? '';
    email.text = p.email ?? '';
  }

  /// Step 6.
  Future<bool> savePolicy() async {
    if (!(formKey.currentState?.validate() ?? false)) return false;

    final existing = _editing;
    if (existing != null) {
      existing
        ..policyNumber = policyNumber.text.trim()
        ..insurerName = insurerName.text.trim()
        ..policyHolderName = policyHolderName.text.trim()
        ..policyType = policyType.text.trim()
        ..startDate = startDate.text.trim()
        ..endDate = endDate.text.trim()
        ..premiumAmount = premiumAmount.text.trim()
        ..sumInsured = sumInsured.text.trim()
        ..vehicleNumber = vehicleNumber.text.trim()
        ..mobile = mobile.text.trim()
        ..email = email.text.trim();
      await existing.save();
    } else {
      await box.add(Policy(
        policyNumber: policyNumber.text.trim(),
        insurerName: insurerName.text.trim(),
        policyHolderName: policyHolderName.text.trim(),
        policyType: policyType.text.trim(),
        startDate: startDate.text.trim(),
        endDate: endDate.text.trim(),
        premiumAmount: premiumAmount.text.trim(),
        sumInsured: sumInsured.text.trim(),
        vehicleNumber: vehicleNumber.text.trim(),
        mobile: mobile.text.trim(),
        email: email.text.trim(),
        sourceFilePath: _filePath,
      ));
    }
    _loadPolicies();
    return true;
  }

  void startNew() => clearForm();

  void startEdit(Policy p) {
    clearForm();
    _editing = p;
    _filePath = p.sourceFilePath;
    policyNumber.text = p.policyNumber;
    insurerName.text = p.insurerName;
    policyHolderName.text = p.policyHolderName;
    policyType.text = p.policyType;
    startDate.text = p.startDate;
    endDate.text = p.endDate;
    premiumAmount.text = p.premiumAmount;
    sumInsured.text = p.sumInsured;
    vehicleNumber.text = p.vehicleNumber;
    mobile.text = p.mobile;
    email.text = p.email;
  }

  Future<void> deletePolicy(Policy p) async {
    await p.delete();
    _loadPolicies();
  }

  void clearForm() {
    for (final c in _all) {
      c.clear();
    }
    _editing = null;
    _filePath = null;
    fileName.value = null;
    usedOcr.value = false;
    thirdPartyOnly.value = false;
    extractedText.value = '';
    matchedFields.value = 0;
    status.value = '';
  }

  @override
  void onClose() {
    for (final c in _all) {
      c.dispose();
    }
    _ocrService.dispose();
    super.onClose();
  }
}
