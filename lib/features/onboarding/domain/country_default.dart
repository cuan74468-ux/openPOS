class CountryDefault {
  final String code;
  final String name;
  final String currency;
  final String symbol;
  final String timezone;
  final String taxName;
  final double taxRate;

  const CountryDefault({
    required this.code,
    required this.name,
    required this.currency,
    required this.symbol,
    required this.timezone,
    required this.taxName,
    required this.taxRate,
  });

  factory CountryDefault.fromJson(Map<String, dynamic> j) => CountryDefault(
        code: j['code'] as String,
        name: j['name'] as String,
        currency: j['currency'] as String,
        symbol: j['symbol'] as String,
        timezone: j['timezone'] as String,
        taxName: j['taxName'] as String,
        taxRate: (j['taxRate'] as num).toDouble(),
      );
}

const tokoIndonesia = CountryDefault(
  code: 'ID',
  name: 'Indonesia',
  currency: 'IDR',
  symbol: 'Rp',
  timezone: 'Asia/Jakarta',
  taxName: 'Pajak',
  taxRate: 0,
);

/// Device time governs receipt and reporting dates. Do not infer a store's
/// location from language or silently convert its historic transactions.
({String label, String zone}) waktuIndonesia(Duration offset) =>
    switch (offset.inMinutes) {
      420 => (label: 'WIB', zone: 'Asia/Jakarta'),
      480 => (label: 'WITA', zone: 'Asia/Makassar'),
      540 => (label: 'WIT', zone: 'Asia/Jayapura'),
      _ => (label: 'Cek jam HP', zone: tokoIndonesia.timezone),
    };

String get jamPerangkat => waktuIndonesia(DateTime.now().timeZoneOffset).label;
