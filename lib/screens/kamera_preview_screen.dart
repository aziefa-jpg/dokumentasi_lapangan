import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/izin_perangkat.dart';

class KameraPreviewScreen extends StatefulWidget {
  const KameraPreviewScreen({super.key});

  @override
  State<KameraPreviewScreen> createState() => _KameraPreviewScreenState();
}

class _KameraPreviewScreenState extends State<KameraPreviewScreen> {
  CameraController? _controller;
  bool _sedangInisialisasi = true;
  bool _sedangMemotret = false;
  String? _pesanError;
  bool _ditolakPermanen = false;

  @override
  void initState() {
    super.initState();
    _siapkanKamera();
  }

  Future<void> _siapkanKamera() async {
    setState(() {
      _sedangInisialisasi = true;
      _pesanError = null;
      _ditolakPermanen = false;
    });

    final statusIzin = await mintaIzinKamera();
    if (!mounted) return;

    if (statusIzin == StatusIzin.ditolak) {
      setState(() {
        _sedangInisialisasi = false;
        _pesanError =
            'Izin kamera ditolak. Berikan izin untuk menggunakan pratinjau langsung.';
      });
      return;
    }

    if (statusIzin == StatusIzin.ditolakPermanen) {
      setState(() {
        _sedangInisialisasi = false;
        _ditolakPermanen = true;
        _pesanError =
            'Izin kamera ditolak permanen. Aktifkan melalui Pengaturan aplikasi.';
      });
      return;
    }

    try {
      final daftarKamera = await availableCameras();
      if (daftarKamera.isEmpty) {
        setState(() {
          _sedangInisialisasi = false;
          _pesanError = 'Tidak ada kamera yang terdeteksi pada perangkat ini.';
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

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _sedangInisialisasi = false;
      });
    } catch (e) {
      setState(() {
        _sedangInisialisasi = false;
        _pesanError = 'Gagal memuat kamera: $e';
      });
    }
  }

  Future<void> _ambilFoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _sedangMemotret) {
      return;
    }

    setState(() => _sedangMemotret = true);
    try {
      final XFile hasil = await controller.takePicture();
      if (!mounted) return;

      final fotoBaru = FotoDokumentasi.dariPath(hasil.path);
      context.read<DokumentasiProvider>().tambahFoto(fotoBaru);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto berhasil ditambahkan ke galeri.')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengambil foto: $e')),
      );
    } finally {
      if (mounted) setState(() => _sedangMemotret = false);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pratinjau Kamera'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      backgroundColor: Colors.black,
      body: _bangunKonten(),
    );
  }

  Widget _bangunKonten() {
    if (_sedangInisialisasi) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_pesanError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography, color: Colors.white70, size: 64),
              const SizedBox(height: 16),
              Text(
                _pesanError!,
                style: const TextStyle(color: Colors.white),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed:
                    _ditolakPermanen ? bukaPengaturanAplikasi : _siapkanKamera,
                child:
                    Text(_ditolakPermanen ? 'Buka Pengaturan' : 'Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final controller = _controller!;
    return Stack(
      fit: StackFit.expand,
      children: [
        Center(child: CameraPreview(controller)),
        Positioned(
          bottom: 32,
          left: 0,
          right: 0,
          child: Center(
            child: FloatingActionButton.large(
              onPressed: _sedangMemotret ? null : _ambilFoto,
              backgroundColor: Colors.white,
              foregroundColor: Colors.deepPurple,
              child: _sedangMemotret
                  ? const CircularProgressIndicator()
                  : const Icon(Icons.camera_alt, size: 36),
            ),
          ),
        ),
      ],
    );
  }
}