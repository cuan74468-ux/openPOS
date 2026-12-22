import 'package:flutter/material.dart';

IconData paymentIcon(String method) => switch (method) {
      'cash' => Icons.payments_rounded,
      'transfer' => Icons.account_balance_outlined,
      'qris' => Icons.qr_code_2,
      _ => Icons.credit_card_rounded,
    };
