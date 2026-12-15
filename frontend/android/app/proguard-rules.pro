# R8 (release derlemesinde kod küçültme) için ek kurallar.
#
# NEDEN: Firebase, parçalarını (App Check, Installations, Auth...) açılışta "ComponentRegistrar"
# sınıfları üzerinden YANSIMAYLA (reflection) oluşturur. R8 bu sınıfların boş kurucusunu (<init>)
# kullanılmıyor sanıp silince açılışta şu hata çıkar ve App Check jetonu HİÇ üretilmez:
#   "Could not instantiate ...FirebaseAppCheckPlayIntegrityRegistrar ... NoSuchMethodException: <init> []"
# Sonuç: sunucu her isteği "Unauthenticated" (App Check jetonu yok) diye reddeder; masal hakları okunamaz,
# satın alma "Sihirli kitaba bağlanamadık" der. Yalnızca release derlemesinde görülür (debug küçültmez).
-keep class * implements com.google.firebase.components.ComponentRegistrar { *; }
-keep class com.google.firebase.provider.FirebaseInitProvider { *; }
