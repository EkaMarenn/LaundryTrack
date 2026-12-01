/// Ordered washing-flow stages shared by customer and admin UIs.
class OrderStages {
  OrderStages._();

  static const List<String> all = [
    'order_received',
    'washing',
    'drying',
    'ironing',
    'ready_for_pickup',
    'completed',
  ];

  static const Map<String, String> labels = {
    'order_received': 'Pesanan Diterima',
    'washing': 'Dicuci',
    'drying': 'Dijemur',
    'ironing': 'Disetrika',
    'ready_for_pickup': 'Siap Diambil',
    'completed': 'Selesai',
  };

  static int indexOf(String status) => all.indexOf(status);

  /// Stages strictly after [status], in order. Empty when already completed.
  static List<String> forwardFrom(String status) {
    final index = indexOf(status);
    if (index < 0) return const [];
    return all.sublist(index + 1);
  }

  static String labelOf(String status) => labels[status] ?? status;
}

