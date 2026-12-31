import Foundation

/* the word lists behind the tags, the same as the web app's. change them there first, then here */
enum Words {
    /* deezer's genres, by their numbers, as tags here */
    static let deezer: [Int: [String]] = [
        132: ["pop"], 116: ["hip hop", "hip-hop", "rap", "hiphop"], 122: ["reggaeton"], 152: ["rock", "classic rock"], 113: ["dance", "edm"],
        165: ["rnb", "r&b", "soul"], 85: ["alternative", "alternative rock", "indie", "indie rock"], 106: ["electronic", "electro", "house", "techno"],
        466: ["folk", "acoustic"], 144: ["reggae", "dub"], 129: ["jazz", "smooth jazz"], 84: ["country"], 67: ["salsa"],
        65: ["ranchera", "regional mexicana", "regional mexican", "banda"], 98: ["classical", "classical music", "classic music"],
        173: ["soundtrack", "film music"], 464: ["metal", "heavy metal"], 169: ["soul", "funk"], 2: ["african music", "afrobeat", "afrobeats"],
        16: ["k-pop", "kpop", "j-pop", "jpop"], 153: ["blues"], 75: ["mpb", "samba", "sertanejo"], 71: ["cumbia"], 81: ["bollywood"],
        197: ["latin", "latin music", "latino"]]
    static let mood: Set<String> = [
        "chill", "chillout", "chill out", "relax", "relaxing", "calm", "easy listening", "romantic", "party", "love", 
        "meditation", "sleep", "smooth", "happy", "energy", "workout", "study", "focus", "feel good", "mellow"]
    static let topic: Set<String> = [
        "news", "talk", "sports", "sport", "kids", "children", "comedy", "religious", "christian", "gospel", "islam", 
        "culture", "public radio", "community", "community radio", "college", "university", "information", "weather", 
        "traffic", "politics", "spoken word", "education", "local news"]
    static let generic: Set<String> = [
        "music", "radio", "fm", "am", "online", "internet", "internet radio", "webradio", "web radio", "station", 
        "live", "stereo", "hd", "24/7", "free", "mp3", "aac", "various"]
    static let lands = [
        "The United States Of America": "United States",
        "The United Kingdom Of Great Britain And Northern Ireland": "United Kingdom",
        "The Russian Federation": "Russia",
        "Bolivarian Republic Of Venezuela": "Venezuela",
        "The Republic Of Moldova": "Moldova",
        "The Republic Of Korea": "South Korea",
        "The Democratic Peoples Republic Of Korea": "North Korea",
        "United Republic Of Tanzania": "Tanzania",
        "Republic Of North Macedonia": "North Macedonia",
        "Islamic Republic Of Iran": "Iran",
        "Syrian Arab Republic": "Syria",
        "The Democratic Republic Of The Congo": "DR Congo",
        "The Lao Peoples Democratic Republic": "Laos"]

