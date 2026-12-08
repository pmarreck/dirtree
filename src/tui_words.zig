const std = @import("std");
const i18n = @import("i18n/mod.zig");
const screen = @import("tui_view.zig");

const Words = struct {
    hide: []const u8,
    open: []const u8,
    close: []const u8,
    return_path: []const u8,
    no_entries: []const u8,
    terminal_error: []const u8,
    save_error: []const u8,
    open_error: []const u8,

    pub fn labels(self: Words) screen.Labels {
        return .{ .actions = .{ self.hide, self.open, self.close, self.return_path }, .no_entries = self.no_entries, .rtl = i18n.isRtl(i18n.getLocale()) };
    }
};

fn row(comptime fields: [8][]const u8) Words {
    return .{ .hide = fields[0], .open = fields[1], .close = fields[2], .return_path = fields[3], .no_entries = fields[4], .terminal_error = fields[5], .save_error = fields[6], .open_error = fields[7] };
}

fn lookup(locale: i18n.Locale) Words {
    return switch (locale) {
        .en => row(.{ "Hide", "Open", "Close", "Return this path", "No visible entries", "A compatible terminal is required", "Could not save the view", "Could not open the file" }),
        .am => row(.{ "ደብቅ", "ክፈት", "ዝጋ", "ይህን ዱካ መልስ", "የሚታዩ ንጥሎች የሉም", "ተስማሚ ተርሚናል ያስፈልጋል", "እይታውን ማስቀመጥ አልተቻለም", "ፋይሉን መክፈት አልተቻለም" }),
        .ar => row(.{ "إخفاء", "فتح", "إغلاق", "إرجاع هذا المسار", "لا توجد عناصر ظاهرة", "يلزم طرفية متوافقة", "تعذر حفظ العرض", "تعذر فتح الملف" }),
        .az => row(.{ "Gizlət", "Aç", "Bağla", "Bu yolu qaytar", "Görünən element yoxdur", "Uyğun terminal tələb olunur", "Görünüşü saxlamaq olmadı", "Faylı açmaq olmadı" }),
        .bg => row(.{ "Скриване", "Отваряне", "Затваряне", "Връщане на този път", "Няма видими елементи", "Изисква се съвместим терминал", "Изгледът не може да се запази", "Файлът не може да се отвори" }),
        .bn => row(.{ "লুকান", "খুলুন", "বন্ধ করুন", "এই পাথটি ফেরত দিন", "দৃশ্যমান কোনো আইটেম নেই", "একটি সামঞ্জস্যপূর্ণ টার্মিনাল প্রয়োজন", "ভিউ সংরক্ষণ করা যায়নি", "ফাইল খোলা যায়নি" }),
        .bs => row(.{ "Sakrij", "Otvori", "Zatvori", "Vrati ovu putanju", "Nema vidljivih stavki", "Potreban je kompatibilan terminal", "Prikaz nije sačuvan", "Datoteka se nije mogla otvoriti" }),
        .da => row(.{ "Skjul", "Åbn", "Luk", "Returnér denne sti", "Ingen synlige elementer", "En kompatibel terminal er påkrævet", "Visningen kunne ikke gemmes", "Filen kunne ikke åbnes" }),
        .de => row(.{ "Ausblenden", "Öffnen", "Schließen", "Diesen Pfad ausgeben", "Keine sichtbaren Einträge", "Ein kompatibles Terminal ist erforderlich", "Ansicht konnte nicht gespeichert werden", "Datei konnte nicht geöffnet werden" }),
        .el => row(.{ "Απόκρυψη", "Άνοιγμα", "Κλείσιμο", "Επιστροφή αυτής της διαδρομής", "Δεν υπάρχουν ορατά στοιχεία", "Απαιτείται συμβατό τερματικό", "Δεν ήταν δυνατή η αποθήκευση της προβολής", "Δεν ήταν δυνατό το άνοιγμα του αρχείου" }),
        .es => row(.{ "Ocultar", "Abrir", "Cerrar", "Devolver esta ruta", "No hay elementos visibles", "Se necesita un terminal compatible", "No se pudo guardar la vista", "No se pudo abrir el archivo" }),
        .fa => row(.{ "پنهان کردن", "باز کردن", "بستن", "بازگرداندن این مسیر", "مورد قابل نمایشی نیست", "یک پایانهٔ سازگار لازم است", "ذخیرهٔ نما ممکن نبود", "باز کردن پرونده ممکن نبود" }),
        .fi => row(.{ "Piilota", "Avaa", "Sulje", "Palauta tämä polku", "Ei näkyviä kohteita", "Tarvitaan yhteensopiva pääte", "Näkymää ei voitu tallentaa", "Tiedostoa ei voitu avata" }),
        .fil => row(.{ "Itago", "Buksan", "Isara", "Ibalik ang landas na ito", "Walang nakikitang item", "Kailangan ng katugmang terminal", "Hindi nai-save ang view", "Hindi mabuksan ang file" }),
        .fr => row(.{ "Masquer", "Ouvrir", "Fermer", "Renvoyer ce chemin", "Aucun élément visible", "Un terminal compatible est requis", "Impossible d’enregistrer la vue", "Impossible d’ouvrir le fichier" }),
        .ha => row(.{ "Ɓoye", "Buɗe", "Rufe", "Mayar da wannan hanya", "Babu abubuwan da ake gani", "Ana buƙatar tashar da ta dace", "An kasa adana nuni", "An kasa buɗe fayil" }),
        .he => row(.{ "הסתרה", "פתיחה", "סגירה", "החזרת נתיב זה", "אין פריטים גלויים", "נדרש מסוף תואם", "לא ניתן לשמור את התצוגה", "לא ניתן לפתוח את הקובץ" }),
        .hi => row(.{ "छिपाएँ", "खोलें", "बंद करें", "यह पथ लौटाएँ", "कोई दृश्यमान प्रविष्टि नहीं", "संगत टर्मिनल आवश्यक है", "दृश्य सहेजा नहीं जा सका", "फ़ाइल खोली नहीं जा सकी" }),
        .hr => row(.{ "Sakrij", "Otvori", "Zatvori", "Vrati ovu putanju", "Nema vidljivih stavki", "Potreban je kompatibilan terminal", "Prikaz nije spremljen", "Datoteka se nije mogla otvoriti" }),
        .hu => row(.{ "Elrejtés", "Megnyitás", "Bezárás", "Az útvonal visszaadása", "Nincsenek látható elemek", "Kompatibilis terminál szükséges", "A nézet nem menthető", "A fájl nem nyitható meg" }),
        .id => row(.{ "Sembunyikan", "Buka", "Tutup", "Kembalikan jalur ini", "Tidak ada entri yang terlihat", "Terminal yang kompatibel diperlukan", "Tampilan tidak dapat disimpan", "Berkas tidak dapat dibuka" }),
        .ig => row(.{ "Zoo", "Mepee", "Mechie", "Weghachite ụzọ a", "Enweghị ihe a na-ahụ anya", "A chọrọ ọnụ njedebe dakọtara", "Enweghị ike ịchekwa nlele a", "Enweghị ike imepe faịlụ ahụ" }),
        .is => row(.{ "Fela", "Opna", "Loka", "Skila þessari slóð", "Engin sýnileg atriði", "Samhæfður skjáhermir er nauðsynlegur", "Ekki tókst að vista yfirlitið", "Ekki tókst að opna skrána" }),
        .it => row(.{ "Nascondi", "Apri", "Chiudi", "Restituisci questo percorso", "Nessun elemento visibile", "È necessario un terminale compatibile", "Impossibile salvare la vista", "Impossibile aprire il file" }),
        .ja => row(.{ "非表示", "開く", "閉じる", "このパスを返す", "表示できる項目がありません", "対応する端末が必要です", "表示設定を保存できませんでした", "ファイルを開けませんでした" }),
        .km => row(.{ "លាក់", "បើក", "បិទ", "ត្រឡប់ផ្លូវនេះ", "គ្មានធាតុដែលអាចមើលឃើញ", "ត្រូវការស្ថានីយដែលត្រូវគ្នា", "មិនអាចរក្សាទុកទិដ្ឋភាពបានទេ", "មិនអាចបើកឯកសារបានទេ" }),
        .ko => row(.{ "숨기기", "열기", "닫기", "이 경로 반환", "표시할 항목 없음", "호환 터미널이 필요합니다", "보기를 저장할 수 없습니다", "파일을 열 수 없습니다" }),
        .mk => row(.{ "Скриј", "Отвори", "Затвори", "Врати ја оваа патека", "Нема видливи ставки", "Потребен е компатибилен терминал", "Приказот не може да се зачува", "Датотеката не може да се отвори" }),
        .nb => row(.{ "Skjul", "Åpne", "Lukk", "Returner denne stien", "Ingen synlige elementer", "En kompatibel terminal kreves", "Kunne ikke lagre visningen", "Kunne ikke åpne filen" }),
        .nl => row(.{ "Verbergen", "Openen", "Sluiten", "Dit pad teruggeven", "Geen zichtbare items", "Een compatibele terminal is vereist", "Weergave kon niet worden opgeslagen", "Bestand kon niet worden geopend" }),
        .pa => row(.{ "ਲੁਕਾਓ", "ਖੋਲ੍ਹੋ", "ਬੰਦ ਕਰੋ", "ਇਹ ਮਾਰਗ ਵਾਪਸ ਦਿਓ", "ਕੋਈ ਦਿਖਣਯੋਗ ਐਂਟਰੀ ਨਹੀਂ", "ਅਨੁਕੂਲ ਟਰਮੀਨਲ ਦੀ ਲੋੜ ਹੈ", "ਦ੍ਰਿਸ਼ ਸੰਭਾਲਿਆ ਨਹੀਂ ਜਾ ਸਕਿਆ", "ਫਾਇਲ ਖੋਲ੍ਹੀ ਨਹੀਂ ਜਾ ਸਕੀ" }),
        .pl => row(.{ "Ukryj", "Otwórz", "Zamknij", "Zwróć tę ścieżkę", "Brak widocznych elementów", "Wymagany jest zgodny terminal", "Nie można zapisać widoku", "Nie można otworzyć pliku" }),
        .ps => row(.{ "پټول", "پرانیستل", "تړل", "دا لاره بېرته ورکړئ", "هیڅ ښکاره توکی نشته", "یو برابر ترمینل ته اړتیا ده", "لید خوندي نه شو", "دوتنه پرانیستل نه شوه" }),
        .pt_br => row(.{ "Ocultar", "Abrir", "Fechar", "Retornar este caminho", "Nenhum item visível", "É necessário um terminal compatível", "Não foi possível salvar a visualização", "Não foi possível abrir o arquivo" }),
        .ro => row(.{ "Ascunde", "Deschide", "Închide", "Returnează această cale", "Nu există elemente vizibile", "Este necesar un terminal compatibil", "Vizualizarea nu a putut fi salvată", "Fișierul nu a putut fi deschis" }),
        .ru => row(.{ "Скрыть", "Открыть", "Закрыть", "Вернуть этот путь", "Нет видимых элементов", "Требуется совместимый терминал", "Не удалось сохранить вид", "Не удалось открыть файл" }),
        .sl => row(.{ "Skrij", "Odpri", "Zapri", "Vrni to pot", "Ni vidnih vnosov", "Potreben je združljiv terminal", "Pogleda ni bilo mogoče shraniti", "Datoteke ni bilo mogoče odpreti" }),
        .sq => row(.{ "Fshih", "Hap", "Mbyll", "Kthe këtë shteg", "Nuk ka elemente të dukshme", "Kërkohet terminal i përputhshëm", "Pamja nuk mund të ruhej", "Skedari nuk mund të hapej" }),
        .sr => row(.{ "Сакриј", "Отвори", "Затвори", "Врати ову путању", "Нема видљивих ставки", "Потребан је компатибилан терминал", "Приказ није сачуван", "Датотека није отворена" }),
        .sv => row(.{ "Dölj", "Öppna", "Stäng", "Returnera den här sökvägen", "Inga synliga objekt", "En kompatibel terminal krävs", "Vyn kunde inte sparas", "Filen kunde inte öppnas" }),
        .sw => row(.{ "Ficha", "Fungua", "Funga", "Rudisha njia hii", "Hakuna vipengee vinavyoonekana", "Kituo patanifu kinahitajika", "Mwonekano haukuweza kuhifadhiwa", "Faili haikuweza kufunguliwa" }),
        .ta => row(.{ "மறை", "திற", "மூடு", "இந்தப் பாதையைத் திருப்பியளி", "காணக்கூடிய உருப்படிகள் இல்லை", "இணக்கமான முனையம் தேவை", "காட்சியைச் சேமிக்க முடியவில்லை", "கோப்பைத் திறக்க முடியவில்லை" }),
        .th => row(.{ "ซ่อน", "เปิด", "ปิด", "ส่งคืนพาธนี้", "ไม่มีรายการที่มองเห็นได้", "ต้องใช้เทอร์มินัลที่เข้ากันได้", "บันทึกมุมมองไม่ได้", "เปิดไฟล์ไม่ได้" }),
        .tr => row(.{ "Gizle", "Aç", "Kapat", "Bu yolu döndür", "Görünür öğe yok", "Uyumlu bir terminal gerekiyor", "Görünüm kaydedilemedi", "Dosya açılamadı" }),
        .uk => row(.{ "Приховати", "Відкрити", "Закрити", "Повернути цей шлях", "Немає видимих елементів", "Потрібен сумісний термінал", "Не вдалося зберегти вигляд", "Не вдалося відкрити файл" }),
        .ur => row(.{ "چھپائیں", "کھولیں", "بند کریں", "یہ راستہ واپس دیں", "کوئی دکھائی دینے والی شے نہیں", "ہم آہنگ ٹرمینل درکار ہے", "منظر محفوظ نہیں کیا جا سکا", "فائل نہیں کھولی جا سکی" }),
        .vi => row(.{ "Ẩn", "Mở", "Đóng", "Trả về đường dẫn này", "Không có mục nào hiển thị", "Cần có thiết bị đầu cuối tương thích", "Không thể lưu chế độ xem", "Không thể mở tệp" }),
        .yo => row(.{ "Fi pamọ́", "Ṣí", "Pa", "Dá ipa ọ̀nà yìí padà", "Kò sí ohun tó hàn", "A nílò tẹ́mínà tó báramu", "A kò lè fi ìwò pamọ́", "A kò lè ṣí fáìlì náà" }),
        .zh_hans => row(.{ "隐藏", "打开", "关闭", "返回此路径", "没有可见条目", "需要兼容的终端", "无法保存视图", "无法打开文件" }),
        .zh_hant => row(.{ "隱藏", "開啟", "關閉", "傳回此路徑", "沒有可見項目", "需要相容的終端機", "無法儲存檢視", "無法開啟檔案" }),
    };
}

pub fn current() Words {
    return lookup(i18n.getLocale());
}

pub const Error = enum { terminal_error, save_error, open_error };
pub fn errorText(buf: []u8, kind: Error, err: anyerror) []const u8 {
    const locale = i18n.getLocale();
    const language = lookup(locale);
    const english = lookup(.en);
    const msg = switch (kind) {
        inline else => |k| @field(language, @tagName(k)),
    };
    const original = switch (kind) {
        inline else => |k| @field(english, @tagName(k)),
    };
    if (locale == .en) return std.fmt.bufPrint(buf, "{s}: {s}", .{ msg, @errorName(err) }) catch msg;
    const ltr = if (i18n.isRtl(locale)) "\u{200e}" else "";
    return std.fmt.bufPrint(buf, "{s}: {s}{s} (search for: {s}){s}", .{ msg, ltr, @errorName(err), original, ltr }) catch msg;
}
