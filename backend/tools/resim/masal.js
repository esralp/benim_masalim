// Denemede kullanılan masal. Dört model de AYNI tarifleri alır, kıyas böyle adil olur.
// İngilizce tarifler fal.ai'ye gider (çocuğun adı gitmez); Türkçe metin yalnızca sonuç sayfasında görünür.
// Uygulamada bu tarifleri Claude yazar; burada backend/functions/story.js kurallarıyla elle yazıldı.

const HERO = { name: "Alperen", age: 5, gender: "Erkek" };

const CHARACTERS = {
  characterDescription:
    "a 5-year-old boy with light warm skin, short tousled dark brown hair, big brown eyes, rosy round cheeks, " +
    "wearing a red hooded winter jacket, a green knitted scarf, dark blue trousers and brown snow boots",
  companionDescription:
    "a small snow-white rabbit, knee-high to the child, with two very long upright ears with pale pink insides, " +
    "a round fluffy tail, shiny black eyes and a tiny pink nose",
};

// Ejderha karakter kartında yoktur (kartta yalnızca çocuk ve dostu olur); her sahnede aynı sözlerle anlatılır.
const DRAGON =
  "a big, round, friendly orange dragon with a cream-colored belly, two small rounded horns, small wings and large gentle eyes";
const WATCH = "a small round golden pocket watch that glows softly";

const PAGES = [
  {
    companionPresent: false,
    scene:
      `on a snowy deserted island by the sea, the child holds ${WATCH} and starts walking bravely toward a snowy hill; ` +
      `from behind the hill peeks only the large orange nose of a friendly dragon; snowflakes hang frozen in mid-air ` +
      `and the sea waves are frozen still; the child looks excited and a little nervous`,
    text: `Alperen'in cebinde küçük, yuvarlak bir cep saati vardı. Saat, dedesinden kalmıştı ve her tik tak sesinde hafifçe parlardı. Alperen onu her yere götürürdü. Bir sabah Alperen, karlı bir ıssız adaya vardı. Her yer bembeyazdı, rüzgâr kulaklarında ıslık çalıyordu. Tam o sırada tepenin ardından kocaman bir ejderha burnu göründü. Ejderha, adanın zamanını durdurmuştu! Kar taneleri havada asılı kalmıştı, dalgalar bile donmuş gibiydi. Alperen derin bir nefes aldı. "Zamanı yeniden başlatmalıyım," dedi havalı bir sesle. Kalbi küt küt atıyordu, biraz heyecanlıydı. Ama cep saatini sıkıca tuttu ve tepeye doğru yürümeye başladı.`,
  },
  {
    companionPresent: true,
    scene:
      `in deep snow on the island, the companion hops out from behind a snowdrift with sparkling eyes while the child ` +
      `kneels and shows ${WATCH}; snowflakes hang frozen in mid-air; both look curious and happy`,
    text: `Alperen karda ilerlerken bir kar yığınının arkasından iki uzun kulak çıktı. Bu, kar gibi beyaz bir tavşandı! Tavşanın adı Pamuk'tu ve ayakları hiç durmadan zıplıyordu. "Ben bu adada yaşıyorum," dedi Pamuk. "Ejderha zamanı durdurunca ben de hep aynı yerde zıplayıp duruyorum. Sen nereye gidiyorsun?" Alperen cep saatini gösterdi. "Ejderhayı yenip zamanı başlatacağım. Bana yardım eder misin?" Pamuk'un gözleri parladı. "Tabii! Ben yolları iyi bilirim." İkisi birlikte plan yaptılar. Pamuk önden zıplayıp yolu gösterecek, Alperen de saatine bakacaktı. Biraz ilerleyince Alperen'in saati tik tak diye ses çıkardı. Sadece onun çevresinde zaman işliyordu. İlk keşif buydu!`,
  },
  {
    companionPresent: true,
    scene:
      `at the entrance of a snowy cave sits ${DRAGON}, looking sad, soft warm white steam puffing from its nose; ` +
      `the child stands a few steps in front holding ${WATCH} toward the dragon, a little scared but determined; ` +
      `the companion hides shyly behind the child's legs`,
    text: `Mağaranın önüne geldiklerinde ejderha uyanıktı. Kocaman ve turuncuydu. Ağzından ateş değil, sıcacık bir buhar çıkıyordu ama sesi yine de gümbür gümbürdü. Pamuk titreyerek Alperen'in arkasına saklandı. "Korkuyorum," diye fısıldadı. Alperen'in de dizleri titriyordu. "Ben de biraz korkuyorum," dedi. "Ama korksak da birlikte gidebiliriz." Alperen bir adım attı, sonra bir adım daha. Cep saatini ejderhaya doğru uzattı ama ejderha homurdandı ve saat sustu. Plan işe yaramamıştı! Alperen durup ejderhaya dikkatle baktı. Ejderhanın gözleri kızgın değil, üzgündü. Alperen'in aklına bir fikir geldi: "Ona vurmayacağım. Önce neden zamanı durdurduğunu soracağım."`,
  },
  {
    companionPresent: true,
    scene:
      `outside the snowy cave, the child and the companion play joyfully in the snow with ${DRAGON}, who is smiling ` +
      `broadly; new snowflakes fall gently and the sea waves splash again; the child holds up ${WATCH}; warm happy mood`,
    text: `"Neden zamanı durdurdun?" diye sordu Alperen yüksek sesle. Ejderha derin bir iç çekti. "Burada çok yalnızım. Zaman akarsa kış geçer, ben yine tek başıma kalırım," dedi. Alperen gülümsedi. "Artık yalnız değilsin. Biz arkadaş olabiliriz!" Ejderha şaşırdı, sonra kocaman gülümsedi. Alperen cep saatini kaldırdı ve tik tak sesi yeniden duyuldu. Kar taneleri usulca yağmaya başladı, dalgalar şapırdadı. Zaman yeniden akıyordu! Pamuk sevinçle zıpladı. Üçü birlikte karda oynadılar. Alperen saatine baktı ve fısıldadı: "Korkmak sorun değilmiş. Cesaret, korksan da bir adım atmakmış." Cep saati sanki ona göz kırptı. Dedesi de bunu çok severdi.`,
  },
];

module.exports = { HERO, CHARACTERS, PAGES };