    /* christian and islamic stations are left out of welle, by name and by tag. christmas music stays, and so does a mixed station that only lists some gospel, or islam beside its music. one you saved yourself stays in my stations */
    static let creed = Rx(#" (?:christ|christian(?!sand|sund|shavn)\w*|christlich\w*|chretien\w*|kristiligt?|kristen|cristian[ao]s?|cristao?|cristaos|crestin\w*|catholi\w+|catoli\w+|cattolic\w+|katholi\w+|katoli\w+|worship|evangeli\w+|iglesia|igreja|eglise|chiesa|kirkkoradio|jesus (?:is|christ|alive|radio)|(?:de|con) jesus|jesucristo\w*|yeshua|cristo rey|bible|ebible|biblias?|biblica|adventist\w*|baptist\w*|pentecost\w*|maranatha|radio mar(?:ia|yja)|maria radio|sancta maria|vatican\w*|ewtn|bbn|k ?love|air ?1|ortodox\w*|orthodox church|ancient faith|adoracion|alabanza|louvor|praise|православ\w*|христиан\S*|bendicion|true life in god|god s blessing|sermonaudio|hour of prayer|voice of zion|adora a dios|radio (?:mater|kolbe|trinitas|fe angola|notre dame)|villa immacolata|hope fm kenya|cielos abiertos|good news today|良友\S*) "#)
    /* the rest of the catalogue has many church and mosque stations without a tag to tell. here a wider net costs nothing: there's always another station */
    static let rareCreed = Rx(#" (?:ipda|jesus|jehova|yahweh|adonai|emm?anuel|gott|dios|deus|god|lord|savior|saviour|faith|fe|grace|gracia|salvacion|salvation|heaven|cielo|spirit|espiritu|espirito|holy|santo|sacred|sagrad[ao]|bless\w*|church|chapel|ministr(?:y|ies)|ministerios?|mision|missao|kingdom|zion|sion|shalom|manantial|esperan[zc]a|vida|life|hope|cross|calvar[yi]\w*|redeem\w*|redencion|prayer|oracion|palabra|word|relevant|moody|rejoice|psalms?|salmos?|trinity|betel|bethel|ebenezer|el shaddai|elim|rhema|logos|horeb|sinai|apostol\w*|prophet\w*|profet\w*|glory|gloria|hosanna|all?eluia|aleluya|assembleia|asamblea|rccg|3abn|light|luz|joy|divina|bibel\w*|biblic\w*|parish|parroquia|noor|nur|iman|eman|imaan|huda|hidayah?|rahmah?|taqwa|taw?h[ei]+d|tawhid|sheikh|shaikh|sala+m|darus\w*|furqan|hikmah|rodja) "#)
    static let secular = Rx(#" (?:blues|rock|country|bluegrass|swing|folk|jazz|pop|rnb|r b|soul|funk|reggae|hits|oldies|dance|hip hop|afrobeats?|news|sertanejo|classical) "#)
    static let umma = Rx(#" (?:islam(?!abad)\w*|izlam|muslim\w*|moslem\w*|musulman\w*|musliman\w*|(?:al ?)?(?:quran|qoran|coran|kuran)\w*|al ?koran|koran(?! 88)|(?:qur|kur) an|sunnah|sunnat|sunni|shia|salaf\w*|ilmussalaf|hadith|hadis|tafs[ie]e?r|tilawat?|tajweed|mur[ao]tt?al|ruqyah?|da ?k?wah|masjid|mosque|mosquee|moschee|ummah|allah|allahu|adhan|athan|awwab|nasheeds?|nasyid|anasheed|ilahi|sholawat|diyanet|khutbah?|minshawi|tablaoui|noor al eman|suara al iman|radio bir|القرا\S*|قرا ن\S*|قران\S*|القاري|اسلام\S*|الاسلام\S*|ا سلام\S*|الا سلام\S*|السن[ةه]|الحديث|التلاو\S*|تفسير|الرقي\S*|الشيخ|العفاسي|سراج الدين|ислам\S*|мусульм\S*|коран\S*) "#)
    static let mixed = Rx(#" (?:blues|rock|country|folk|jazz|pop|rnb|r b|soul|funk|reggae|hits|oldies|dance|hip hop|afrobeats?|bollywood|variety|arabic music) "#)

    /* what a station plays, read from its name when it comes without tags. the most telling come first, and four are enough */
    static let tell: [(String, Rx)] = [
        ("smooth jazz", #"smooth jazz"#),
        ("jazz", #"jazz\w*"#),
        ("blues", #"blues"#),
        ("soul", #"soul"#),
        ("funk", #"funk|funky"#),
        ("bossa nova", #"bossa|bossanova"#),
        ("classical", #"classical|clasical|classica|clasica|klassi[kc]\w*|klasik\w*|baro[cq]\w+|mozart|opera|symphon\w*|orchestr?a|bach|chopin|beethoven|classic fm"#),
        ("piano", #"piano"#),
        ("classic rock", #"classic rock"#),
        ("metal", #"metal|metalcore"#),
        ("punk", #"punk"#),
        ("indie", #"indie"#),
        ("alternative", #"alternative|alternativa"#),
        ("rock", #"rock|rocks|rok|рок|virgin radio"#),
        ("deep house", #"deep house"#),
        ("house", #"house"#),
        ("techno", #"techno"#),
        ("hardstyle", #"hardstyle"#),
        ("trance", #"\w*trance"#),
        ("drum and bass", #"drum (?:and |n )?bass|dnb"#),
        ("disco", #"disco|italodisco"#),
        ("dance", #"dance|eurodance|dancefloor"#),
        ("electronic", #"electronic\w*|electro|elektro|edm"#),
        ("hip hop", #"hip ?hop|rap|skyrock"#),
        ("reggaeton", #"reggaeton|regueton|perreo"#),
        ("reggae", #"reggae|dub"#),
        ("salsa", #"salsa"#),
        ("cumbia", #"cumbias?"#),
        ("bachata", #"bachata"#),
        ("merengue", #"merengue"#),
        ("vallenato", #"vallenatos?"#),
        ("tango", #"tango"#),
        ("samba", #"samba|pagode"#),
        ("sertanejo", #"sertanej\w+"#),
        ("forro", #"forro"#),
        ("flamenco", #"flamenco"#),
        ("ranchera", #"rancheras?"#),
        ("latin", #"latin|latino|latina|tropical"#),
        ("country", #"country"#),
        ("folk", #"folk|folklor\w*|narodn\w*"#),
        ("schlager", #"schlager\w*"#),
        ("manele", #"manele"#),
        ("bollywood", #"bollywood"#),
        ("anime", #"anime"#),
        ("soundtrack", #"soundtracks?"#),
        ("lofi", #"lo ?fi"#),
        ("lounge", #"lounge"#),
        ("ambient", #"ambient"#),
        ("instrumental", #"instrumentals?"#),
        ("christmas", #"christmas(?! island)|xmas|weihnacht\w*|navidad"#),
        ("religious", #"kirtan|gurbani|bhakti|devotional|gurdwara"#),
        ("sports", #"sports?|deportes|deportiv\w+|futbol|football|esportes?|espn"#),
        ("news", #"news|noticias|nachrichten|novosti|новости|notizie"#),
        ("talk", #"talk"#),
        ("comedy", #"comedy|humor"#),
        ("kids", #"kids|kinder\w*|children\w*|infantil"#),
        ("culture", #"cultura|culture|kultur\w*"#),
        ("university", #"universi\w+|college|campus"#),
        ("community radio", #"community radio|comunitaria"#),
        ("sleep", #"sleep"#),
        ("meditation", #"meditation|yoga"#),
        ("relax", #"relax\w*"#),
        ("chill", #"chill|chillout"#),
        ("romantic", #"romantic\w*|baladas?|love songs?"#),
        ("workout", #"workout|fitness"#),
        ("party", #"party"#),
        ("1950s", #"(?:19)?50 ?s|50er|(?:anos|annees|anni|lata) 50"#),
        ("1960s", #"(?:19)?60 ?s|60er|(?:anos|annees|anni|lata) 60"#),
        ("1970s", #"(?:19)?70 ?s|70er|(?:anos|annees|anni|lata) 70"#),
        ("1980s", #"(?:19)?80 ?s|80er|(?:anos|annees|anni|lata) 80"#),
        ("1990s", #"(?:19)?90 ?s|90er|(?:anos|annees|anni|lata) 90"#),
        ("2000s", #"2000 ?s|2000er|00s"#),
        ("oldies", #"oldies?|goldies|evergreens?|old time|recuerdo|nostalg\w+|gold|clasicos|retro"#),
        ("pop", #"k ?pop|j ?pop|pop"#),
        ("hits", #"hits?|hitradio|hitz|exitos|sucessos|top 40|charts?|хиты?"#)
    ].map { ($0.0, Rx(" (?:" + $0.1 + ") ")) }

    /* ---------- covers ---------- */
    /* a genre's family, by the words in its name; the first line that fits wins */
    static let family: [(String, Rx)] = [
        ("star", #"islam\w*|quran|coran|adhan|awwab|muslim|nasheed"#),
        ("snow", #"christmas|xmas|navidad|weihnacht|noel"#),
        ("print", #"news|notici\w*|nachrichten|actualidad"#),
        ("lanes", #"sports?|deportes?|futbol|football|soccer"#),
        ("turns", #"talk|podcasts?|hablada"#),
        ("stairs", #"college|campus|universi\w*"#),
        ("braid", #"balad\w*|ballads?|romantic\w*|love songs?"#),
        ("pads", #"drum and bass|drum n bass|dnb|jungle|dubstep|breakbeat|breaks|hip hop|hiphop|rap|trap|urban\w*|grime"#),
        ("zig", #"\w*metal|punk|hardcore|grunge|hardstyle|emo"#),
        ("notes", #"jazz\w*|swing|bossa|bossanova|big band|bebop"#),
        ("bend", #"blues"#),
        ("hatch", #"indie|altern\w*"#),
        ("slant", #"rock\w*"#),
        ("echo", #"reggae|reggaeton|dub|ska|dancehall|dembow"#),
        ("ball", #"disco"#),
        ("swirl", #"trance|psy\w*|goa|soul|funk\w*|motown|rnb|r b|rhythm and blues"#),
        ("step", #"electro|electronic\w*|synth\w*|idm|experimental|new wave|industrial"#),
        ("beat", #"\w*house|techno|\w*dance|edm|club|dj|minimal"#),
        ("glow", #"ambient|chill\w*|lounge|downtempo|new age|relax\w*|easy|smooth|meditat\w*|nature"#),
        ("staff", #"classical|klassi\w*|clasica|classique|opera|symphon\w*|orchestr\w*|baroque|piano|instrumental"#),
        ("hills", #"folk|country|bluegrass|americana|acoustic|celtic|singer"#),
        ("sway", #"salsa|latin\w*|cumbia|banda|gruper\w*|bachata|merengue|samba|sertanejo|tropical|norten\w*|rancher\w*|mexican\w*|mpb|forro|tango|flamenco|afro\w*|vallenato"#),
        ("weave", #"world|schlager|manele|popular\w*|ethnic|bollywood|balkan|traditional|folclor\w*|mundo"#),
        ("disc", #"oldies|classics?|clasicos?|retro|vinyl|gold|nostalg\w*|old time|recuerdo"#),
        ("burst", #"\w*hits?|top|charts?|exitos|contemporary|chr"#),
        ("rings", #"\w*pop"#),
        ("sends", #"local|public|community|regional|city|ciudad"#)
    ].map { ($0.0, Rx(" (?:" + $0.1 + ") ")) }
    static let topicField = [
        "news": "print", "talk": "turns", "sports": "lanes", "sport": "lanes", "kids": "blocks", "children": "blocks", 
        "comedy": "slip", "religious": "arches", "christian": "arches", "gospel": "arches", "islam": "star", 
        "culture": "fade", "public radio": "sends", "community": "meet", "community radio": "meet", 
        "college": "stairs", "university": "stairs", "education": "stairs", "information": "code", "weather": "isobar", 
        "traffic": "flow", "politics": "house", "spoken word": "voice", "local news": "spot"]
    static let moodSpeed: [String: Double] = [
        "sleep": 1.3, "meditation": 1.6, "calm": 2, "relax": 2.2, "relaxing": 2.2, "chill": 2.8, "chillout": 2.6, 
        "chill out": 2.6, "smooth": 3, "easy listening": 3, "mellow": 2.4, "romantic": 3.4, "love": 3.8, "focus": 5, 
        "study": 4.6, "feel good": 6, "happy": 6.5, "energy": 9, "workout": 10, "party": 8]
    static let glyph = [
        "spanish": "ñ", "german": "ß", "french": "ç", "english": "th", "portuguese": "ã", "italian": "è", 
        "russian": "Я", "arabic": "ع", "japanese": "あ", "chinese": "中", "mandarin": "中", "korean": "한", "hindi": "अ", 
        "greek": "Ω", "turkish": "ğ", "polish": "ł", "czech": "ř", "romanian": "ț", "hungarian": "ő", "swedish": "å", 
        "danish": "ø", "norwegian": "ø", "dutch": "ij", "finnish": "ä", "ukrainian": "ї", "hebrew": "א", "thai": "ก", 
        "catalan": "l·l", "basque": "tx", "tamil": "அ", "persian": "پ", "urdu": "ے", "bulgarian": "Ж", "serbian": "Ђ", 
        "croatian": "đ", "slovak": "ľ", "slovenian": "š", "vietnamese": "ơ", "icelandic": "þ", "estonian": "õ", 
        "latvian": "ā", "lithuanian": "ė", "macedonian": "ѓ"]
    static let glyphWord: [(String, Rx)] = [
        ("ñ", #"espan\w*|castell\w*|castil\w*|mexic\w*"#),
        ("ã", #"portug\w*|brasil\w*|brazil\w*"#),
        ("ß", #"deut\w*"#),
        ("ç", #"franc\w*"#),
        ("ț", #"roman\w*"#),
        ("Я", #"rus|русскии|русский"#),
        ("ع", #"عربي|العربية"#),
        ("ğ", #"turk\w*"#),
        ("ø", #"norsk|dansk"#),
        ("ij", #"flemish|nederlands"#)
    ].map { ($0.0, Rx(" (?:" + $0.1 + ") ")) }
}
