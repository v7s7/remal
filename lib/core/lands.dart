/// The countries a player can choose from: the Arab ones first, then those with
/// many players from the Gulf, then the rest. Code, Arabic name, English name.
class Land {
  const Land(this.code, this.ar, this.en);

  final String code, ar, en;
}

const int arabLands = 22;

final List<Land> lands = [
  for (final l in _all.split('\n'))
    if (l.split('|') case [final code, final ar, final en]) Land(code, ar, en),
];

final Map<String, Land> landOf = {for (final l in lands) l.code: l};

const _all = '''
bh|البحرين|Bahrain
sa|السعودية|Saudi Arabia
kw|الكويت|Kuwait
ae|الإمارات|UAE
qa|قطر|Qatar
om|عُمان|Oman
iq|العراق|Iraq
jo|الأردن|Jordan
lb|لبنان|Lebanon
ps|فلسطين|Palestine
sy|سوريا|Syria
ye|اليمن|Yemen
eg|مصر|Egypt
sd|السودان|Sudan
ly|ليبيا|Libya
tn|تونس|Tunisia
dz|الجزائر|Algeria
ma|المغرب|Morocco
mr|موريتانيا|Mauritania
so|الصومال|Somalia
dj|جيبوتي|Djibouti
km|جزر القمر|Comoros
tr|تركيا|Turkey
pk|باكستان|Pakistan
in|الهند|India
bd|بنغلاديش|Bangladesh
id|إندونيسيا|Indonesia
my|ماليزيا|Malaysia
ph|الفلبين|Philippines
gb|بريطانيا|United Kingdom
us|أمريكا|United States
fr|فرنسا|France
de|ألمانيا|Germany
es|إسبانيا|Spain
it|إيطاليا|Italy
ca|كندا|Canada
ir|إيران|Iran
af|أفغانستان|Afghanistan
lk|سريلانكا|Sri Lanka
np|نيبال|Nepal
mv|المالديف|Maldives
bn|بروناي|Brunei
sg|سنغافورة|Singapore
th|تايلاند|Thailand
vn|فيتنام|Vietnam
cn|الصين|China
jp|اليابان|Japan
kr|كوريا الجنوبية|South Korea
kp|كوريا الشمالية|North Korea
mn|منغوليا|Mongolia
mm|ميانمار|Myanmar
kh|كمبوديا|Cambodia
la|لاوس|Laos
bt|بوتان|Bhutan
tl|تيمور الشرقية|Timor-Leste
az|أذربيجان|Azerbaijan
kz|كازاخستان|Kazakhstan
uz|أوزبكستان|Uzbekistan
tm|تركمانستان|Turkmenistan
kg|قيرغيزستان|Kyrgyzstan
tj|طاجيكستان|Tajikistan
am|أرمينيا|Armenia
ge|جورجيا|Georgia
ru|روسيا|Russia
ua|أوكرانيا|Ukraine
by|بيلاروسيا|Belarus
md|مولدوفا|Moldova
pl|بولندا|Poland
cz|التشيك|Czechia
sk|سلوفاكيا|Slovakia
hu|المجر|Hungary
ro|رومانيا|Romania
bg|بلغاريا|Bulgaria
gr|اليونان|Greece
cy|قبرص|Cyprus
mt|مالطا|Malta
al|ألبانيا|Albania
ba|البوسنة والهرسك|Bosnia
rs|صربيا|Serbia
me|الجبل الأسود|Montenegro
mk|مقدونيا الشمالية|North Macedonia
hr|كرواتيا|Croatia
si|سلوفينيا|Slovenia
at|النمسا|Austria
ch|سويسرا|Switzerland
li|ليختنشتاين|Liechtenstein
be|بلجيكا|Belgium
nl|هولندا|Netherlands
lu|لوكسمبورغ|Luxembourg
ie|أيرلندا|Ireland
pt|البرتغال|Portugal
ad|أندورا|Andorra
mc|موناكو|Monaco
sm|سان مارينو|San Marino
se|السويد|Sweden
no|النرويج|Norway
dk|الدنمارك|Denmark
fi|فنلندا|Finland
is|آيسلندا|Iceland
ee|إستونيا|Estonia
lv|لاتفيا|Latvia
lt|ليتوانيا|Lithuania
et|إثيوبيا|Ethiopia
er|إريتريا|Eritrea
ss|جنوب السودان|South Sudan
ke|كينيا|Kenya
ug|أوغندا|Uganda
tz|تنزانيا|Tanzania
rw|رواندا|Rwanda
bi|بوروندي|Burundi
td|تشاد|Chad
ne|النيجر|Niger
ng|نيجيريا|Nigeria
ml|مالي|Mali
sn|السنغال|Senegal
gm|غامبيا|Gambia
gw|غينيا بيساو|Guinea-Bissau
gn|غينيا|Guinea
sl|سيراليون|Sierra Leone
lr|ليبيريا|Liberia
ci|ساحل العاج|Ivory Coast
gh|غانا|Ghana
tg|توغو|Togo
bj|بنين|Benin
bf|بوركينا فاسو|Burkina Faso
cm|الكاميرون|Cameroon
cf|أفريقيا الوسطى|Central African Rep.
gq|غينيا الاستوائية|Equatorial Guinea
ga|الغابون|Gabon
cg|الكونغو|Congo
cd|الكونغو الديمقراطية|DR Congo
st|ساو تومي|São Tomé
cv|الرأس الأخضر|Cape Verde
ao|أنغولا|Angola
zm|زامبيا|Zambia
zw|زيمبابوي|Zimbabwe
mw|مالاوي|Malawi
mz|موزمبيق|Mozambique
bw|بوتسوانا|Botswana
na|ناميبيا|Namibia
za|جنوب أفريقيا|South Africa
ls|ليسوتو|Lesotho
sz|إسواتيني|Eswatini
mg|مدغشقر|Madagascar
mu|موريشيوس|Mauritius
sc|سيشل|Seychelles
br|البرازيل|Brazil
ar|الأرجنتين|Argentina
cl|تشيلي|Chile
co|كولومبيا|Colombia
pe|بيرو|Peru
ve|فنزويلا|Venezuela
ec|الإكوادور|Ecuador
bo|بوليفيا|Bolivia
py|باراغواي|Paraguay
uy|أوروغواي|Uruguay
gy|غيانا|Guyana
sr|سورينام|Suriname
mx|المكسيك|Mexico
gt|غواتيمالا|Guatemala
bz|بليز|Belize
sv|السلفادور|El Salvador
hn|هندوراس|Honduras
ni|نيكاراغوا|Nicaragua
cr|كوستاريكا|Costa Rica
pa|بنما|Panama
cu|كوبا|Cuba
jm|جامايكا|Jamaica
ht|هايتي|Haiti
do|الدومينيكان|Dominican Rep.
bs|البهاما|Bahamas
bb|باربادوس|Barbados
tt|ترينيداد وتوباغو|Trinidad and Tobago
gd|غرينادا|Grenada
lc|سانت لوسيا|Saint Lucia
vc|سانت فينسنت|Saint Vincent
ag|أنتيغوا وباربودا|Antigua and Barbuda
kn|سانت كيتس|Saint Kitts
dm|دومينيكا|Dominica
au|أستراليا|Australia
nz|نيوزيلندا|New Zealand
fj|فيجي|Fiji
pg|بابوا غينيا الجديدة|Papua New Guinea
ws|ساموا|Samoa
to|تونغا|Tonga
vu|فانواتو|Vanuatu
sb|جزر سليمان|Solomon Islands
ki|كيريباتي|Kiribati
fm|ميكرونيزيا|Micronesia
mh|جزر مارشال|Marshall Islands
pw|بالاو|Palau
nr|ناورو|Nauru
tv|توفالو|Tuvalu
''';
