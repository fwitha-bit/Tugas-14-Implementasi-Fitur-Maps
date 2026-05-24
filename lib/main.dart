import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Aplikasi());
}

class Aplikasi extends StatelessWidget {
  const Aplikasi({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tugas LMS - Maps',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7D32),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: 'Segoe UI',
      ),
      themeMode: ThemeMode.light,
      home: const HalamanPeta(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HalamanPeta extends StatefulWidget {
  const HalamanPeta({super.key});

  @override
  State<HalamanPeta> createState() => _HalamanPetaState();
}

class _HalamanPetaState extends State<HalamanPeta>
    with TickerProviderStateMixin {
  final MapController _kontrolerPeta = MapController();

  static const _lokasiTelkomUniversity = LatLng(-7.3153, 112.7262);
  static const _lokasiTuguPahlawan = LatLng(-7.2458, 112.7378);

  bool _sedangDiWisata = false;
  bool _sedangMemuatRute = false;
  late List<Marker> _daftarMarker;

  List<LatLng> _titikRute = [];
  String _jarakTeks = '';
  String _waktuTeks = '';

  @override
  void initState() {
    super.initState();
    _daftarMarker = [
      _buatMarker(
        posisi: _lokasiTelkomUniversity,
        label: 'Telkom University Surabaya',
        warna: const Color(0xFFD32F2F),
      ),
    ];
  }

  Marker _buatMarker({
    required LatLng posisi,
    required String label,
    required Color warna,
  }) {
    return Marker(
      point: posisi,
      width: 180,
      height: 80,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: warna,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: warna.withOpacity(0.4),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          Icon(Icons.location_on, color: warna, size: 36),
        ],
      ),
    );
  }

  Future<void> _ambilRute(LatLng asal, LatLng tujuan) async {
    setState(() => _sedangMemuatRute = true);

    try {
      final url = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${asal.longitude},${asal.latitude};'
        '${tujuan.longitude},${tujuan.latitude}'
        '?overview=full&geometries=geojson',
      );

      final respon = await http.get(url);

      if (respon.statusCode == 200) {
        final data = jsonDecode(respon.body);

        if (data['routes'] == null || (data['routes'] as List).isEmpty) {
          debugPrint('No routes found');
          return;
        }

        final rute = data['routes'][0];

        final koordinat = rute['geometry']['coordinates'] as List;
        final titik = koordinat
            .map<LatLng>((k) => LatLng(k[1].toDouble(), k[0].toDouble()))
            .toList();

        final jarakMeter = rute['distance'].toDouble();
        final waktuDetik = rute['duration'].toDouble();

        setState(() {
          _titikRute = titik;
          _jarakTeks = _formatJarak(jarakMeter);
          _waktuTeks = _formatWaktu(waktuDetik);
        });
      }
    } catch (e) {
      debugPrint('Gagal mengambil rute: $e');
    } finally {
      setState(() => _sedangMemuatRute = false);
    }
  }

  String _formatJarak(double meter) {
    if (meter >= 1000) {
      return '${(meter / 1000).toStringAsFixed(1)} km';
    }
    return '${meter.toInt()} m';
  }

  String _formatWaktu(double detik) {
    final menit = (detik / 60).round();
    if (menit >= 60) {
      final jam = menit ~/ 60;
      final sisaMenit = menit % 60;
      return '$jam jam $sisaMenit mnt';
    }
    return '$menit mnt';
  }

