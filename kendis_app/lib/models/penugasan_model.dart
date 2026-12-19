import '../config/app_config.dart';

class PenugasanModel {
  final int id;
  final int idRequest;
  final String kodeRequest;
  final String tempatTujuan;
  final String? lokasiTujuan;
  final String tanggalBerangkat;
  final String jamBerangkat;
  final String? tanggalKembali;
  final String? jamKembali;
  final String kegiatan;
  final int jumlahPenumpang;
  final String statusValidasiPool;
  final bool isBerangkat;
  final String statusRequest;
  final String? nopol;
  final String? merkKendaraan;
  final String? warnaKendaraan;
  final String? namaPemohon;
  final String? hpPemohon;
  final String? namaAtasan;
  final double? totalPelaporan;
  final int? odoStart;
  final int? odoStop;

  // === Field detail laporan (ikut dari LEFT JOIN laporan_driver) ===
  final double? literBbm;
  final double? rupiahBbm;
  final double? rupiahTol;
  final double? rupiahParkir;
  final String? fotoBbmUrl;
  final String? fotoTolUrl;
  final String? fotoParkirUrl;
  final String? tanggalLapor;

  PenugasanModel({
    required this.id,
    required this.idRequest,
    required this.kodeRequest,
    required this.tempatTujuan,
    this.lokasiTujuan,
    required this.tanggalBerangkat,
    required this.jamBerangkat,
    this.tanggalKembali,
    this.jamKembali,
    required this.kegiatan,
    required this.jumlahPenumpang,
    required this.statusValidasiPool,
    required this.isBerangkat,
    required this.statusRequest,
    this.nopol,
    this.merkKendaraan,
    this.warnaKendaraan,
    this.namaPemohon,
    this.hpPemohon,
    this.namaAtasan,
    this.totalPelaporan,
    this.odoStart,
    this.odoStop,
    this.literBbm,
    this.rupiahBbm,
    this.rupiahTol,
    this.rupiahParkir,
    this.fotoBbmUrl,
    this.fotoTolUrl,
    this.fotoParkirUrl,
    this.tanggalLapor,
  });

  factory PenugasanModel.fromJson(Map<String, dynamic> json) {
    return PenugasanModel(
      id: int.parse(json['id'].toString()),
      idRequest: int.parse(json['id_request'].toString()),
      kodeRequest: json['kode_request'] ?? '',
      tempatTujuan: json['tempat_tujuan'] ?? '',
      lokasiTujuan: json['lokasi_tujuan'],
      tanggalBerangkat: json['req_tgl_berangkat'] ?? json['tanggal_berangkat'] ?? '',
      jamBerangkat: json['jam_berangkat'] ?? '',
      tanggalKembali: json['req_tgl_kembali'] ?? json['tanggal_kembali'],
      jamKembali: json['jam_kembali'],
      kegiatan: json['kegiatan'] ?? '',
      jumlahPenumpang: int.tryParse(json['jumlah_penumpang']?.toString() ?? '1') ?? 1,
      statusValidasiPool: json['status_validasi_atasan_pool'] ?? 'pending',
      isBerangkat: json['is_berangkat'].toString() == '1',
      statusRequest: json['status_request'] ?? '',
      nopol: json['nopol'],
      merkKendaraan: json['merk'],
      warnaKendaraan: json['warna'],
      namaPemohon: json['nama_pemohon'],
      hpPemohon: json['hp_pemohon'],
      namaAtasan: json['nama_atasan'],
      totalPelaporan: json['total_pelaporan'] != null ? double.tryParse(json['total_pelaporan'].toString()) : null,
      odoStart: json['odo_start'] != null ? int.tryParse(json['odo_start'].toString()) : null,
      odoStop: json['odo_stop'] != null ? int.tryParse(json['odo_stop'].toString()) : null,
      literBbm: json['liter_bbm'] != null ? double.tryParse(json['liter_bbm'].toString()) : null,
      rupiahBbm: json['rupiah_bbm'] != null ? double.tryParse(json['rupiah_bbm'].toString()) : null,
      rupiahTol: json['rupiah_tol'] != null ? double.tryParse(json['rupiah_tol'].toString()) : null,
      rupiahParkir: json['rupiah_parkir'] != null ? double.tryParse(json['rupiah_parkir'].toString()) : null,
      fotoBbmUrl: json['foto_bbm'],
      fotoTolUrl: json['foto_tol'],
      fotoParkirUrl: json['foto_parkir'],
      tanggalLapor: json['tanggal_lapor'],
    );
  }

  /// Jarak tempuh (km), null jika laporan belum diisi
  int? get jarakKm => (odoStart != null && odoStop != null && odoStop! >= odoStart!) ? odoStop! - odoStart! : null;

  /// Laporan dianggap selesai hanya jika odometer akhir valid, sama seperti API.
  bool get sudahLapor => odoStop != null && odoStop! > 0;

  /// Harga per liter dihitung balik dari total rupiah_bbm / liter_bbm,
  /// karena backend cuma nyimpen totalnya (bukan harga satuan terpisah).
  double get hargaPerLiter => (literBbm != null && literBbm! > 0 && rupiahBbm != null) ? rupiahBbm! / literBbm! : 0;

  /// Label status yang ramah untuk ditampilkan ke driver
  String get statusLabel {
    switch (statusRequest) {
      case 'driver_assigned':
        return 'Menunggu Validasi';
      case 'approved_pool':
        return 'Siap Berangkat';
      case 'on_trip':
        return 'Dalam Perjalanan';
      case 'completed':
        return 'Selesai';
      case 'rated':
        return 'Selesai (Dinilai)';
      case 'rejected_atasan':
        return 'Ditolak Atasan';
      case 'rejected_pool':
        return 'Ditolak Pool';
      case 'cancelled':
        return 'Dibatalkan';
      default:
        return statusRequest;
    }
  }

  // === Getter URL foto lengkap ===
  // Foto disajikan lewat endpoint proxy di kendis_api (penugasan/file.php),
  // bukan path fisik langsung. Ini penting karena file bukti disimpan di
  // folder website (kendis/uploads/<folder>/), bukan di dalam kendis_api.
  String? _fotoUrl(String? file, String folder) {
    if (file == null || file.isEmpty) return null;
    final path = Uri.encodeComponent('$folder/$file');
    return '${AppConfig.baseUrl}/penugasan/file.php?path=$path';
  }

  String? get fotoBbmFullUrl => _fotoUrl(fotoBbmUrl, 'bbm');

  String? get fotoTolFullUrl => _fotoUrl(fotoTolUrl, 'tol');

  String? get fotoParkirFullUrl => _fotoUrl(fotoParkirUrl, 'parkir');
}