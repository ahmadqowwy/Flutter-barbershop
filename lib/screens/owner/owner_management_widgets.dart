import 'package:flutter/material.dart';
import 'package:gobarber_mobile/core/constants/app_colors.dart';
import 'package:gobarber_mobile/models/auth_models.dart';
import 'package:gobarber_mobile/services/api_service.dart';

String formatRupiah(double price) {
  final amount = price.round().toString();
  final formatted = amount.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => '.',
  );
  return 'Rp$formatted';
}

Future<bool?> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

class OwnerShopPicker extends StatelessWidget {
  const OwnerShopPicker({
    required this.shops,
    required this.selectedShopId,
    required this.onChanged,
    super.key,
  });

  final List<OwnerBarbershop> shops;
  final int selectedShopId;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<int>(
      initialValue: selectedShopId,
      decoration: const InputDecoration(
        labelText: 'Barbershop',
        border: OutlineInputBorder(),
      ),
      items: [
        for (final shop in shops)
          DropdownMenuItem(value: shop.id, child: Text(shop.name)),
      ],
      onChanged: (value) {
        if (value != null) onChanged(value);
      },
    );
  }
}

class OwnerEmptyState extends StatelessWidget {
  const OwnerEmptyState({
    required this.icon,
    required this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 52, color: AppColors.accent),
          const SizedBox(height: 14),
          Text(message, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    );
  }
}

class OwnerErrorBanner extends StatelessWidget {
  const OwnerErrorBanner({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F0),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message, style: const TextStyle(color: Color(0xFF9B1C1C))),
    );
  }
}

void notifySessionExpired(
  ApiException error,
  ValueChanged<String>? onSessionExpired,
  bool mounted,
) {
  if ((error.statusCode == 401 || error.statusCode == 403) &&
      onSessionExpired != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        onSessionExpired('Sesi Owner telah berakhir. Silakan login kembali.');
      }
    });
  }
}
