# Fredoka yazı tipine Türkçe harfler

Google Fonts'taki Fredoka'da **ş Ş ğ Ğ İ** yok. Eksik harf, Flutter'da "s" ile ayrı bir çengel olarak
kaymış çizilir ("Hos¸geldin"). `assets/fonts/Fredoka-SemiBold.ttf` ve `Fredoka-Bold.ttf` bu yüzden
yazı tipinin kendi parçalarından (s + çengel, g + kısa işareti, I + nokta) üretilmiş harfleri içerir.
Konumlar yazı tipinin kendi verisinden alınır (ç, ö gibi harflerde tasarımcının kullandığı çapalar).
Harf genişlikleri ve satır ölçüleri değişmez. Lisans OFL; Fredoka'nın ayrılmış adı yoktur.

Yazı tipi yeniden indirilirse (`pip install fonttools`, Python 3.11+):

```
curl -L -o Fredoka-var.ttf "https://github.com/google/fonts/raw/main/ofl/fredoka/Fredoka%5Bwdth%2Cwght%5D.ttf"
mkdir out
python make_static.py Fredoka-var.ttf out
python add_turkish.py out/Fredoka-SemiBold.ttf ../../assets/fonts/Fredoka-SemiBold.ttf
python add_turkish.py out/Fredoka-Bold.ttf ../../assets/fonts/Fredoka-Bold.ttf
```

`test/fonts_turkish_test.dart` gömülü yazı tiplerinde bütün Türkçe harflerin olduğunu denetler.
