class MonthBucket {
  final int year;
  final int month;
  final String label;
  final int count;

  const MonthBucket({
    required this.year,
    required this.month,
    required this.label,
    required this.count,
  });

  DateTime get startDate => DateTime(year, month, 1);
  DateTime get endDate => DateTime(year, month + 1, 0, 23, 59, 59, 999);

  static String getMonthName(int month) {
    const months = [
      '',
      'Yanvar',
      'Fevral',
      'Mart',
      'Aprel',
      'May',
      'İyun',
      'İyul',
      'Avqust',
      'Sentyabr',
      'Oktyabr',
      'Noyabr',
      'Dekabr',
    ];
    if (month >= 1 && month <= 12) {
      return months[month];
    }
    return '';
  }

  static String createLabel(int year, int month) {
    return '${getMonthName(month)} $year';
  }
}
