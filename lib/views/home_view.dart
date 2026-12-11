import 'package:get/get.dart';
import 'package:flutter/material.dart';

import '../controllers/policy_controller.dart';
import '../models/policy.dart';
import '../services/policy_parser.dart';
import 'policy_form_view.dart';

class HomeView extends GetView<PolicyController> {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Policies')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          controller.startNew();
          Get.to(() => const PolicyFormView());
        },
        icon: const Icon(Icons.upload_file),
        label: const Text('Add Policy'),
      ),
      body: Obx(() {
        if (controller.policies.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'No policies saved yet.\nTap "Add Policy" to upload a policy PDF.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          itemCount: controller.policies.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, i) => _PolicyCard(policy: controller.policies[i]),
        );
      }),
    );
  }
}

class _PolicyCard extends GetView<PolicyController> {
  const _PolicyCard({required this.policy});
  final Policy policy;

  IconData get _icon => switch (policy.policyType) {
        'Motor' => Icons.directions_car,
        'Health' => Icons.local_hospital,
        'Life' => Icons.favorite,
        'Travel' => Icons.flight,
        'Home' => Icons.home,
        _ => Icons.description,
      };

  @override
  Widget build(BuildContext context) {
    final title = policy.insurerName.isEmpty ? 'Policy' : policy.insurerName;
    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Icon(_icon)),
        title: Text(title),
        subtitle: Text([
          if (policy.policyNumber.isNotEmpty) 'No: ${policy.policyNumber}',
          if (policy.policyHolderName.isNotEmpty) policy.policyHolderName,
          if (policy.sumInsured.isNotEmpty)
            '${PolicyParser.coverLabel(policy.policyType.isEmpty ? null : policy.policyType)}: ₹${policy.sumInsured}',
          if (policy.endDate.isNotEmpty) 'Expires ${policy.endDate}',
        ].join('\n')),
        isThreeLine: true,
        onTap: () {
          controller.startEdit(policy);
          Get.to(() => const PolicyFormView());
        },
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            final ok = await Get.dialog<bool>(AlertDialog(
              title: const Text('Delete policy?'),
              content: Text('Remove $title from this device?'),
              actions: [
                TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
                TextButton(onPressed: () => Get.back(result: true), child: const Text('Delete')),
              ],
            ));
            if (ok == true) controller.deletePolicy(policy);
          },
        ),
      ),
    );
  }
}
