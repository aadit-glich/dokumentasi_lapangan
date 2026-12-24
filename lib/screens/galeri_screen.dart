import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/izin_perangkat.dart';
import '../widgets/empty_state.dart';
import '../widgets/foto_card.dart';
import 'detail_foto_screen.dart';
import 'kamera_preview_screen.dart';

/// Opsi pengurutan daftar foto pada galeri.
enum UrutanGaleri { terbaru, terlama, judulAZ, judulZA }

/// Layar utama: galeri foto dokumentasi lapangan.
class GaleriScreen extends StatefulWidget {
  const GaleriScreen({super.key});

  @override
  State<GaleriScreen> createState() => _GaleriScreenState();
}

class _GaleriScreenState extends State<GaleriScreen> {
  final Set<String> _idTerpilih = {};
  final TextEditingController _cariController = TextEditingController();
  UrutanGaleri _urutanAktif = UrutanGaleri.terbaru;

  bool get _modeSeleksi => _idTerpilih.isNotEmpty;

  @override
  void dispose() {
    _cariController.dispose();
    super.dispose();
  }

  /// Menyaring dan mengurutkan pada salinan daftar tanpa mengubah state asli.
  List<FotoDokumentasi> _filterDanUrutkan(List<FotoDokumentasi> sumber) {
    final kataKunci = _cariController.text.trim().toLowerCase();
    final salinan = sumber.where((foto) {
      if (kataKunci.isEmpty) return true;
      return foto.judul.toLowerCase().contains(kataKunci);
    }).toList();

    switch (_urutanAktif) {
      case UrutanGaleri.terbaru:
        salinan.sort((a, b) => b.waktuAmbil.compareTo(a.waktuAmbil));
      case UrutanGaleri.terlama:
        salinan.sort((a, b) => a.waktuAmbil.compareTo(b.waktuAmbil));
      case UrutanGaleri.judulAZ:
        salinan.sort(
          (a, b) => a.judul.toLowerCase().compareTo(b.judul.toLowerCase()),
        );
      case UrutanGaleri.judulZA:
        salinan.sort(
          (a, b) => b.judul.toLowerCase().compareTo(a.judul.toLowerCase()),
        );
    }
    return salinan;
  }

  void _toggleSeleksi(String id) {
    setState(() {
      if (_idTerpilih.contains(id)) {
        _idTerpilih.remove(id);
      } else {
        _idTerpilih.add(id);
      }
    });
  }

  void _batalSeleksi() {
    setState(() => _idTerpilih.clear());
  }

