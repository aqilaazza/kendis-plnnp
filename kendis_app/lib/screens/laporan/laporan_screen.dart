import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/app_theme.dart';
import '../../models/penugasan_model.dart';
import '../../services/penugasan_service.dart';
import '../../services/nav_controller.dart';
import '../notifikasi/notifikasi_screen.dart';
import '../penugasan/penugasan_detail_screen.dart';
import 'isi_laporan_screen.dart';
import 'detail_laporan_screen.dart';

enum _MainTab { perluDiisi, riwayat }

class LaporanScreen extends StatefulWidget {
  /// id_request dari notifikasi yang di-tap (kalau screen ini dibuka lewat
  /// notifikasi). Kalau diisi, screen otomatis pindah ke tab yang sesuai
  /// (Perlu Diisi / Riwayat tergantung status laporan-nya), scroll ke card
  /// tersebut, dan kasih highlight visual.
  final int? highlightId;

  const LaporanScreen({super.key, this.highlightId});

  @override
  State<LaporanScreen> createState() => _LaporanScreenState();
}

class _LaporanScreenState extends State<LaporanScreen> {
  late Future<List<PenugasanModel>> _future;
  final _searchCtrl = TextEditingController();
  _MainTab _tab = _MainTab.perluDiisi;

  final GlobalKey _highlightKey = GlobalKey();
  bool _scrolledToHighlight = false;

