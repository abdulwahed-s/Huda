/// The gallery's shelves, one per intent, in the order they are shown.
/// Every card is on exactly one.
enum CardShelf {
  jumuah(['01', '02', '03', '04']),
  ramadan(['05', '06', '07', '23', '24', '25']),
  eid(['11', '12', '08', '09', '10', '26', '27', '77']),
  life(['18', '19', '20', '21', '22', '31', '32', '33', '34', '35', '76', '78']),
  dear(['55', '58', '57', '62', '59', '60', '56', '61']),
  kind(['36', '37', '38', '39', '40', '41', '42', '43', '79', '63', '64', '65']),
  loved(['46', '44', '45', '47', '48']),
  prophets(['49', '50', '51', '52', '53', '54']),
  heavy(['69', '70', '71', '72', '73', '74', '75']),
  sky(['66', '67', '68']),
  fasts(['16', '17', '13', '14', '15', '28', '29', '30']);

  const CardShelf(this.ids);
  final List<String> ids;

  static CardShelf of(String id) =>
      values.firstWhere((s) => s.ids.contains(id));
}

/// The kind words that can be "today's card": not the answers to another
/// card (63 to 65), which need one to answer.
const dailyKind = ['36', '37', '38', '39', '40', '41', '42', '43', '79'];
