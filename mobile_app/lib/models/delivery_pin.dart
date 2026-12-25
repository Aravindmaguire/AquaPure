class DeliveryPin {
  const DeliveryPin(this.latitude, this.longitude);
  final double latitude;
  final double longitude;

  String get label =>
      '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';
  Map<String, double> get fields => {
    'latitude': latitude,
    'longitude': longitude,
  };

  static DeliveryPin? read(Map<String, dynamic> data) {
    final lat = data['latitude'], lon = data['longitude'];
    if (lat is num && lon is num && lat.abs() <= 90 && lon.abs() <= 180) {
      return DeliveryPin(lat.toDouble(), lon.toDouble());
    }
    return null;
  }
}
