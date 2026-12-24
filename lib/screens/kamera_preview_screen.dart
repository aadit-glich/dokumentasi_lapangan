import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/izin_perangkat.dart';

/// Layar pratinjau kamera langsung (live preview) menggunakan package camera.
class KameraPreviewScreen extends StatefulWidget {
  const KameraPreviewScreen({super.key});

  @override
  State<KameraPreviewScreen> createState() => _KameraPreviewScreenState();
}

class _KameraPreviewScreenState extends State<KameraPreviewScreen> {
  CameraController? _controller;
  bool _siap = false;
  bool _sedangMengambil = false;
  bool _izinDitolakPermanen = false;
  String? _pesanError;

  @override
  void initState() {
    super.initState();
    _inisialisasiKamera();
  }

  Future<void> _inisialisasiKamera() async {
    setState(() {
      _siap = false;
      _pesanError = null;
      _izinDitolakPermanen = false;
    });

    final statusIzin = await mintaIzinKamera();
    if (!mounted) return;

    if (statusIzin == StatusIzin.ditolak) {
      setState(() {
        _pesanError =
            'Izin kamera ditolak. Berikan izin kamera untuk menggunakan pratinjau langsung.';
      });
      return;
    }

    if (statusIzin == StatusIzin.ditolakPermanen) {
      setState(() {
        _izinDitolakPermanen = true;
        _pesanError =
            'Izin kamera ditolak permanen. Aktifkan izin melalui Pengaturan aplikasi.';
      });
      return;
    }

    try {
      final daftarKamera = await availableCameras();
      if (!mounted) return;

      if (daftarKamera.isEmpty) {
        setState(() {
          _pesanError = 'Kamera tidak ditemukan pada perangkat ini.';
        });
        return;
      }

      final kameraBelakang = daftarKamera.firstWhere(
        (kamera) => kamera.lensDirection == CameraLensDirection.back,
        orElse: () => daftarKamera.first,
      );

      final controller = CameraController(
        kameraBelakang,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      _controller = controller;
      await controller.initialize();
      if (!mounted) return;

      setState(() => _siap = true);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _pesanError =
            'Gagal mengakses kamera (${e.code}): ${e.description ?? 'Periksa izin kamera.'}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pesanError = 'Terjadi kesalahan saat membuka kamera: $e';
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _ambilFoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _sedangMengambil) {
      return;
    }

    setState(() => _sedangMengambil = true);
    try {
      final XFile hasil = await controller.takePicture();
      if (!mounted) return;
      context.read<DokumentasiProvider>().tambahFoto(
        FotoDokumentasi.dariPath(hasil.path),
      );
      Navigator.of(context).pop();
    } on CameraException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil foto: ${e.description ?? e.code}'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _sedangMengambil = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pratinjau Kamera Langsung'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: _bangunBody(),
      floatingActionButton: _siap
          ? FloatingActionButton.large(
              onPressed: _sedangMengambil ? null : _ambilFoto,
              tooltip: 'Ambil foto',
              child: _sedangMengambil
                  ? const CircularProgressIndicator()
                  : const Icon(Icons.camera),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _bangunBody() {
    if (_pesanError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.no_photography_outlined, size: 64),
              const SizedBox(height: 16),
              Text(
                _pesanError!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              if (_izinDitolakPermanen)
                ElevatedButton(
                  onPressed: bukaPengaturanAplikasi,
                  child: const Text('Buka Pengaturan'),
                )
              else
                ElevatedButton(
                  onPressed: _inisialisasiKamera,
                  child: const Text('Coba Lagi'),
                ),
            ],
          ),
        ),
      );
    }

    if (!_siap || _controller == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return Center(child: CameraPreview(_controller!));
  }
}