  @override
  void initState() {
    super.initState();
    _future = _loadData();
    _searchCtrl.addListener(() => setState(() {}));
    NavController.instance.pendingLaporanTab.addListener(_applyPendingTab);

    if (widget.highlightId != null) {
      // Begitu data pertama datang, tentukan tab yang tepat berdasarkan
      // status laporan item yang dituju (belum diisi -> tab Perlu Diisi,
      // sudah diisi -> tab Riwayat), baru dilanjut scroll ke card-nya.
      _future.then((all) {
        if (!mounted) return;
        // PENTING: highlightId yang dikirim dari notifikasi itu adalah
        // id_request (request_kendis.id) -- BUKAN penugasan.id. Dua tabel
        // ini sama-sama auto-increment angka, jadi kalau salah dibandingkan
        // ke p.id, bisa "ketuker" nyasar ke penugasan lain yang p.id-nya
        // kebetulan sama dengan id_request yang dituju.
        final match = all.where((p) => p.idRequest == widget.highlightId).toList();
        if (match.isEmpty) return;
        final autoTab = match.first.sudahLapor ? _MainTab.riwayat : _MainTab.perluDiisi;
        setState(() => _tab = autoTab);
        _scrolledToHighlight = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = _highlightKey.currentContext;
          if (ctx != null) {
            Scrollable.ensureVisible(
              ctx,
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeInOut,
              alignment: 0.1,
            );
          }
        });
      });
    }
  }

  @override
  void dispose() {
    NavController.instance.pendingLaporanTab.removeListener(_applyPendingTab);
    _searchCtrl.dispose();
    super.dispose();
  }

  void _applyPendingTab() {
    final requestedTab = NavController.instance.pendingLaporanTab.value;
    if (requestedTab == null) return;
    NavController.instance.pendingLaporanTab.value = null;
    if (!mounted) return;

    final tab = requestedTab == 'riwayat' ? _MainTab.riwayat : _MainTab.perluDiisi;
    _searchCtrl.clear();
    setState(() {
      _tab = tab;
      _future = _loadData();
    });
  }

  /// Riwayat pelaporan harus mencakup semua perjalanan yang SUDAH DIMULAI
  /// (on_trip / completed / rated), bukan cuma yang statusnya 'selesai'.
  /// Kalau cuma pakai status: 'selesai', penugasan yang sedang on_trip
  /// (laporan belum diisi driver) tidak akan pernah muncul di sini — karena
  /// status baru berubah jadi 'completed' SETELAH driver submit laporan.
  Future<List<PenugasanModel>> _loadData() async {
    final all = await PenugasanService.getList(status: 'semua');
    return all.where((p) => p.isBerangkat).toList();
  }

  Future<void> _refresh() async {
    setState(() => _future = _loadData());
    await _future;
  }

  bool _matchesSearch(PenugasanModel p) {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    return p.kodeRequest.toLowerCase().contains(q) || p.tempatTujuan.toLowerCase().contains(q);
  }

  /// Laporan yang trip-nya sudah jalan tapi BELUM diisi driver.
  List<PenugasanModel> _belumDiisi(List<PenugasanModel> all) {
    return all.where((p) => !p.sudahLapor && _matchesSearch(p)).toList();
  }

  /// Riwayat: laporan yang sudah diisi (completed/rated).
  List<PenugasanModel> _riwayat(List<PenugasanModel> all) {
    return all.where((p) => p.sudahLapor && _matchesSearch(p)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: FutureBuilder<List<PenugasanModel>>(
                  future: _future,
                  builder: (context, snapshot) {
                    final isLoading = snapshot.connectionState == ConnectionState.waiting;
                    final allData = snapshot.data ?? [];
                    final belumDiisi = _belumDiisi(allData);
                    final riwayat = _riwayat(allData);

                    final activeList = _tab == _MainTab.perluDiisi ? belumDiisi : riwayat;

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                      children: [
                        Text('Daftar laporan perjalanan yang telah terkirim.',
                            style: TextStyle(color: AppColors.textBody, fontSize: 13)),
                        const SizedBox(height: 16),

                        _MainTabChips(
                          value: _tab,
                          countPerluDiisi: belumDiisi.length,
                          countRiwayat: riwayat.length,
                          onChanged: (v) => setState(() => _tab = v),
                        ),
                        const SizedBox(height: 12),

                        TextField(
                          controller: _searchCtrl,
                          decoration: InputDecoration(
                            hintText: "Cari laporan...",
                            prefixIcon: const Icon(Icons.search),
                            filled: true,
                            fillColor: const Color(0xFFF5F7FA),
                            prefixIconColor: Colors.grey,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(15),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(15),
                              borderSide: BorderSide.none,
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(15),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        if (isLoading)
                          const Padding(
                            padding: EdgeInsets.only(top: 40),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (snapshot.hasError)
                          Center(child: Text('Gagal memuat: ${snapshot.error}'))
                        else if (activeList.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 40),
                            child: Center(
                              child: Text(
                                _tab == _MainTab.perluDiisi
                                    ? 'Tidak ada laporan yang perlu diisi.'
                                    : 'Belum ada laporan yang terkirim.',
                                style: TextStyle(color: AppColors.textMuted),
                              ),
                            ),
                          )
                        else
                          // PENTING: dicocokkan ke idRequest (request_kendis.id),
                          // bukan p.id (penugasan.id) -- lihat catatan di initState.
                          ...activeList.map((p) => _LaporanCard(
                                key: p.idRequest == widget.highlightId ? _highlightKey : null,
                                penugasan: p,
                                highlighted: p.idRequest == widget.highlightId,
                              )),

                        if (!isLoading && !snapshot.hasError && _tab == _MainTab.riwayat && allData.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _RingkasanBulanIni(list: allData),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // HEADER (samakan dengan ProfilScreen)
  // ---------------------------------------------------------------------

  Widget _buildHeader(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.background,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200, width: 1)),
      ),
      child: Row(
        children: [
          // Tombol kembali -- cuma muncul kalau screen ini dibuka lewat
          // push (mis. dari notifikasi), bukan waktu jadi tab utama di
          // bottom nav. Sama seperti pola di PenugasanListScreen.
          if (Navigator.of(context).canPop())
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back, color: AppColors.primary),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          if (Navigator.of(context).canPop()) const SizedBox(width: 8),
          const Text('Riwayat Pelaporan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.primary)),
          const Spacer(),
          InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotifikasiScreen()),
              );
            },
            borderRadius: BorderRadius.circular(20),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.notifications_none_outlined, size: 22, color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabOption {
  final _MainTab tab;
  final String label;
  final int count;
  const _TabOption(this.tab, this.label, this.count);
}

/// Segmented tab: Perlu Diisi / Riwayat — menggantikan filter tanggal lama
/// (Semua / Minggu Ini / Bulan Ini) dengan filter status laporan.
class _MainTabChips extends StatelessWidget {
  final _MainTab value;
  final int countPerluDiisi;
  final int countRiwayat;
  final ValueChanged<_MainTab> onChanged;
  const _MainTabChips({
    required this.value,
    required this.countPerluDiisi,
    required this.countRiwayat,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final options = [
      _TabOption(_MainTab.perluDiisi, 'Perlu Diisi', countPerluDiisi),
      _TabOption(_MainTab.riwayat, 'Riwayat', countRiwayat),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: options.map((opt) {
          final isSelected = opt.tab == value;
          final label = opt.label;
          final count = opt.count;
          // Badge "Perlu Diisi" harus selalu mencolok (solid warning color),
          // apapun state selected-nya — ini sinyal ada tindakan yang harus
          // dilakukan, bukan sekadar info jumlah biasa kayak Riwayat.
          final isUrgent = opt.tab == _MainTab.perluDiisi && count > 0;

          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(opt.tab),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: isSelected
                      ? [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 6, offset: const Offset(0, 1))]
                      : null,
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected || isUrgent ? FontWeight.w600 : FontWeight.w400,
                        color: isSelected
                            ? AppColors.primary
                            : (isUrgent ? AppColors.warning : AppColors.textMuted),
                      ),
                    ),
                    // Badge angka HANYA muncul di tab "Perlu Diisi".
                    // Tab "Riwayat" tidak menampilkan jumlah data.
                    if (opt.tab == _MainTab.perluDiisi && count > 0) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: isUrgent
                              ? AppColors.warning
                              : (isSelected ? AppColors.primary : AppColors.textMuted).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$count',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: isUrgent
                                ? Colors.white
                                : (isSelected ? AppColors.primary : AppColors.textMuted),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _LaporanCard extends StatelessWidget {
  final PenugasanModel penugasan;

  /// True kalau card ini yang dituju dari notifikasi -- dikasih border gold
  /// + tag "Dari Notifikasi" biar user langsung notice tanpa harus nyari.
  final bool highlighted;

  const _LaporanCard({super.key, required this.penugasan, this.highlighted = false});

  static final _rupiah = NumberFormat.decimalPattern('id_ID');

  /// Kalau laporan BELUM diisi, langsung buka form Isi Laporan — skip layar
  /// detail. Kalau SUDAH diisi (riwayat), buka layar Detail Laporan yang
  /// nampilin data laporan yang sudah dikirim (odometer, BBM, tol, parkir,
  /// foto bukti) — bukan detail penugasan biasa.
  void _openReport(BuildContext context) {
    if (penugasan.sudahLapor) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => DetailLaporanScreen(penugasan: penugasan)),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => IsiLaporanScreen(penugasan: penugasan)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sudahLapor = penugasan.sudahLapor;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openReport(context),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: highlighted
                  ? Border.all(color: AppColors.accentGold, width: 2)
                  : (sudahLapor ? null : Border.all(color: AppColors.primary.withOpacity(0.3), width: 1.2)),
              color: highlighted ? AppColors.accentGold.withOpacity(0.05) : null,
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (highlighted) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.accentGold,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.notifications_active, size: 12, color: Colors.white),
                        SizedBox(width: 4),
                        Text(
                          'Dari Notifikasi',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                // Baris tanggal + badge status
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${penugasan.tanggalBerangkat}  •  ${penugasan.jamBerangkat} WIB',
                        style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                    _StatusBadge(penugasan: penugasan),
                  ],
                ),
                const SizedBox(height: 10),

                // Rute
                Row(
                  children: [
                    Icon(sudahLapor ? Icons.check_circle : Icons.local_shipping_outlined,
                        size: 16, color: sudahLapor ? AppColors.success : AppColors.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        penugasan.lokasiTujuan != null && penugasan.lokasiTujuan!.isNotEmpty
                            ? '${penugasan.tempatTujuan} → ${penugasan.lokasiTujuan}'
                            : penugasan.tempatTujuan,
                        style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Grid info 2 kolom
                Row(
                  children: [
                    Expanded(
                      child: _InfoItem(
                        label: 'KODE REQUEST',
                        value: penugasan.kodeRequest,
                        valueColor: AppColors.primary,
                      ),
                    ),
                    Expanded(
                      child: _InfoItem(
                        label: 'PEMOHON',
                        value: penugasan.namaPemohon ?? '-',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _InfoItem(
                        label: 'KOTA TUJUAN',
                        value: penugasan.tempatTujuan,
                      ),
                    ),
                    Expanded(
                      child: _InfoItem(
                        label: 'KENDARAAN',
                        value: penugasan.nopol ?? '-',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _InfoItem(
                        label: 'WAKTU BERANGKAT',
                        value: '${penugasan.tanggalBerangkat}, ${penugasan.jamBerangkat}',
                      ),
                    ),
                    Expanded(
                      child: _InfoItem(
                        label: 'TOTAL BIAYA',
                        value: sudahLapor ? 'Rp ${_rupiah.format(penugasan.totalPelaporan)}' : '-',
                        valueColor: AppColors.primary,
                      ),
                    ),
                  ],
                ),

                if (!sudahLapor) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _openReport(context),
                      icon: const Icon(Icons.edit_note, size: 18),
                      label: const Text('Isi Laporan'),
                      style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  const _InfoItem({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontWeight: FontWeight.w600, letterSpacing: 0.3)),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, color: valueColor ?? AppColors.textBody, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final PenugasanModel penugasan;
  const _StatusBadge({required this.penugasan});

  // Warna khusus untuk status 'Terkirim' (laporan sudah masuk, belum dinilai).
  static const Color _infoColor = Color(0xFF2563EB);

  @override
  Widget build(BuildContext context) {
    late final Color color;
    late final String label;

    if (!penugasan.sudahLapor) {
      // Trip sudah dimulai tapi laporan belum diisi driver.
      color = AppColors.warning;
      label = 'Perlu Diisi';
    } else if (penugasan.statusRequest == 'rated') {
      // Laporan sudah diisi dan sudah dinilai/disetujui pemohon.
      color = AppColors.success;
      label = 'Disetujui';
    } else {
      // Laporan sudah diisi (status 'completed') tapi belum dinilai.
      color = _infoColor;
      label = 'Terkirim';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
      child: Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
    );
  }
}

/// Panel ringkasan di bagian bawah: jumlah laporan, total KM, total biaya bulan ini.
class _RingkasanBulanIni extends StatelessWidget {
  final List<PenugasanModel> list;
  const _RingkasanBulanIni({required this.list});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final bulanIni = list.where((p) {
      final tgl = DateTime.tryParse(p.tanggalBerangkat);
      return tgl != null && tgl.year == now.year && tgl.month == now.month && p.sudahLapor;
    }).toList();

    final jumlahLaporan = bulanIni.length;
    final totalKm = bulanIni.fold<int>(0, (sum, p) => sum + (p.jarakKm ?? 0));
    final totalRp = bulanIni.fold<double>(0, (sum, p) => sum + (p.totalPelaporan ?? 0));

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withOpacity(0.15)),
      ),
      child: Column(
        children: [
          Text('RINGKASAN BULAN INI',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.primary, letterSpacing: 0.5)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _RingkasanStat(value: '$jumlahLaporan', label: 'Laporan'),
              _RingkasanStat(value: '$totalKm', label: 'KM Jarak'),
              _RingkasanStat(value: _formatRingkas(totalRp), label: 'Total Rp'),
            ],
          ),
        ],
      ),
    );
  }

  static String _formatRingkas(double v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}jt';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(0)}rb';
    return v.toStringAsFixed(0);
  }
}

class _RingkasanStat extends StatelessWidget {
  final String value;
  final String label;
  const _RingkasanStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.primaryDark)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
      ],
    );
  }
}