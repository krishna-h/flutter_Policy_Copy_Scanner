import 'package:get/get.dart';
import 'package:flutter/material.dart';

import '../controllers/policy_controller.dart';
import '../services/policy_parser.dart';

class PolicyFormView extends GetView<PolicyController> {
  const PolicyFormView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Scaffold(
      appBar: AppBar(title: Text(c.isEditing ? 'Edit Policy' : 'Add Policy')),
      body: Form(
        key: c.formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!c.isEditing) _UploadCard(),
            const SizedBox(height: 16),
            _field(c.policyNumber, 'Policy Number', Icons.tag, required: true),
            _field(c.insurerName, 'Insurer', Icons.business),
            _field(c.policyHolderName, 'Policy Holder Name', Icons.person),
            Obx(() => _typePicker(c)),
            Row(children: [
              Expanded(child: _dateField(context, c.startDate, 'Start Date')),
              const SizedBox(width: 12),
              Expanded(child: _dateField(context, c.endDate, 'End Date')),
            ]),
            Row(children: [
              Expanded(child: _field(c.premiumAmount, 'Premium', Icons.currency_rupee, number: true, prefix: '₹ ')),
              const SizedBox(width: 12),
              Expanded(
                child: Obx(() => _field(
                      c.sumInsured,
                      PolicyParser.coverLabel(c.selectedType.value.isEmpty ? null : c.selectedType.value),
                      c.selectedType.value == 'Motor' ? Icons.directions_car : Icons.shield,
                      number: true,
                      prefix: '₹ ',
                      helper: c.selectedType.value == 'Motor' && c.thirdPartyOnly.value
                          ? 'Third-party only: no IDV'
                          : null,
                    )),
              ),
            ]),
            Obx(() => c.selectedType.value == 'Motor' || c.selectedType.value.isEmpty
                ? _field(c.vehicleNumber, 'Vehicle Number', Icons.directions_car)
                : const SizedBox.shrink()),
            _field(c.mobile, 'Mobile', Icons.phone, keyboard: TextInputType.phone),
            _field(c.email, 'Email', Icons.email, keyboard: TextInputType.emailAddress),
            Obx(() => c.extractedText.isEmpty
                ? const SizedBox.shrink()
                : ExpansionTile(
                    title: const Text('Extracted text'),
                    tilePadding: EdgeInsets.zero,
                    children: [
                      SelectableText(c.extractedText.value,
                          style: const TextStyle(fontSize: 12, fontFamily: 'monospace')),
                    ],
                  )),
            const SizedBox(height: 16),
            Obx(() => FilledButton.icon(
                  onPressed: c.isProcessing.value
                      ? null
                      : () async {
                          if (await c.savePolicy()) {
                            Get.back();
                            Get.snackbar('Saved', 'Policy saved on this device',
                                snackPosition: SnackPosition.BOTTOM);
                          }
                        },
                  icon: const Icon(Icons.save),
                  label: const Text('Save Policy'),
                )),
          ],
        ),
      ),
    );
  }

  static const _policyTypes = ['Motor', 'Health', 'Life', 'Travel', 'Home', 'Other'];

  Widget _typePicker(PolicyController c) {
    final current = c.selectedType.value;
    final items = [..._policyTypes, if (current.isNotEmpty && !_policyTypes.contains(current)) current];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        key: ValueKey(current),
        initialValue: current.isEmpty ? null : current,
        decoration: const InputDecoration(
          labelText: 'Policy Type',
          prefixIcon: Icon(Icons.category),
          border: OutlineInputBorder(),
        ),
        items: [for (final t in items) DropdownMenuItem(value: t, child: Text(t))],
        onChanged: (v) => c.policyType.text = v ?? '',
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String label, IconData icon,
      {bool required = false, bool number = false, TextInputType? keyboard, String? prefix, String? helper}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: ctrl,
        keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : keyboard,
        decoration: InputDecoration(
          labelText: label,
          prefixText: prefix,
          helperText: helper,
          helperMaxLines: 2,
          prefixIcon: Icon(icon),
          border: const OutlineInputBorder(),
        ),
        validator: required
            ? (v) => (v == null || v.trim().isEmpty) ? '$label is required' : null
            : null,
      ),
    );
  }

  Widget _dateField(BuildContext context, TextEditingController ctrl, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: ctrl,
        readOnly: true,
        decoration: InputDecoration(
          labelText: label,
          hintText: 'dd/mm/yyyy',
          prefixIcon: const Icon(Icons.event),
          border: const OutlineInputBorder(),
        ),
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: _parse(ctrl.text) ?? DateTime.now(),
            firstDate: DateTime(1990),
            lastDate: DateTime(2100),
          );
          if (picked != null) {
            ctrl.text = PolicyParser.normalizeDate(
                    '${picked.day}/${picked.month}/${picked.year}') ??
                '';
          }
        },
      ),
    );
  }

  DateTime? _parse(String s) {
    final p = s.split('/');
    if (p.length != 3) return null;
    final d = int.tryParse(p[0]), m = int.tryParse(p[1]), y = int.tryParse(p[2]);
    return (d == null || m == null || y == null) ? null : DateTime(y, m, d);
  }
}

class _UploadCard extends GetView<PolicyController> {
  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Obx(() => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: c.isProcessing.value ? null : c.pickAndProcessPdf,
                  icon: const Icon(Icons.picture_as_pdf),
                  label: Text(c.fileName.value == null ? 'Upload Policy PDF' : 'Choose another PDF'),
                ),
                if (c.fileName.value != null) ...[
                  const SizedBox(height: 12),
                  Text(c.fileName.value!, style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
                if (c.isProcessing.value) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(),
                ],
                if (c.status.value.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(c.status.value),
                ],
                if (c.usedOcr.value && !c.isProcessing.value)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text('Text read with on-device OCR',
                        style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                  ),
              ],
            )),
      ),
    );
  }
}
