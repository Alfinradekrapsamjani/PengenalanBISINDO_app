import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:tflite_v2/tflite_v2.dart';
import 'package:image_picker/image_picker.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  CameraController? controller;
  String result = "Hasil akan muncul di sini";
  String confidence = "Akurasi: 0%";
  File? _image;
  bool isCameraMode = true;

  // Variabel untuk fitur hitung mundur
  int countdownSeconds = 0;
  Timer? countdownTimer;
  bool isCountingDown = false;

  @override
  void initState() {
    super.initState();
    setupCamera();
    loadModel();
  }

  // 1. Memuat Model AI 
  Future<void> loadModel() async {
    try {
      await Tflite.loadModel(
        model: "assets/model_bisindo_fix.tflite",
        labels: "assets/labels.txt",
        numThreads: 1,
        isAsset: true,
        useGpuDelegate: false,
      );
    } catch (e) {
      debugPrint("Gagal memuat model: $e");
    }
  }

  // 2. Setup Kamera Depan (Selfie) dengan Optimasi Lock Focus/Exposure
  Future<void> setupCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;

      CameraDescription? frontCamera;
      for (var camera in cameras) {
        if (camera.lensDirection == CameraLensDirection.front) {
          frontCamera = camera;
          break;
        }
      }

      frontCamera ??= cameras.first;

      controller = CameraController(
        frontCamera, 
        ResolutionPreset.medium,
        enableAudio: false,
      );
      
      await controller!.initialize();
      
      if (controller != null && controller!.value.isInitialized) {
        try {
          await controller!.setExposureMode(ExposureMode.locked);
          await controller!.setFocusMode(FocusMode.locked);
        } catch (e) {
          debugPrint("Fitur lock exposure/focus tidak didukung: $e");
        }
      }

      if (!mounted) return;
      setState(() {});
    } catch (e) {
      debugPrint("Error inisialisasi kamera: $e");
    }
  }

  // 3. Fungsi Memulai Hitung Mundur 3 Detik & Ambil Foto Otomatis + Flash
  void startCountdown() {
    if (controller == null || !controller!.value.isInitialized || isCountingDown) return;

    setState(() {
      countdownSeconds = 3;
      isCountingDown = true;
    });

    countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (countdownSeconds > 1) {
        setState(() {
          countdownSeconds--;
        });
      } else {
        // Hitung mundur selesai, hentikan timer
        timer.cancel();
        setState(() {
          isCountingDown = false;
          result = "Menganalisis...";
        });

        // Proses pengambilan gambar dengan Flash
        try {
          // 1. Nyalakan flash (Torch Mode) sesaat sebelum jepret
          await controller!.setFlashMode(FlashMode.torch);
          await Future.delayed(const Duration(milliseconds: 300));

          // 2. Ambil Foto
          final image = await controller!.takePicture();

          // 3. Matikan flash kembali setelah sukses
          await controller!.setFlashMode(FlashMode.off);

          setState(() {
            _image = File(image.path);
            isCameraMode = false;
          });
          
          runModelOnImage(image.path);
        } catch (e) {
          debugPrint("Gagal mengambil foto saat countdown: $e");
          try {
            await controller!.setFlashMode(FlashMode.off);
          } catch (_) {}
          setState(() {
            isCountingDown = false;
            result = "Gagal Mengambil Gambar";
          });
        }
      }
    });
  }

  // 4. Proses Deteksi AI
  Future<void> runModelOnImage(String path) async {
    try {
      var recognitions = await Tflite.runModelOnImage(
        path: path,
        imageMean: 0.0,
        imageStd: 255.0,
        numResults: 1,
        threshold: 0.1,
        asynch: true,
      );

      if (recognitions != null && recognitions.isNotEmpty) {
        setState(() {
          result = "Huruf: ${recognitions[0]['label']}";
          confidence = "Akurasi: ${(recognitions[0]['confidence'] * 100).toStringAsFixed(1)}%";
        });
      } else {
        setState(() {
          result = "Tidak Dikenali";
          confidence = "Akurasi Rendah";
        });
      }
    } catch (e) {
      debugPrint("Error saat deteksi: $e");
    }
  }

  // 5. Pilih dari Galeri
  Future<void> pickGalleryImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null) {
      setState(() {
        _image = File(pickedFile.path);
        isCameraMode = false;
        result = "Menganalisis...";
      });
      runModelOnImage(pickedFile.path);
    }
  }

  @override
  void dispose() {
    countdownTimer?.cancel();
    controller?.dispose();
    Tflite.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Scan BISINDO"),
        backgroundColor: const Color(0xFF7B61FF),
      ),
      body: Column(
        children: [
          // BOX ATAS: KAMERA ATAU FOTO + OVERLAY COUNTDOWN
          Expanded(
            flex: 3,
            child: Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                color: Colors.black,
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  isCameraMode
                      ? (controller != null && controller!.value.isInitialized)
                          ? CameraPreview(controller!)
                          : const Center(child: CircularProgressIndicator(color: Colors.white))
                      : (_image != null)
                          ? Image.file(_image!, fit: BoxFit.cover, width: double.infinity)
                          : const Center(child: Text("Tidak ada gambar", style: TextStyle(color: Colors.white))),
                  
                  // Tampilan Angka Hitung Mundur (Overlay)
                  if (isCameraMode && isCountingDown)
                    Container(
                      color: Colors.black38,
                      alignment: Alignment.center,
                      child: Text(
                        "$countdownSeconds",
                        style: const TextStyle(
                          fontSize: 120,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // BOX TENGAH: TOMBOL-TOMBOL
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: isCountingDown 
                        ? null // Kunci tombol jika sedang menghitung mundur
                        : isCameraMode
                            ? startCountdown // Panggil fungsi hitung mundur
                            : () {
                                setState(() {
                                  isCameraMode = true;
                                  result = "Hasil akan muncul di sini";
                                  confidence = "Akurasi: 0%";
                                });
                              },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF957DAD),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                    ),
                    child: Text(
                      isCameraMode 
                          ? (isCountingDown ? "MENGHITUNG MUNDUR..." : "AMBIL FOTO (3s)") 
                          : "ULANGI KAMERA",
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: isCountingDown ? null : pickGalleryImage,
                  icon: const Icon(Icons.photo_library, color: Colors.deepPurple),
                  label: const Text("PILIH DARI GALERI", style: TextStyle(color: Colors.deepPurple)),
                ),
              ],
            ),
          ),

          // BOX BAWAH: HASIL AKURASI
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              boxShadow: const [
                BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))
              ],
            ),
            child: Column(
              children: [
                Text(
                  result,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  confidence,
                  style: const TextStyle(fontSize: 16, color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}