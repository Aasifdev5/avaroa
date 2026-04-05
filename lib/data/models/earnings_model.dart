// lib/data/models/earnings_model.dart
class DailyEarning {
  final String day;
  final double amount;
  final int trips;

  DailyEarning({
    required this.day,
    required this.amount,
    required this.trips,
  });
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
}
