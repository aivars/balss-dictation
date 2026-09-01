<p align="right"><a href="README.md">English</a> · <strong>Latviski</strong></p>

<p align="center">
  <img src="docs/assets/balss-icon.png" width="168" alt="Balss lietotnes ikona">
</p>

<h1 align="center">Balss</h1>

<p align="center"><strong>Privāta daudzvalodu diktēšana macOS vidē.</strong></p>

<p align="center">
  Turi nospiestu izvēlēto diktēšanas taustiņu, runā, atlaid un turpini rakstīt.<br>
  Balss izvēlas vienu no tavām valodām un iemācās tikai tos labojumus, kurus saglabā pats.
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-111827?logo=apple">
  <img alt="Apple Silicon" src="https://img.shields.io/badge/Apple%20Silicon-nepieciešams-2563EB">
  <img alt="Lokāla apstrāde" src="https://img.shields.io/badge/atpazīšana-lokāli-0F766E">
  <a href="LICENSE"><img alt="MIT licence" src="https://img.shields.io/badge/licence-MIT-F59E0B"></a>
  <a href="https://buymeacoffee.com/aivars_meijers"><img alt="Uzcienā Aivaru ar kafiju" src="https://img.shields.io/badge/Uzcienā%20ar%20kafiju-atbalsti-FFDD00?logo=buymeacoffee&logoColor=000000"></a>
</p>

## Kādu problēmu Balss risina

macOS Diktēšana ir laba iebūvētā izvēle vienai valodai un neregulārai
diktēšanai. Tai var pievienot vairākas valodas, bet Apple dokumentācijā
paredzēts starp tām pārslēgties pie kursora vai ar Globe taustiņu. Ja ikdienā
regulāri pārej starp latviešu, angļu un citām valodām, šī pārslēgšana izjauc
domas un rakstīšanas ritmu.

Balss ir veidota tieši šādai daudzvalodu plūsmai. Tu norādi nelielu uzraugāmo
valodu kopu; Balss katrai frāzei nosaka valodu šīs kopas ietvaros un nedaudz dod
priekšroku valodai, kuru lietoji iepriekšējā frāzē. Bieži nepareizi atpazītam
vārdam vai nosaukumam vari saglabāt skaidru, konkrētai valodai piesaistītu
labojumu.

| | macOS Diktēšana | Balss |
|---|---|---|
| Vairākas valodas | Lietotājs vajadzības gadījumā pārslēdz valodu | Automātiski izvēlas no uzraugāmajām valodām |
| Īsas turpinājuma frāzes | Nav Balss sesijas izvēles principa | Iepriekšējo valodu izmanto kā vieglu priekšroku līdzīgā situācijā |
| Vārdi un termini | Izlabo pašreizējo tekstu vai lieto sistēmas teksta rīkus | Saglabā pārskatāmu labojumu konkrētai valodai |
| Apstrāde | Apple norāda, ka tā var būt atkarīga no valodas un lietojuma | Pēc modeļa lejupielādes runa tiek atpazīta pašā Mac datorā |
| Iestatījumi | Tos pārvalda macOS | Vienkārši lokāli JSON faili, kurus vari apskatīt un dublēt |

Balss nav paredzēta visu Apple Diktēšanas iespēju aizstāšanai. Apple piedāvā
ļoti labu sistēmas integrāciju, balss komandas, emocijzīmes un formatēšanu.
Balss ir fokusēta alternatīva, ja svarīgāka ir automātiska valodas izvēle,
skaidra lokāla pielāgošana un pārskatāma darbība.

