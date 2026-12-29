import Foundation

// Stable English keys, then German, French, Russian and Ukrainian.
private let lexicon: [String: [String]] = {
    let source = """
        Pair this Kindle?|Diesen Kindle koppeln?|Associer cette Kindle ?|Привязать этот Kindle?|Прив’язати цей Kindle?
        Pair|Koppeln|Associer|Привязать|Прив’язати
        Pending books will be sent to this device.|Ausstehende Bücher werden an dieses Gerät gesendet.|Les livres en attente seront envoyés à cet appareil.|Книги из очереди будут отправлены на это устройство.|Книги з черги буде надіслано на цей пристрій.
        Clear search|Suche löschen|Effacer la recherche|Очистить поиск|Очистити пошук
        Yellow|Gelb|Jaune|Жёлтый|Жовтий
        Mint|Mintgrün|Menthe|Мятный|М’ятний
        Blue|Blau|Bleu|Голубой|Блакитний
        Pink|Rosa|Rose|Розовый|Рожевий
        Purple|Violett|Violet|Фиолетовый|Фіолетовий
        Back|Zurück|Retour|Назад|Назад
        Sent to Kindle|An Kindle gesendet|Envoyé à la Kindle|Отправлено|Надіслано
        Send again|Erneut senden|Renvoyer|Отправить ещё раз|Надіслати ще раз
        Last scan|Letzte Prüfung|Dernière analyse|Последняя проверка|Остання перевірка
        Remove from queue|Aus Warteschlange entfernen|Retirer de la file|Убрать из очереди|Вилучити з черги
        Sections|Rubriken|Rubriques|Разделы|Розділи
        Sources|Quellen|Sources|Источники|Джерела
        Search this page|Auf dieser Seite suchen|Rechercher sur cette page|Поиск на странице|Пошук на сторінці
        Popular|Beliebt|Populaires|Популярное|Популярне
        Latest|Neuheiten|Nouveautés|Новинки|Новинки
        Random|Zufall|Au hasard|Случайная подборка|Випадкова добірка
        Add to library|Zur Bibliothek hinzufügen|Ajouter à la bibliothèque|Добавить в библиотеку|Додати до бібліотеки
        Reset filters|Filter zurücksetzen|Réinitialiser les filtres|Сбросить фильтры|Скинути фільтри
        Expanded|Erweitert|Développé|Развёрнуто|Розгорнуто
        Collapsed|Reduziert|Réduit|Свёрнуто|Згорнуто
        Authors|Autoren|Auteurs|Авторы|Автори
        Genres|Genres|Genres|Жанры|Жанри
        Formats|Formate|Formats|Форматы|Формати
        Book series|Buchreihen|Séries|Серии|Серії
        Categories|Kategorien|Catégories|Категории|Категорії
        Show sidebar|Seitenleiste einblenden|Afficher la barre latérale|Показать боковую панель|Показати бічну панель
        Hide sidebar|Seitenleiste ausblenden|Masquer la barre latérale|Скрыть боковую панель|Сховати бічну панель
        Visual style|Erscheinungsbild|Style visuel|Оформление|Оформлення
        Preview styles|Stile abspielen|Aperçu des styles|Автопоказ стилей|Автопоказ стилів
        Pause|Pause|Pause|Пауза|Пауза
        Use this style|Stil übernehmen|Utiliser ce style|Выбрать стиль|Вибрати стиль
        Orbit|Umlaufbahn|Orbite|Орбита|Орбіта
        Ink|Tusche|Encre|Тушь|Туш
        Harvest|Ernte|Moisson|Жатва|Жнива
        Arcade|Arcade|Arcade|Аркада|Аркада
        Tide|Gezeiten|Marée|Прилив|Приплив
        Nuit’s Sky|Nuits Himmel|Ciel de Nout|Небо Нуит|Небо Нуїт
        Pines|Kiefern|Pins|Сосны|Сосни
        Zoom in|Vergrößern|Agrandir|Увеличить|Збільшити
        Zoom out|Verkleinern|Réduire|Уменьшить|Зменшити
        Grid view|Rasteransicht|Vue en grille|Показать сеткой|Показати сіткою
        List view|Listenansicht|Vue en liste|Показать списком|Показати списком
        Sort and filter|Sortieren und filtern|Trier et filtrer|Сортировка и фильтры|Сортування й фільтри
        Library|Bibliothek|Bibliothèque|Библиотека|Бібліотека
        Notebook|Notizbuch|Carnet|Блокнот|Нотатник
        Catalogs|Kataloge|Catalogues|Каталоги|Каталоги
        Choose a language|Sprache wählen|Choisissez la langue|Выберите язык|Виберіть мову
        A place for your books|Ein Ort für deine Bücher|Un écrin pour vos livres|Дом для ваших книг|Дім для ваших книг
        Welcome to Librune|Willkommen bei Librune|Bienvenue dans Librune|Добро пожаловать в Librune|Вітаємо в Librune
        Continue|Weiter|Continuer|Продолжить|Продовжити
        Continue reading|Weiterlesen|Reprendre la lecture|Продолжить чтение|Продовжити читання
        Latest addition|Zuletzt hinzugefügt|Dernier ajout|Последнее добавление|Останнє додавання
        Read|Lesen|Lire|Читать|Читати
        Add books|Bücher hinzufügen|Ajouter des livres|Добавить книги|Додати книги
        Add folder|Ordner hinzufügen|Ajouter un dossier|Добавить папку|Додати папку
        Import|Importieren|Importer|Импорт|Імпорт
        Added|Hinzugefügt|Ajouts|Добавлено|Додано
        All books|Alle Bücher|Tous les livres|Все книги|Усі книги
        All formats|Alle Formate|Tous les formats|Все форматы|Усі формати
        All colors|Alle Farben|Toutes les couleurs|Все цвета|Усі кольори
        All tags|Alle Tags|Toutes les étiquettes|Все метки|Усі мітки
        Already in library|Bereits vorhanden|Déjà dans la bibliothèque|Уже в библиотеке|Уже в бібліотеці
        Apply|Anwenden|Appliquer|Применить|Застосувати
        Apply changes?|Änderungen übernehmen?|Appliquer les modifications ?|Применить изменения?|Застосувати зміни?
        Author|Autor|Auteur|Автор|Автор
        Backup|Sicherung|Sauvegarde|Резервная копия|Резервна копія
        Save changes to this book?|Änderungen an diesem Buch sichern?|Enregistrer les modifications de ce livre ?|Сохранить изменения в карточке книги?|Зберегти зміни в картці книги?
        Discard changes|Änderungen verwerfen|Ignorer les modifications|Не сохранять|Не зберігати
        Close|Schließen|Fermer|Закрыть|Закрити
        Book details|Buchdetails|Fiche du livre|О книге|Про книгу
        Cancel|Abbrechen|Annuler|Отмена|Скасувати
        Cannot read this file|Datei nicht lesbar|Fichier illisible|Не удалось прочитать файл|Не вдалося прочитати файл
        Change cover|Cover ändern|Changer la couverture|Заменить обложку|Змінити обкладинку
        Connect Kindle|Kindle verbinden|Connecter la Kindle|Подключить Kindle|Підключити Kindle
        Connect and unlock your Kindle|Kindle anschließen und entsperren|Branchez et déverrouillez votre Kindle|Подключите Kindle по USB и разблокируйте его|Підключіть Kindle через USB і розблокуйте його
        Cannot read the documents folder. Unlock your Kindle and try again.|Der Ordner „documents“ ist nicht lesbar. Entsperre deinen Kindle und versuche es erneut.|Impossible de lire le dossier « documents ». Déverrouillez votre Kindle et réessayez.|Не удалось прочитать папку documents. Разблокируйте Kindle и повторите попытку.|Не вдалося прочитати папку documents. Розблокуйте Kindle і спробуйте ще раз.
        Cannot open the USB connection. Close other apps using your Kindle and try again.|USB-Verbindung fehlgeschlagen. Schließe andere Apps, die auf deinen Kindle zugreifen, und versuche es erneut.|Connexion USB impossible. Fermez les autres applications qui utilisent votre Kindle et réessayez.|Не удалось подключиться по USB. Закройте другие приложения, которые используют Kindle, и повторите попытку.|Не вдалося підключитися через USB. Закрийте інші програми, які використовують Kindle, і спробуйте ще раз.
        Could not identify this Kindle. Reconnect it by USB and try again.|Dieser Kindle konnte nicht identifiziert werden. Schließe ihn erneut per USB an und versuche es noch einmal.|Impossible d’identifier ce Kindle. Rebranchez-le en USB et réessayez.|Не удалось определить серийный номер Kindle. Переподключите его по USB и повторите попытку.|Не вдалося визначити серійний номер Kindle. Перепідключіть його через USB і спробуйте ще раз.
        Another Kindle is paired|Ein anderer Kindle ist gekoppelt|Une autre Kindle est associée|Привязан другой Kindle|Підключено інший Kindle
        Check the Kindle connection|Kindle-Verbindung prüfen|Vérifiez la connexion de la Kindle|Проверьте подключение Kindle|Перевірте підключення Kindle
        Conversion failed|Konvertierung fehlgeschlagen|Échec de la conversion|Ошибка преобразования|Помилка перетворення
        Converter unavailable|Konverter nicht verfügbar|Convertisseur indisponible|Конвертер недоступен|Конвертер недоступний
        Converting|Konvertieren|Conversion|Преобразование|Перетворення
        Copy|Kopieren|Copier|Копировать|Копіювати
        Date added|Hinzugefügt am|Date d’ajout|Дата добавления|Дата додавання
        Delete|Löschen|Supprimer|Удалить|Видалити
        Delete this note?|Notiz löschen?|Supprimer cette note ?|Удалить заметку?|Видалити нотатку?
        Disconnect|Trennen|Déconnecter|Отключить|Від’єднати
        Connected|Verbunden|Connectée|Подключён|Підключено
        Connecting…|Verbinden…|Connexion…|Подключение…|Підключення…
        Disconnected|Getrennt|Déconnectée|Не подключён|Не підключено
        Done|Fertig|Terminé|Готово|Готово
        Download failed|Download fehlgeschlagen|Échec du téléchargement|Ошибка загрузки|Помилка завантаження
        Downloading|Laden|Téléchargement|Загрузка|Завантаження
        Drop books or folders here|Bücher oder Ordner hier ablegen|Déposez des livres ou des dossiers ici|Перетащите сюда книги или папки|Перетягніть сюди книги або папки
        Duplicates|Duplikate|Doublons|Дубликаты|Дублікати
        EPUB format|EPUB-Zielformat|Format pour EPUB|Отправлять EPUB как|Надсилати EPUB як
        Enter an HTTPS address|HTTPS-Adresse eingeben|Saisissez une adresse HTTPS|Введите HTTPS-адрес|Введіть HTTPS-адресу
        Export|Exportieren|Exporter|Экспорт|Експорт
        Export ZIP|ZIP erstellen|Exporter en ZIP|Сохранить ZIP|Зберегти ZIP
        Favorites|Favoriten|Favoris|Избранное|Обране
        File already exists|Datei bereits vorhanden|Fichier déjà présent|Файл уже существует|Файл уже існує
        Edit note|Notiz bearbeiten|Modifier la note|Изменить заметку|Редагувати нотатку
        Find|Suchen|Rechercher|Найти|Знайти
        Find metadata|Metadaten suchen|Chercher les métadonnées|Найти сведения|Знайти відомості
        Forget Kindle|Kindle vergessen|Oublier la Kindle|Забыть Kindle|Забути Kindle
        Format|Format|Format|Формат|Формат
        General|Allgemein|Général|Основные|Загальні
        Genre|Genre|Genre|Жанр|Жанр
        Import Kindle notes|Kindle-Notizen importieren|Importer les notes Kindle|Импорт заметок Kindle|Імпорт нотаток Kindle
        Import local copies. Your originals stay untouched.|Lokale Kopien importieren. Die Originale bleiben unverändert.|Importez des copies locales. Vos originaux restent intacts.|Книги копируются на этот Mac. Оригиналы не меняются.|Книги копіюються на цей Mac. Оригінали не змінюються.
        Importing|Import|Importation|Импорт|Імпорт
        New books in these folders and their subfolders are copied to the library automatically. Removing a folder stops future imports.|Neue Bücher in diesen Ordnern und ihren Unterordnern werden automatisch in die Bibliothek kopiert. Entferne einen Ordner, um den Import zu beenden.|Les nouveaux livres de ces dossiers et de leurs sous-dossiers sont automatiquement copiés dans la bibliothèque. Retirez un dossier pour arrêter son importation.|Новые книги из этих папок и подпапок автоматически копируются в библиотеку. Чтобы остановить импорт, уберите папку из списка.|Нові книги з цих папок і підпапок автоматично копіюються до бібліотеки. Щоб зупинити імпорт, вилучіть папку зі списку.
        Invalid backup|Ungültige Sicherung|Sauvegarde invalide|Неверный формат резервной копии|Хибний формат резервної копії
        KFX is newer. Both formats use the bundled boko converter on this Mac, including queued sends.|KFX ist neuer. Auch für die Warteschlange konvertiert das integrierte boko lokal in beide Formate.|KFX est plus récent. Le convertisseur intégré boko traite les deux formats sur ce Mac, y compris les envois en attente.|KFX — более современный формат. Встроенный boko преобразует книги на этом Mac в оба формата, в том числе при отправке из очереди.|KFX — сучасніший формат. Вбудований boko перетворює книги на цьому Mac на обидва формати, зокрема під час надсилання з черги.
        Language|Sprache|Langue|Язык|Мова
        Looking for Kindle|Kindle wird gesucht|Recherche de la Kindle|Поиск Kindle|Пошук Kindle
        MTP unavailable|MTP nicht verfügbar|MTP indisponible|MTP недоступен|MTP недоступний
        Move to trash|In den Papierkorb|À la corbeille|В корзину|До смітника
        New note|Neue Notiz|Nouvelle note|Новая заметка|Нова нотатка
        Previous|Zurück|Précédent|Назад|Назад
        Next|Weiter|Suivant|Дальше|Далі
        Reading position|Leseposition|Position de lecture|Позиция в книге|Позиція в книзі
        Next page|Nächste Seite|Page suivante|Дальше|Далі
        My Clippings.txt was not found on this Kindle.|Auf diesem Kindle wurde „My Clippings.txt“ nicht gefunden.|Le fichier « My Clippings.txt » est introuvable sur cette Kindle.|На Kindle нет файла заметок My Clippings.txt.|На Kindle немає файлу нотаток My Clippings.txt.
        Could not read My Clippings.txt.|„My Clippings.txt“ konnte nicht gelesen werden.|Impossible de lire le fichier « My Clippings.txt ».|Не удалось прочитать файл My Clippings.txt.|Не вдалося прочитати файл My Clippings.txt.
        No new Kindle notes|Keine neuen Kindle-Notizen|Aucune nouvelle note Kindle|На Kindle нет новых заметок|На Kindle немає нових нотаток
        No notes|Keine Notizen|Aucune note|Заметок пока нет|Нотаток поки немає
        No results|Keine Treffer|Aucun résultat|Ничего не найдено|Нічого не знайдено
        No supported books|Keine unterstützten Bücher|Aucun livre compatible|Нет книг поддерживаемых форматов|Немає книг підтримуваних форматів
        Nothing queued|Warteschlange leer|File vide|Очередь пуста|Черга порожня
        Applies to the next send, including queued books.|Gilt für die nächste Übertragung, auch für Bücher in der Warteschlange.|S’applique au prochain envoi, y compris aux livres en attente.|Применяется при следующей отправке, в том числе к книгам в очереди.|Застосовується під час наступного надсилання, зокрема до книжок у черзі.
        No books found in documents.|Keine Bücher im Ordner documents gefunden.|Aucun livre trouvé dans le dossier documents.|В папке documents нет книг.|У папці documents немає книжок.
        On Kindle|Auf dem Kindle|Sur la Kindle|На Kindle|На Kindle
        Only the ISBN or the title and author are shared with Open Library when you search.|Bei der Suche erhält Open Library nur die ISBN oder Titel und Autor.|La recherche transmet à Open Library uniquement l’ISBN ou le titre et l’auteur.|При поиске в Open Library отправляется только ISBN или название и автор.|Під час пошуку до Open Library надсилається лише ISBN або назва й автор.
        Page|Seite|Page|Страница|Сторінка
        Part|Teil|Partie|Часть|Частина
        Preparing|Vorbereitung|Préparation|Подготовка|Підготовка
        Public OPDS catalogs. Open a catalog to connect.|Öffentliche OPDS-Kataloge. Verbindung erst beim Öffnen.|Catalogues OPDS publics. La connexion se fait à l’ouverture.|Публичные каталоги OPDS. Подключение только при открытии каталога.|Публічні каталоги OPDS. Підключення лише під час відкриття каталогу.
        Publisher|Verlag|Éditeur|Издательство|Видавництво
        Queued|Eingereiht|En attente|В очереди|У черзі
        Reading|In Arbeit|En cours|Читаю|Читаю
        Recent|Neu|Récents|Недавние|Нещодавні
        Refresh|Aktualisieren|Actualiser|Обновить|Оновити
        Remove|Entfernen|Retirer|Убрать|Прибрати
        Rescan|Neu einlesen|Réanalyser|Обновить папки|Оновити папки
        Restore|Wiederherstellen|Restaurer|Восстановить|Відновити
        Restore merges missing books and notes without replacing current entries.|Fehlende Bücher und Notizen werden ergänzt. Bestehende Einträge bleiben erhalten.|La restauration ajoute les livres et notes manquants sans écraser les données actuelles.|При восстановлении добавляются недостающие книги и заметки. Текущие записи сохраняются.|Під час відновлення додаються відсутні книги й нотатки. Поточні записи зберігаються.
        Retry|Erneut versuchen|Réessayer|Повторить|Спробувати ще
        Save|Sichern|Enregistrer|Сохранить|Зберегти
        Search books|Bücher suchen|Rechercher|Поиск книг|Пошук книг
        Search inside books|Buchtexte durchsuchen|Rechercher dans les livres|Искать по тексту книг|Шукати в тексті книг
        Search notes|Notizen suchen|Chercher des notes|Поиск заметок|Пошук нотаток
        Select|Auswählen|Sélectionner|Выбрать|Вибрати
        Select a passage while reading or import notes from your Kindle.|Wähle beim Lesen eine Passage aus oder importiere Kindle-Notizen.|Sélectionnez un passage pendant la lecture ou importez les notes de votre Kindle.|Выделите отрывок при чтении или импортируйте заметки с Kindle.|Виділіть уривок під час читання або імпортуйте нотатки з Kindle.
        Select all|Alle auswählen|Tout sélectionner|Выбрать все|Вибрати все
        Send queue|Warteschlange|File d’envoi|Очередь отправки|Черга надсилання
        Send queued books on reconnect|Beim Verbinden automatisch senden|Envoyer à la reconnexion|Отправлять очередь при подключении|Надсилати з черги після підключення
        Send to Kindle|An Kindle senden|Envoyer à la Kindle|Отправить на Kindle|Надіслати на Kindle
        Sending|Senden|Envoi|Отправка|Надсилання
        Sent|Gesendet|Envoyés|Отправленные|Надіслані
        Separate tags with commas|Tags durch Kommas trennen|Séparez les étiquettes par des virgules|Разделяйте метки запятыми|Розділяйте мітки комами
        Suggest tags|Tags vorschlagen|Suggérer des étiquettes|Предложить метки|Запропонувати мітки
        Apple Intelligence uses book details and a short excerpt when available, on this Mac.|Apple Intelligence analysiert Buchdaten und, falls verfügbar, einen kurzen Auszug auf diesem Mac.|Apple Intelligence analyse les données du livre et, si possible, un court extrait sur ce Mac.|Apple Intelligence анализирует сведения о книге и, если доступен, короткий отрывок на этом Mac.|Apple Intelligence аналізує відомості про книгу та, за наявності, короткий уривок на цьому Mac.
        The Apple model is not ready. Try again later.|Das Apple-Modell ist noch nicht bereit. Versuche es später erneut.|Le modèle d’Apple n’est pas encore prêt. Réessayez plus tard.|Модель Apple пока не готова. Попробуйте позже.|Модель Apple ще не готова. Спробуйте пізніше.
        Turn on Apple Intelligence in System Settings.|Aktiviere Apple Intelligence in den Systemeinstellungen.|Activez Apple Intelligence dans Réglages Système.|Включите Apple Intelligence в системных настройках.|Увімкніть Apple Intelligence у Системних параметрах.
        Apple Intelligence is unavailable on this Mac.|Apple Intelligence ist auf diesem Mac nicht verfügbar.|Apple Intelligence est indisponible sur ce Mac.|На этом Mac недоступна Apple Intelligence.|На цьому Mac недоступна Apple Intelligence.
        Tag suggestions require macOS 26 or later.|Tag-Vorschläge erfordern macOS 26 oder neuer.|Les suggestions nécessitent macOS 26 ou une version ultérieure.|Для подбора меток нужна macOS 26 или новее.|Для добору міток потрібна macOS 26 або новіша.
        Apple Intelligence cannot process this language.|Apple Intelligence unterstützt diese Sprache nicht.|Apple Intelligence ne prend pas en charge cette langue.|Apple Intelligence не поддерживает этот язык.|Apple Intelligence не підтримує цю мову.
        Could not suggest tags for this book. Try again.|Für dieses Buch konnten keine Tags vorgeschlagen werden. Versuche es erneut.|Impossible de suggérer des étiquettes pour ce livre. Réessayez.|Не удалось подобрать метки для книги. Попробуйте ещё раз.|Не вдалося дібрати мітки для книги. Спробуйте ще раз.
        No new tags found.|Keine neuen Tags gefunden.|Aucune nouvelle étiquette trouvée.|Новых меток нет.|Нових міток немає.
        Sepia|Sepia|Sépia|Сепия|Сепія
        Series|Reihe|Série|Серия|Серія
        Settings|Einstellungen|Réglages|Настройки|Налаштування
        Show in Finder|Im Finder zeigen|Afficher dans le Finder|Показать в Finder|Показати у Finder
        Sort|Sortieren|Trier|Сортировка|Сортування
        Tags|Tags|Étiquettes|Метки|Мітки
        Text size|Schriftgröße|Taille du texte|Размер текста|Розмір тексту
        Title|Titel|Titre|Название|Назва
        Topic|Thema|Thème|Тема|Тема
        Transfer failed|Übertragung fehlgeschlagen|Échec du transfert|Ошибка передачи|Помилка передавання
        Trash|Papierkorb|Corbeille|Корзина|Смітник
        Unknown author|Unbekannter Autor|Auteur inconnu|Автор неизвестен|Автор невідомий
        View|Ansicht|Affichage|Вид|Вигляд
        Add catalog|Katalog hinzufügen|Ajouter un catalogue|Добавить каталог|Додати каталог
        """
    return Dictionary(
        uniqueKeysWithValues: source.split(separator: "\n").map {
            let row = $0.components(separatedBy: "|")
            precondition(row.count == 5)
            return (row[0], row)
        })
}()

func word(_ key: String, _ language: String) -> String {
    guard let i = ["en", "de", "fr", "ru", "uk"].firstIndex(of: language), let row = lexicon[key] else { return key }
    return row[i]
}
func L(_ key: String) -> String {
    word(key, UserDefaults.standard.string(forKey: "papyroLocale") ?? "en")
}