  void _pindahKeLokasi(LatLng tujuan, double zoomTujuan) {
    final posisiAwal = _kontrolerPeta.camera.center;
    final zoomAwal = _kontrolerPeta.camera.zoom;

    final kontrolerAnimasi = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    final animasi = CurvedAnimation(
      parent: kontrolerAnimasi,
      curve: Curves.easeInOut,
    );

    kontrolerAnimasi.addListener(() {
      final lat =
          posisiAwal.latitude +
          (tujuan.latitude - posisiAwal.latitude) * animasi.value;
      final lng =
          posisiAwal.longitude +
          (tujuan.longitude - posisiAwal.longitude) * animasi.value;
      final zoom = zoomAwal + (zoomTujuan - zoomAwal) * animasi.value;

      _kontrolerPeta.move(LatLng(lat, lng), zoom);
    });

    kontrolerAnimasi.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        kontrolerAnimasi.dispose();
      }
    });

    kontrolerAnimasi.forward();
  }

  void _tampilkanSemuaLokasi() {
    final bounds = LatLngBounds.fromPoints([
      _lokasiTelkomUniversity,
      _lokasiTuguPahlawan,
    ]);

    Future.delayed(const Duration(milliseconds: 100), () {
      _kontrolerPeta.fitCamera(
        CameraFit.inside(bounds: bounds, padding: const EdgeInsets.all(60)),
      );
    });
  }

  void _toggleLokasi() async {
    _sedangDiWisata = !_sedangDiWisata;

    if (_sedangDiWisata) {
      setState(() {
        _daftarMarker = [
          _buatMarker(
            posisi: _lokasiTelkomUniversity,
            label: 'Telkom University Surabaya',
            warna: const Color(0xFFD32F2F),
          ),
          _buatMarker(
            posisi: _lokasiTuguPahlawan,
            label: 'Tugu Pahlawan',
            warna: const Color(0xFF1565C0),
          ),
        ];
      });

      await _ambilRute(_lokasiTelkomUniversity, _lokasiTuguPahlawan);
      _tampilkanSemuaLokasi();
    } else {
      setState(() {
        _daftarMarker = [
          _buatMarker(
            posisi: _lokasiTelkomUniversity,
            label: 'Telkom University Surabaya',
            warna: const Color(0xFFD32F2F),
          ),
        ];
        _titikRute = [];
        _jarakTeks = '';
        _waktuTeks = '';
      });
      _pindahKeLokasi(_lokasiTelkomUniversity, 15.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Peta Lokasi',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        backgroundColor: tema.surface,
        surfaceTintColor: Colors.transparent,
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _kontrolerPeta,
            options: MapOptions(
              initialCenter: _lokasiTelkomUniversity,
              initialZoom: 15.0,
              minZoom: 4.0,
              maxZoom: 18.0,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.tugaslms',
              ),

              if (_titikRute.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _titikRute,
                      strokeWidth: 5.0,
                      color: const Color(0xFF1565C0),
                    ),
                  ],
                ),

              MarkerLayer(markers: _daftarMarker),
            ],
          ),

          Positioned(
            bottom: 24,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: tema.surface.withOpacity(0.95),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _sedangDiWisata
                              ? const Color(0xFF1565C0).withOpacity(0.1)
                              : const Color(0xFFD32F2F).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _sedangDiWisata
                              ? Icons.directions_rounded
                              : Icons.school_rounded,
                          color: _sedangDiWisata
                              ? const Color(0xFF1565C0)
                              : const Color(0xFFD32F2F),
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _sedangDiWisata
                                  ? 'Rute ke Tugu Pahlawan'
                                  : 'Telkom University Surabaya',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: tema.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _sedangDiWisata
                                  ? 'Dari Telkom University Surabaya'
                                  : '7.3153° S, 112.7262° E',
                              style: TextStyle(
                                fontSize: 12,
                                color: tema.onSurface.withOpacity(0.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  if (_sedangDiWisata && _jarakTeks.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1565C0).withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _InfoRute(
                            ikon: Icons.straighten_rounded,
                            label: 'Jarak',
                            nilai: _jarakTeks,
                          ),
                          Container(
                            height: 28,
                            width: 1,
                            color: tema.onSurface.withOpacity(0.1),
                          ),
                          _InfoRute(
                            ikon: Icons.access_time_rounded,
                            label: 'Estimasi',
                            nilai: _waktuTeks,
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (_sedangMemuatRute) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _sedangMemuatRute ? null : _toggleLokasi,
        backgroundColor: _sedangDiWisata
            ? const Color(0xFFD32F2F)
            : const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        icon: Icon(
          _sedangDiWisata ? Icons.school_rounded : Icons.directions_rounded,
        ),
        label: Text(
          _sedangDiWisata ? 'Ke Kampus' : 'Rute ke Wisata',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}

class _InfoRute extends StatelessWidget {
  final IconData ikon;
  final String label;
  final String nilai;

  const _InfoRute({
    required this.ikon,
    required this.label,
    required this.nilai,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(ikon, size: 18, color: const Color(0xFF1565C0)),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: tema.onSurface.withOpacity(0.5),
              ),
            ),
            Text(
              nilai,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: tema.onSurface,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