Aktuālo iebūvētās Diktēšanas darbību apraksta
[Apple lietošanas pamācība](https://support.apple.com/guide/mac-help/mh40584/mac).

## Iespējas

- Uzrauga jebkuru valodu izvēli no 99 Whisper atbalstītajiem valodu kodiem
- Ja izvēlēta vairāk nekā viena valoda, nosaka valodu katrai frāzei
- Iepriekšējai valodai dod priekšroku tikai tad, ja rezultāti ir līdzīgi
- Iemācās tikai tavus saglabātos, valodai piesaistītos labojumus
- Diktēšanai ļauj ierakstīt vēlamo fizisko tastatūras taustiņu
- Atmiņā saglabā pēdējos desmit diktātus drošai atgūšanai un kopēšanai
- WhisperKit un Core ML darbojas lokāli; nav vajadzīgs konts vai mākoņa vēsture
- Pēc noklusējuma žurnālos nesaglabā atpazīto tekstu
- Tiek instalēta kā īsta `Balss.app`, ko atrod Finder un Spotlight

Pirmajā startā drošā noklusējuma valoda ir angļu. Latviešu valoda ir
atbalstīta, bet netiek ieslēgta slepus — iestatīšana jautā, kuras valodas
uzraudzīt.

## GitHub laidiena lejupielāde

[GitHub Releases](https://github.com/aivars/balss-dictation/releases/latest)
piedāvā versijai piesaistītu Apple Silicon lietotnes ZIP failu un tā SHA-256
kontrolsummu. GitHub Actions pārbauda šos kopienas priekšskatījuma laidienus,
taču pašlaik tie ir parakstīti ar ad-hoc parakstu, nevis Developer ID un nav
notarizēti. Pirmajā palaišanā macOS var prasīt uz **Balss.app** klikšķināt ar
Control un izvēlēties **Open**; pēc jauna būvējuma atļaujas var būt jāpiešķir
vēlreiz.

Viscaur pārskatāmai instalācijai — vai gadījumā, ja macOS bloķē laidiena
būvējumu — lietotni vari izveidot no pirmkoda.

## Instalēšana no pirmkoda

Nepieciešama macOS 14 vai jaunāka versija, Apple Silicon, Xcode/Swift, aptuveni
627 MB ieteiktajam daudzvalodu modelim, kā arī mikrofona un Accessibility
atļaujas.

```sh
git clone https://github.com/aivars/balss-dictation.git balss
cd balss
scripts/install-app.sh --setup
```

Komanda izveido un lokāli paraksta `Balss.app`, instalē to `/Applications` (vai
`~/Applications`), reģistrē Launch Services un Spotlight, pajautā uzraugāmās
valodas un atver lietotni.

Pirmajā reizē tiek lejupielādēts modelis, un macOS var vairākas minūtes to
sagatavot Neural Engine. Izvēļņu joslas skaņas viļņa ikona parādās vispirms un
norāda, ka sagatavošana turpinās.

Pēc noklusējuma Balss izmanto Argmax saspiesto 626 MB Large v3 Turbo modeli.
Privātajā angļu un latviešu valodas izstrādes mērījumā tas sasniedza tādu pašu
kopējo vārdu kļūdu līmeni kā lielais modelis, uzlaboja latviešu valodu un to pašu
audio atpazina aptuveni divreiz ātrāk. Salīdzināšanai un darbam galvenokārt
angļu valodā joprojām var izvēlēties 1,62 GB variantu.

> Lokālam būvējumam der ad-hoc paraksts, taču pēc atkārtotas būvēšanas macOS var
> atkal prasīt atļaujas. Ar Developer ID parakstīts un notarizēts laidiens ir
> nākamais iepakošanas solis, nevis šī repozitorija pašreizējs solījums.

## Palaišana un diktēšana

1. Nospied <kbd>Command</kbd>–<kbd>Space</kbd>, ieraksti **Balss** un atver lietotni.
2. Atrodi skaņas viļņa ikonu izvēļņu joslā; darbības laikā Balss nav Dock loga.
3. Novieto kursoru jebkurā rediģējamā teksta laukā.
4. Turi nospiestu izvēlēto diktēšanas taustiņu (pēc noklusējuma <kbd>fn</kbd>), runā un atlaid.
5. Balss ievieto atpazīto tekstu kursora vietā.

Balss atceras aktīvo teksta lauku ieraksta sākumā. Ja ilgākas atpazīšanas laikā
fokuss mainās, Balss neraksta tekstu jaunajā vietā. Izvēlne tā vietā paziņo, ka
diktāts ir gatavs kopēšanai.

Ja pēc palaišanas no Finder vai Spotlight trūkst atļaujas, Balss tagad parāda
skaidru paziņojumu un atver vajadzīgo System Settings sadaļu, nevis klusām
aizveras.

Automātiskai palaišanai pēc pieslēgšanās:

```sh
~/.local/bin/balss install --launch-at-login
```

## Nesenie diktāti

Izvēlnē vienmēr redzama darbība **Copy last dictation — ready**, neatklājot pašu
tekstu. Līdz deviņiem vecākiem ierakstiem atrodas apakšizvēlnē **Earlier
dictations**. Atverot šo apakšizvēlni, apzināti tiek parādīts īss vienas rindas
teksta priekšskatījums, valoda un laiks, lai vajadzīgo rezultātu varētu atpazīt,
nepadarot izvēlni pārmērīgi platu. Izvēloties ierakstu, tiek kopēts viss tā
teksts; **Clear dictation history** nekavējoties izdzēš visu sarakstu.

Desmit ierakstu atgūšanas saraksts dzīvo tikai operatīvajā atmiņā un pazūd,
aizverot Balss. Teksts nonāk kopīgajā macOS starpliktuvē tikai pēc skaidras
kopēšanas darbības. Citas lietotnes un starpliktuves pārvaldnieki var nolasīt vai
saglabāt tajā ievietoto tekstu.

## Diktēšanas taustiņš

Atver izvēļņu joslas skaņas viļņa izvēlni un sadaļā **Dictation key** izvēlies
Fn, labo Shift, labo Option vai labo Control taustiņu. Lai lietotu citu taustiņu,
izvēlies **Record another key…** un nospied vēlamo fizisko taustiņu. Izmaiņa
stājas spēkā uzreiz un tiek saglabāta `~/.config/balss/hotkey.json`.

Ierakstīts taustiņš, kas nav modifikatora taustiņš, Balss darbības laikā tiek
rezervēts globāli: tas sāk diktēšanu, nevis ievada rakstzīmi aktīvajā lietotnē.
Lai atceltu taustiņa ierakstīšanu, nospied Escape.

Programmējamai ārējās tastatūras pogai vari piešķirt F18 un pēc tam to ierakstīt
Balss: tam ir skaidri nospiešanas un atlaišanas notikumi, un tas reti konfliktē
ar macOS vai citām lietotnēm. Iebūvētajai Mac tastatūrai Fn paliek noklusējums.

## Valodas

`balss setup` prasa ar komatiem atdalītus Whisper/ISO valodu kodus, piemēram,
`lv,en,de`. Nospiežot Return, tiek saglabāta iekavās redzamā izvēle. Vēlāk valodu
kopu var mainīt izvēļņu joslas apakšizvēlnē **Monitored languages**; vismaz vienai
valodai jāpaliek izvēlētai.

```sh
balss --languages lv,en,de
balss setup --languages lv,en,de
```

Ja uzrauga vienu valodu, Balss izlaiž valodas noteikšanu un atpazīst runu tieši
šajā valodā. Ja valodas ir vairākas, katrai frāzei valoda tiek noteikta no jauna.
Balss vispirms veic ātru valodas marķiera pārbaudi, salīdzina tikai uzraudzītās
valodas un pēc tam atpazīst frāzi vienu reizi izvēlētajā valodā. Ja vērtējumi ir
līdzīgi, nelielu priekšroku saņem pēdējā veiksmīgi lietotā valoda, bet skaidra
valodas maiņa vienmēr uzvar. Tādēļ atkārtota diktēšana angliski paliek ātra,
neizslēdzot latviešu valodu vienam retam teikumam.

Iestatījumi glabājas `~/.config/balss/languages.json`.

## Personiskie labojumi

Balss nepārtraukti neieraksta tavu balsi un nepārmāca akustisko modeli. Tā
iemācās tikai labojumu, kuru saglabā pats:

1. Diktē kā parasti.
2. Atver skaņas viļņa izvēlni.
3. Izvēlies **Correct last dictation…**
4. Laukā **Misheard** atstāj regulāri kļūdaini atpazīto vārdu vai frāzi.
5. Ieraksti pareizo formu un izvēlies **Learn**.

Turpmāk aizvietošana pēc atpazīšanas notiek determinēti. Labojumi glabājas
`~/.config/balss/corrections.json`; ar **Open corrections file…** tos vari
apskatīt vai dublēt.

Dekodētāja vārdu krājuma norādes pašlaik ir atspējotas. WhisperKit 0.18
versijā, kuru Balss šobrīd izmanto, jebkura norāde var atgriezt tukšu
atšifrējumu. Esošie vārdu krājuma ieraksti JSON failā tiek saglabāti nākotnes
risinājumam, taču Balss tos nenodod modelim, kamēr risinājums nav pārbaudīts ar
īstu modeli.

Tas apzināti ir mazāks un privātāks risinājums nekā pakalpojumi, kuri
pielāgojas no mākoņa vēstures vai ekrāna konteksta. Tas palīdz atkārtotiem
vārdiem un terminiem, bet nav personiska balss modeļa trenēšana.

## Privātums

- Pēc sākotnējās modeļa lejupielādes audio apstrāde notiek lokāli.
- Pēdējie desmit atpazītie teksti glabājas tikai procesa operatīvajā atmiņā,
  netiek rakstīti diskā un pazūd, aizverot Balss vai notīrot vēsturi.
- Teksts nonāk kopīgajā macOS starpliktuvē tikai pēc skaidras kopēšanas darbības.
- Darbības žurnālā ir ilgums un rakstzīmju skaits, nevis diktētais teksts.
- Žurnāli glabājas `~/Library/Logs/Balss/` ar privātām piekļuves tiesībām.
- `--echo-transcripts` apzināti izvada sensitīvo tekstu stderr.
- `--dump-wav` apzināti saglabā tikai pēdējo ierakstu failā
  `~/Library/Caches/Balss/balss-last.wav`.
- `balss benchmark` ir atsevišķa, apzināti ieslēdzama izstrādes darbplūsma; tās
  privātajos pārskatos tiek saglabāts etalona un atpazītais teksts.

Pirmajā Balss startā agrākie Parrot valodu un labojumu JSON faili tiek kopēti
uz jaunajām Balss vietām; oriģināli paliek kā atgriezeniska rezerves kopija.
Iepriekš lejupielādēts lielais modelis tiek izmantots esošajā vietā, nevis
kopēts vai lejupielādēts vēlreiz.

## Komandrinda un izstrāde

```sh
balss models list
balss models download whisper-large-v3-626mb
balss models download whisper-large-v3-turbo
balss benchmark .balss-benchmark/manifest.json --model whisper-large-v3-626mb
balss doctor
balss --no-overlay

swift build --product balss
swift test
scripts/build-app.sh                 # dist/Balss.app
scripts/generate-icons.sh            # pārbūvē packaging/Balss.icns
```

Swift pakotnei tagad ir skaidra izplatīšanas robeža:

- `BalssCore` ir atkārtoti izmantojama MIT licencēta diktēšanas bibliotēka:
  audio ieraksts, taustiņi, transkripcija, valodu izvēle, labojumi, vēsture,
  privātums un teksta ievietošana.
- `BalssCommunity` ir pilnvērtīga MIT licencēta izvēļņu joslas un komandrindas
  lietotne, ko šis repozitorijs būvē kā `balss` izpildāmo failu.

Šī robeža ļauj nākotnes saskarnes vai izplatīšanas eksperimentus turēt atsevišķi
no diktēšanas dzinēja. Pašlaik uzmanība paliek uz pilnvērtīgu GitHub kopienas
lietotni, ko var lejupielādēt vai kompilēt un lietot bez pirkuma.

Plašāk skati [arhitektūras piezīmēs](docs/architecture.md), bet privāta
angļu/latviešu modeļu salīdzināšana aprakstīta
[mērījumu ceļvedī](docs/benchmarking.md). Versiju GitHub būvējumu uzturēšana
aprakstīta [laidienu ceļvedī](docs/releasing.md).

## Turpmākie soļi

- Ar īstu latviešu un angļu runu salīdzināt Parakeet TDT v3/FluidAudio un
  Whisper, pirms piedāvāt ātrāku papildu atpazīšanas dzinēju
- Uzlabot pirmās palaišanas norādes un atļauju atjaunošanu GitHub instalācijām
- Uzturēt GitHub laidienus atkārtojamus, versētus, pārbaudītus un ar kontrolsummu
- Developer ID parakstu un notarizēšanu izvērtēt tikai tad, kad plašāka
  izplatīšana kļūst par aktuālu mērķi

Tie ir izpētes virzieni, nevis jau pieejamas iespējas. Atpazīšanas dzinēja izvēli
noteiks izmērīta divvalodu precizitāte un ātrums.

## Atbalsti projektu

Balss paliek bezmaksas un atvērtā pirmkoda lietotne. Ja tā tev ietaupa laiku,
vari [uzcienāt Aivaru ar kafiju](https://buymeacoffee.com/aivars_meijers).
Šī saite redzama arī repozitorija **Sponsor** pogā.

## Izcelsme un saistītie projekti

Balss sākās kā [digimata/parrot](https://github.com/digimata/parrot) dakša.
Valodas izvēles drošības principi un palaišanas izpēte attīstīta arī ideju
apmaiņā ar [Karniej/ara-parrot](https://github.com/Karniej/ara-parrot). Abi
projekti ir norādīti, jo labā atvērtā pirmkoda sadarbībā kopīgo ideju izcelsmei
jābūt redzamai.

No Ara mērījumiem pārņemta ātrāka jau lejupielādēta modeļa palaišana un liekās
Core ML atkārtotās iesildīšanas izslēgšana. Balss saglabā savu fokusu uz
uzraugāmo valodu automātisku izvēli, iepriekšējās valodas kontekstu, skaidriem
lokāliem labojumiem un dokumentāciju divās valodās.

Plašākā izpētē noderēja arī
[FernandoGomes83/parrot](https://github.com/FernandoGomes83/parrot) FluidAudio
eksperiments un [Wordhand](https://github.com/ValyouHustlin/wordhand) piezīmes
par stabilu lokālo parakstu un Spotlight reģistrēšanu. Tās ietekmē turpmāko
plānu un iepakošanu; šo projektu kods netika kopēts.

“Balss” ir latviešu vārds, kas nozīmē “voice”. Projekts pieejams ar
[MIT licenci](LICENSE).
