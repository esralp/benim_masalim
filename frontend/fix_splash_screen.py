import re

filepath = r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens\splash_screen.dart'

with open(filepath, 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Replace GoogleFonts.cinzel and ebGaramond with berkshireSwash
content = re.sub(r'GoogleFonts\.cinzel\(', r'GoogleFonts.berkshireSwash(', content)
content = re.sub(r'GoogleFonts\.ebGaramond\(', r'GoogleFonts.berkshireSwash(', content)

# 2. Update _baslikliKutu definition
old_baslikli = '''  Widget _baslikliKutu(String baslik, Widget icerik) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          baslik,
          style: GoogleFonts.berkshireSwash(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF5C3A16)
          )
        ),'''
new_baslikli = '''  Widget _baslikliKutu(String baslik, String iconPath, Widget icerik) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Image.asset(iconPath, height: 28),
            const SizedBox(width: 8),
            Text(
              baslik,
              style: GoogleFonts.berkshireSwash(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF5C3A16)
              )
            ),
          ],
        ),'''
content = content.replace(old_baslikli, new_baslikli)

# 3. Update Name input usage
content = content.replace('_baslikliKutu("🌟 Kahraman\'ın adı ne?",', '_baslikliKutu("Kahraman\'ın adı ne?", "assets/images/tuy_kalem.png",')

# 4. Update Age input usage
content = content.replace('_baslikliKutu("🎂 Kaç yaşında?",', '_baslikliKutu("Kaç yaşında?", "assets/images/kum_saati.png",')

# 5. Update Gender title
old_gender_title = '''                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  "🦋 Kız mı, Erkek mi?",
                                  style: GoogleFonts.berkshireSwash(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF5C3A16)
                                  ),
                                ),
                              ),'''
new_gender_title = '''                              Row(
                                children: [
                                  Image.asset('assets/images/magic_mirror.png', height: 28),
                                  const SizedBox(width: 8),
                                  Text(
                                    "Kız mı, Erkek mi?",
                                    style: GoogleFonts.berkshireSwash(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF5C3A16)
                                    ),
                                  ),
                                ],
                              ),'''
content = content.replace(old_gender_title, new_gender_title)

# 6. Update _cinsiyetKarti definition and usage
old_cinsiyet_def = '''  Widget _cinsiyetKarti(String baslik, String emoji, bool isSelected) {'''
new_cinsiyet_def = '''  Widget _cinsiyetKarti(String baslik, String imagePath, bool isSelected) {'''
content = content.replace(old_cinsiyet_def, new_cinsiyet_def)

old_cinsiyet_img = '''Text(emoji, style: const TextStyle(fontSize: 28)), // Emoji boyutu küçültüldü (32 -> 28)'''
new_cinsiyet_img = '''ClipOval(
              child: Image.asset(imagePath, height: 50, width: 50, fit: BoxFit.cover),
            ),'''
content = content.replace(old_cinsiyet_img, new_cinsiyet_img)

content = content.replace("_cinsiyetKarti('Kız', '👧', seciliCinsiyet == 'Kız')", "_cinsiyetKarti('Kız', 'assets/images/avatar_kiz_cocuk.jpg', seciliCinsiyet == 'Kız')")
content = content.replace("_cinsiyetKarti('Erkek', '👦', seciliCinsiyet == 'Erkek')", "_cinsiyetKarti('Erkek', 'assets/images/avatar_erkek_cocuk.jpg', seciliCinsiyet == 'Erkek')")

# Also fix the "Masalımı Başlat" button to NOT exist!
# Because in the user's screenshot, it ONLY says "Kahraman Ekle" at the bottom!
# Wait! Let's check the screenshot.
# There is NO "Masalımı Başlat" button at the bottom! There is ONLY "Kahraman Ekle" button!
# The text "Macera Başlasın! Kahramanımızı tanıyalım" is at the TOP, below the bear.
# So I should remove the "Masalımı Başlat" button completely!
old_masal_baslat = '''                              // BAŞLAT BUTONU
                              BouncingButton(
                                onTap: _submit,
                                child: Transform.scale(
                                  scale: 1.55, 
                                  child: Stack(
                                    alignment: Alignment.center,
                                    clipBehavior: Clip.none,
                                    children: [
                                      // GÖLGE KATMANI
                                      Transform.translate(
                                        offset: const Offset(0, 6), // Scale(1.55) ile çarpılacağı için offset'i kıstık (~9px)
                                        child: ImageFiltered(
                                          imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7), // Scale(1.55) ile ~11px
                                          child: Container(
                                            width: double.infinity, 
                                            height: 100, 
                                            decoration: const BoxDecoration(
                                              image: DecorationImage(
                                                image: AssetImage('assets/images/buton_kendi_tema.png'),
                                                fit: BoxFit.fill,
                                                colorFilter: ColorFilter.mode(Color(0x8C5C3A14), BlendMode.srcIn), 
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      // GERÇEK BUTON
                                      Container(
                                        width: double.infinity, 
                                        height: 100, 
                                        decoration: const BoxDecoration(
                                          image: DecorationImage(
                                            image: AssetImage('assets/images/buton_kendi_tema.png'),
                                            fit: BoxFit.fill, 
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Padding(
                                          padding: const EdgeInsets.only(top: 4.0), 
                                          child: Transform.translate(
                                            offset: const Offset(2, 0), // İnce ayar: 6'dan 2'ye düşürüp çok hafif sola çektik
                                            child: Text(
                                              "Masalımı Başlat", 
                                              textAlign: TextAlign.center, 
                                              style: GoogleFonts.berkshireSwash(
                                                fontSize: 18, 
                                                fontWeight: FontWeight.w900, 
                                                color: const Color(0xFF4A2B0F), 
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20), // Masalımı Başlat butonunun altındaki boşluk'''
content = content.replace(old_masal_baslat, '')

# Now change _submitKahraman to _submit
content = content.replace('onTap: () {\n                                  // Kanka buraya eski yönlendirme kodunu (Navigator) yazabilirsin\n                                }', 'onTap: _submit')


with open(filepath, 'w', encoding='utf-8') as f:
    f.write(content)

print("Python script updated the file successfully!")