  @override
  Widget build(BuildContext context) {
    final providerWatch = context.watch<DokumentasiProvider>();
    final sedangMemuat = providerWatch.sedangMemuat;

    return Scaffold(
      appBar: _bangunAppBar(context, providerWatch),
      body: Consumer<DokumentasiProvider>(
        builder: (context, provider, child) {
          if (provider.kosong) return const EmptyState();
          final daftarTampil = _filterDanUrutkan(provider.daftarFoto);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  controller: _cariController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Cari foto berdasarkan judul...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _cariController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            tooltip: 'Hapus pencarian',
                            onPressed: () {
                              _cariController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    isDense: true,
                  ),
                ),
              ),
              Expanded(
                child: daftarTampil.isEmpty
                    ? Center(
                        child: Text(
                          'Tidak ada foto dengan judul "${_cariController.text.trim()}"',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.85,
                        ),
                        itemCount: daftarTampil.length,
                        itemBuilder: (context, indeks) {
                          final foto = daftarTampil[indeks];
                          return _itemGaleri(context, provider, foto);
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: _modeSeleksi
          ? null
          : FloatingActionButton(
              onPressed:
                  sedangMemuat ? null : () => _tampilkanPilihanSumber(context),
              tooltip: 'Tambah foto',
              child: sedangMemuat
                  ? const CircularProgressIndicator()
                  : const Icon(Icons.add_a_photo),
            ),
    );
  }

  PreferredSizeWidget _bangunAppBar(
    BuildContext context,
    DokumentasiProvider provider,
  ) {
    if (_modeSeleksi) {
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Batal seleksi',
          onPressed: _batalSeleksi,
        ),
        title: Text('${_idTerpilih.length} terpilih'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: [
          if (_idTerpilih.length == 1)
            IconButton(
              icon: const Icon(Icons.edit),
              tooltip: 'Ubah judul',
              onPressed: () {
                final id = _idTerpilih.first;
                final indeks =
                    provider.daftarFoto.indexWhere((f) => f.id == id);
                if (indeks != -1) {
                  final foto = provider.daftarFoto[indeks];
                  _batalSeleksi();
                  _tampilkanDialogUbahJudul(context, foto);
                }
              },
            ),
          IconButton(
            icon: const Icon(Icons.delete),
            tooltip: 'Hapus foto terpilih',
            onPressed: () => _hapusSemuaTerpilih(context),
          ),
        ],
      );
    }

    return AppBar(
      title: const Text('Dokumentasi Lapangan'),
      backgroundColor: Colors.deepPurple,
      foregroundColor: Colors.white,
      actions: [
        PopupMenuButton<UrutanGaleri>(
          icon: const Icon(Icons.sort),
          tooltip: 'Urutkan galeri',
          initialValue: _urutanAktif,
          onSelected: (pilihan) {
            setState(() => _urutanAktif = pilihan);
          },
          itemBuilder: (context) => [
            CheckedPopupMenuItem(
              value: UrutanGaleri.terbaru,
              checked: _urutanAktif == UrutanGaleri.terbaru,
              child: const Text('Terbaru'),
            ),
            CheckedPopupMenuItem(
              value: UrutanGaleri.terlama,
              checked: _urutanAktif == UrutanGaleri.terlama,
              child: const Text('Terlama'),
            ),
            CheckedPopupMenuItem(
              value: UrutanGaleri.judulAZ,
              checked: _urutanAktif == UrutanGaleri.judulAZ,
              child: const Text('Judul A–Z'),
            ),
            CheckedPopupMenuItem(
              value: UrutanGaleri.judulZA,
              checked: _urutanAktif == UrutanGaleri.judulZA,
              child: const Text('Judul Z–A'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _itemGaleri(
    BuildContext context,
    DokumentasiProvider provider,
    FotoDokumentasi foto,
  ) {
    final terpilih = _idTerpilih.contains(foto.id);

    final kartu = FotoCard(
      foto: foto,
      terpilih: terpilih,
      onTap: () {
        if (_modeSeleksi) {
          _toggleSeleksi(foto.id);
        } else {
          _bukaDetail(context, foto);
        }
      },
      onLongPress: () => _toggleSeleksi(foto.id),
      onMorePressed: _modeSeleksi
          ? null
          : () => _tampilkanOpsi(context, provider, foto),
    );

    if (_modeSeleksi) {
      return kartu;
    }

    return Dismissible(
      key: ValueKey(foto.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) => _konfirmasiHapus(context, foto),
      onDismissed: (_) {
        provider.hapusFoto(foto.id);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Foto "${foto.judul}" dihapus')));
      },
      child: kartu,
    );
  }

  void _bukaDetail(BuildContext context, FotoDokumentasi foto) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailFotoScreen(foto: foto, pathFoto: foto.pathFoto),
      ),
    );
  }

  Future<bool> _konfirmasiHapus(
    BuildContext context,
    FotoDokumentasi foto,
  ) async {
    final hasil = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Foto'),
        content: Text('Hapus foto "${foto.judul}" dari galeri?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return hasil ?? false;
  }

  Future<void> _hapusSemuaTerpilih(BuildContext context) async {
    final jumlah = _idTerpilih.length;
    final yakin = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Foto Terpilih'),
        content: Text('Hapus $jumlah foto terpilih dari galeri?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (yakin == true && context.mounted) {
      context.read<DokumentasiProvider>().hapusBanyak(Set<String>.from(_idTerpilih));
      setState(() => _idTerpilih.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$jumlah foto berhasil dihapus')),
      );
    }
  }

  void _tampilkanOpsi(
    BuildContext context,
    DokumentasiProvider provider,
    FotoDokumentasi foto,
  ) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.visibility),
              title: const Text('Lihat Detail'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _bukaDetail(context, foto);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Ubah Judul'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tampilkanDialogUbahJudul(context, foto);
              },
            ),
            ListTile(
              leading: const Icon(Icons.check_box_outlined),
              title: const Text('Pilih Foto'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _toggleSeleksi(foto.id);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('Hapus Foto'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                final yakin = await _konfirmasiHapus(context, foto);
                if (yakin) provider.hapusFoto(foto.id);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _tampilkanDialogUbahJudul(
    BuildContext context,
    FotoDokumentasi foto,
  ) async {
    final controller = TextEditingController(text: foto.judul);
    String? pesanError;

    final judulBaru = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Ubah Judul Foto'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Judul Foto',
              hintText: 'Masukkan judul baru',
              errorText: pesanError,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () {
                final teks = controller.text.trim();
                if (teks.isEmpty) {
                  setDialogState(() {
                    pesanError = 'Judul tidak boleh kosong';
                  });
                  return;
                }
                Navigator.of(dialogContext).pop(teks);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    controller.dispose();
    if (judulBaru != null && context.mounted) {
      context.read<DokumentasiProvider>().ubahJudul(foto.id, judulBaru);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Judul foto diubah menjadi "$judulBaru"')),
      );
    }
  }

  void _tampilkanPilihanSumber(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Ambil dari Kamera'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tambahFoto(context, dariKamera: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera),
              title: const Text('Pratinjau Kamera Langsung'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _bukaKameraLangsung(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Pilih dari Galeri'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tambahFoto(context, dariKamera: false);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _bukaKameraLangsung(BuildContext context) async {
    final status = await mintaIzinKamera();
    if (!context.mounted) return;
    if (status == StatusIzin.ditolak) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Izin kamera ditolak. Aktifkan izin untuk melanjutkan.'),
        ),
      );
      return;
    }
    if (status == StatusIzin.ditolakPermanen) {
      await _tampilkanDialogPengaturan(context);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const KameraPreviewScreen(),
      ),
    );
  }

  Future<void> _tambahFoto(
    BuildContext context, {
    required bool dariKamera,
  }) async {
    final status = dariKamera
        ? await mintaIzinKamera()
        : await mintaIzinGaleri();
    if (!context.mounted) return;
    if (status == StatusIzin.ditolak) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Izin ditolak. Aktifkan izin untuk melanjutkan.'),
        ),
      );
      return;
    }
    if (status == StatusIzin.ditolakPermanen) {
      await _tampilkanDialogPengaturan(context);
      return;
    }
    final provider = context.read<DokumentasiProvider>();
    if (dariKamera) {
      await provider.tambahDariKamera();
    } else {
      await provider.tambahDariGaleri();
    }
  }

  Future<void> _tampilkanDialogPengaturan(BuildContext context) async {
    final buka = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Izin Diperlukan'),
        content: const Text(
          'Izin kamera/galeri ditolak permanen. '
          'Aktifkan izin melalui Pengaturan aplikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Nanti'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Buka Pengaturan'),
          ),
        ],
      ),
    );
    if (buka ?? false) await bukaPengaturanAplikasi();
  }
}
