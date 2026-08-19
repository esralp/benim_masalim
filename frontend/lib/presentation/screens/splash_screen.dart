import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gif/gif.dart';
import '../screens/loading_animation_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late GifController _gifController;
  int yas = 5;
  String seciliCinsiyet = 'Erkek';
  final TextEditingController _isimController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _gifController = GifController(vsync: this);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _gifController.dispose();
    _isimController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      Navigator.of(context).push(PageRouteBuilder(
        pageBuilder: (context, a1, a2) => LoadingAnimationScreen(
          name: _isimController.text.trim(),
          age: yas,
          gender: seciliCinsiyet.toLowerCase(),
        ),
        transitionsBuilder: (context, anim, a2, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 600),
      ));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Lütfen tüm bilgileri doldurun 🌟'),
        backgroundColor: const Color(0xFF7C4DFF),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      // 1. Tam ekran yumuşak sarı degrade arka plan (Loading ekranı ile aynı)
      body: Container(
        height: size.height,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFFFFF3E0), 
              Color(0xFFFFCC80)
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0.0, 0.6],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: SizedBox(
              height: size.height - topPadding, // Klavye açılsa bile içerik boyutu sabit kalır, böylece ayı küçülmez
              child: Column(
                children: [
                  // 2. AYICIK KISMI (Ekrana göre esner)
                  Expanded(
                    flex: 30, // Ayıyı biraz yukarı çekmek için flex'i düşürdük (30)
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Gif(
                        image: const AssetImage('assets/images/waving_bear.gif'),
                        controller: _gifController,
                        fps: 24,
                        autostart: Autostart.loop,
                        onFetchCompleted: () => _gifController.repeat(),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),

                  // 3. ALT FORM KARTI
                  Expanded(
                    flex: 70, // Kart için oran (70)
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEFCF3), // Çok uçuk, masalsı krem rengi
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(40),
                          topRight: Radius.circular(40),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.brown.withOpacity(0.12),
                            blurRadius: 25,
                            spreadRadius: 2,
                            offset: const Offset(0, -5), // Yukarı doğru 3D gölge
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Padding( // İçerideki SingleChildScrollView kaldırıldı, dışarıda var
                          padding: const EdgeInsets.symmetric(horizontal: 26.0, vertical: 24.0),
                          child: Column(
                            children: [
                              // BAŞLIK
                              const Text(
                                "✨ Macera Başlasın! ✨",
                                style: TextStyle(fontFamily: 'Fredoka', fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF4A3728)),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                "Kahramanımızı tanıyalım",
                                style: TextStyle(fontFamily: 'Fredoka', fontSize: 14, color: Color(0xFF9E8D81)),
                              ),
                              const SizedBox(height: 20),

                              // İSİM İNPUTU
                              _baslikliKutu("🌟 Kahraman'ın adı ne?", 
                                TextFormField(
                                  controller: _isimController,
                                  textCapitalization: TextCapitalization.words,
                                  style: const TextStyle(fontFamily: 'Fredoka', fontWeight: FontWeight.bold, color: Color(0xFF4A3728)),
                                  decoration: InputDecoration(
                                    hintText: "Kahramanın adı...",
                                    hintStyle: TextStyle(fontFamily: 'Fredoka', color: Colors.grey.shade400), // Daha silik ve gri
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                                  ),
                                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Bir isim yaz!' : null,
                                )
                              ),
                              const SizedBox(height: 16),

                              // YAŞ SEÇİCİ
                              _baslikliKutu("🎂 Kaç yaşında?", 
                                Row(
                                  children: [
                                    Expanded(
                                      child: IconButton(
                                        icon: const Icon(Icons.remove, color: Color(0xFF6D4C41), size: 28), // Düz eksi ikonu
                                        onPressed: () => setState(() { if (yas > 1) yas--; }),
                                      ),
                                    ),
                                    Container(width: 1, height: 24, color: Colors.orange.withOpacity(0.2)), // Dikey ince çizgi
                                    Expanded(
                                      flex: 2,
                                      child: Center(
                                        child: Text(
                                          "$yas",
                                          style: const TextStyle(fontFamily: 'Fredoka', fontSize: 28, fontWeight: FontWeight.w900, color: Color(0xFFD4AF37)), // Altın sarısı ve kalın
                                        ),
                                      ),
                                    ),
                                    Container(width: 1, height: 24, color: Colors.orange.withOpacity(0.2)), // Dikey ince çizgi
                                    Expanded(
                                      child: IconButton(
                                        icon: const Icon(Icons.add, color: Color(0xFF6D4C41), size: 28), // Düz artı ikonu
                                        onPressed: () => setState(() => yas++),
                                      ),
                                    ),
                                  ],
                                )
                              ),
                              const SizedBox(height: 16),

                              // CİNSİYET SEÇİMİ
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  "🦋 Kız mı, Erkek mi?", 
                                  style: TextStyle(
                                    fontFamily: 'Fredoka',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600, 
                                    color: Color(0xFF4A3728)
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(child: _cinsiyetKarti('Kız', '👧', seciliCinsiyet == 'Kız')),
                                  const SizedBox(width: 15),
                                  Expanded(child: _cinsiyetKarti('Erkek', '👦', seciliCinsiyet == 'Erkek')),
                                ],
                              ),
                              
                              const SizedBox(height: 32), // Spacer kaldırıldı, buton daha yukarı çekildi

                              // BAŞLAT BUTONU
                              Container(
                                width: double.infinity,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFE0B1), // Kullanıcının istediği buton rengi
                                  borderRadius: BorderRadius.circular(30),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.orange.withOpacity(0.4),
                                      blurRadius: 15,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: _submit,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                                  ),
                                  child: const Text(
                                    "Masalımı Başlat",
                                    style: TextStyle(
                                      fontFamily: 'Fredoka',
                                      fontSize: 20,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.5,
                                      color: Color(0xFF4A3728)
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20), // Altından normal bir boşluk bırakarak yukarı ittik
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- ÖZEL WIDGET TASARIMLARI ---

  Widget _baslikliKutu(String baslik, Widget icerik) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          baslik, 
          style: const TextStyle(
            fontFamily: 'Fredoka',
            fontSize: 16,
            fontWeight: FontWeight.w600, 
            color: Color(0xFF4A3728)
          )
        ),
        const SizedBox(height: 10),
        Container(
          height: 58,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.orange.withOpacity(0.3), width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.orange.withOpacity(0.06),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Center(child: icerik),
        ),
      ],
    );
  }

  Widget _cinsiyetKarti(String baslik, String emoji, bool isSelected) {
    return GestureDetector(
      onTap: () => setState(() => seciliCinsiyet = baslik),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(vertical: 10), // Boyutu azaltmak için padding düşürüldü (14 -> 10)
        decoration: BoxDecoration(
          color: isSelected ? Colors.orange.withOpacity(0.12) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? Colors.orange : Colors.orange.withOpacity(0.2),
            width: isSelected ? 2.5 : 1.5,
          ),
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 28)), // Emoji boyutu küçültüldü (32 -> 28)
            const SizedBox(height: 4),
            Text(
              baslik,
              style: TextStyle(
                fontFamily: 'Fredoka', // Font uygulandı
                fontWeight: FontWeight.bold,
                color: isSelected ? Colors.orange.shade800 : Colors.grey.shade500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
