// lib/data/models/earnings_model.dart

class DailyEarning {
  final String day;
  final double amount;
  final int trips;

  DailyEarning({
    required this.day,
    required this.amount,
    this.trips = 0,
  });

  factory DailyEarning.fromJson(Map<String, dynamic> json) {
    // Safe amount parsing - handles int, double, string, null
    final rawAmount = json['amount'];
    double amount;
    if (rawAmount is int) {
      amount = rawAmount.toDouble();
    } else if (rawAmount is double) {
      amount = rawAmount;
    } else if (rawAmount is String) {
      amount = double.tryParse(rawAmount) ?? 0.0;
    } else {
      amount = 0.0;
    }

    return DailyEarning(
      day: json['day']?.toString() ?? '',
      amount: amount,
      trips: (json['trips'] as num?)?.toInt() ?? 0,
    );
  }
}

class Transaction {
  final String id;
  final double amount;
  final String type;
  final String description;
  final DateTime date;
  final String status;

  Transaction({
    required this.id,
    required this.amount,
    required this.type,
    required this.description,
    required this.date,
    required this.status,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) {
    // Safe amount parsing - handles int, double, string, null
    final rawAmount = json['amount'];
    double amount;
    if (rawAmount is int) {
      amount = rawAmount.toDouble();
    } else if (rawAmount is double) {
      amount = rawAmount;
    } else if (rawAmount is String) {
      amount = double.tryParse(rawAmount) ?? 0.0;
    } else {
      amount = 0.0;
    }

    return Transaction(
      id: json['id']?.toString() ?? '',
      amount: amount,
      type: json['type']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      status: json['status']?.toString() ?? 'completed',
    );
  }
}
