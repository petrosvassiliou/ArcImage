import Foundation

/// Runtime localization table supporting all 6 ArcImage languages (EN, DE, IT, FR, ES, EL).
public struct ArcStrings: Sendable {
    public let language: MacLanguage

    public init(language: MacLanguage) {
        self.language = language
    }

    public var appSubtitle: String {
        switch language {
        case .en: return "Native Archiver, File Browser & Batch Image Studio"
        case .de: return "Nativer Archivmanager, Dateibrowser & Bildstudio"
        case .it: return "Gestore Archivi, File Browser & Studio Immagini"
        case .fr: return "Gestionnaire d’archives, Fichiers & Studio d’images"
        case .es: return "Gestor de Archivos, Explorador y Estudio de Imagen"
        case .el: return "Διαχειριστής Αρχείων & Στούντιο Εικόνας"
        }
    }

    public func workspaceTitle(_ workspace: AppWorkspace) -> String {
        switch (workspace, language) {
        case (.files, .en): return "Files"
        case (.files, .de): return "Dateien"
        case (.files, .it): return "File"
        case (.files, .fr): return "Fichiers"
        case (.files, .es): return "Archivos"
        case (.files, .el): return "Αρχεία"

        case (.archiveManager, .en): return "Archive Manager"
        case (.archiveManager, .de): return "Archivmanager"
        case (.archiveManager, .it): return "Gestore Archivi"
        case (.archiveManager, .fr): return "Archives"
        case (.archiveManager, .es): return "Compresor"
        case (.archiveManager, .el): return "Συμπίεση"

        case (.imageStudio, .en): return "Image Studio"
        case (.imageStudio, .de): return "Bildstudio"
        case (.imageStudio, .it): return "Studio Immagini"
        case (.imageStudio, .fr): return "Studio d’images"
        case (.imageStudio, .es): return "Estudio de Imagen"
        case (.imageStudio, .el): return "Στούντιο Εικόνας"
        }
    }

    public func appearanceLabel(_ mode: MacAppearanceMode) -> String {
        switch (mode, language) {
        case (.light, .en): return "Light"
        case (.light, .de): return "Hell"
        case (.light, .it): return "Chiaro"
        case (.light, .fr): return "Clair"
        case (.light, .es): return "Claro"
        case (.light, .el): return "Φωτεινό"

        case (.dark, .en): return "Dark"
        case (.dark, .de): return "Dunkel"
        case (.dark, .it): return "Scuro"
        case (.dark, .fr): return "Sombre"
        case (.dark, .es): return "Oscuro"
        case (.dark, .el): return "Σκοτεινό"

        case (.system, .en): return "System"
        case (.system, .de): return "System"
        case (.system, .it): return "Sistema"
        case (.system, .fr): return "Système"
        case (.system, .es): return "Sistema"
        case (.system, .el): return "Σύστημα"
        }
    }

    public func quickLocationTitle(_ loc: MacQuickLocation) -> String {
        switch (loc, language) {
        case (.home, _): return FileManager.default.homeDirectoryForCurrentUser.lastPathComponent
        case (.desktop, .de): return "Schreibtisch"
        case (.desktop, .it): return "Scrivania"
        case (.desktop, .fr): return "Bureau"
        case (.desktop, .es): return "Escritorio"
        case (.desktop, .el): return "Επιφάνεια"
        case (.desktop, .en): return "Desktop"

        case (.downloads, .de): return "Downloads"
        case (.downloads, .it): return "Download"
        case (.downloads, .fr): return "Téléchargements"
        case (.downloads, .es): return "Descargas"
        case (.downloads, .el): return "Λήψεις"
        case (.downloads, .en): return "Downloads"

        case (.documents, .de): return "Dokumente"
        case (.documents, .it): return "Documenti"
        case (.documents, .fr): return "Documents"
        case (.documents, .es): return "Documentos"
        case (.documents, .el): return "Έγγραφα"
        case (.documents, .en): return "Documents"

        case (.pictures, .de): return "Bilder"
        case (.pictures, .it): return "Immagini"
        case (.pictures, .fr): return "Images"
        case (.pictures, .es): return "Imágenes"
        case (.pictures, .el): return "Εικόνες"
        case (.pictures, .en): return "Pictures"

        case (.movies, .de): return "Filme"
        case (.movies, .it): return "Filmati"
        case (.movies, .fr): return "Vidéos"
        case (.movies, .es): return "Películas"
        case (.movies, .el): return "Ταινίες"
        case (.movies, .en): return "Movies"

        case (.music, .de): return "Musik"
        case (.music, .it): return "Musica"
        case (.music, .fr): return "Musique"
        case (.music, .es): return "Música"
        case (.music, .el): return "Μουσική"
        case (.music, .en): return "Music"

        case (.applications, .de): return "Programme"
        case (.applications, .it): return "Applicazioni"
        case (.applications, .fr): return "Applications"
        case (.applications, .es): return "Aplicaciones"
        case (.applications, .el): return "Εφαρμογές"
        case (.applications, .en): return "Applications"

        case (.developer, _): return "Developer"
        }
    }

    public var revealInFinder: String {
        switch language {
        case .en: return "Show in Finder"
        case .de: return "Im Finder zeigen"
        case .it: return "Mostra nel Finder"
        case .fr: return "Afficher dans le Finder"
        case .es: return "Mostrar en el Finder"
        case .el: return "Εμφάνιση στο Finder"
        }
    }

    public var quickLook: String {
        switch language {
        case .en: return "Quick Look"
        case .de: return "Übersicht"
        case .it: return "Visualizzazione rapida"
        case .fr: return "Coup d’œil"
        case .es: return "Vista Rápida"
        case .el: return "Γρήγορη προβολή"
        }
    }

    public var moveToTrash: String {
        switch language {
        case .en: return "Move to Trash"
        case .de: return "In den Papierkorb legen"
        case .it: return "Sposta nel Cestino"
        case .fr: return "Placer dans la corbeille"
        case .es: return "Trasladar a la papelera"
        case .el: return "Μετακίνηση στον Κάδο"
        }
    }

    public var compressAction: String {
        switch language {
        case .en: return "Compress"
        case .de: return "Komprimieren"
        case .it: return "Comprimi"
        case .fr: return "Compresser"
        case .es: return "Comprimir"
        case .el: return "Συμπίεση"
        }
    }

    public var extractAllAction: String {
        switch language {
        case .en: return "Extract All"
        case .de: return "Alle entpacken"
        case .it: return "Estrai tutto"
        case .fr: return "Tout extraire"
        case .es: return "Extraer todo"
        case .el: return "Εξαγωγή όλων"
        }
    }

    public var createArchiveTab: String {
        switch language {
        case .en: return "Create Archive"
        case .de: return "Archiv erstellen"
        case .it: return "Crea Archivio"
        case .fr: return "Créer une archive"
        case .es: return "Crear archivo"
        case .el: return "Δημιουργία αρχείου"
        }
    }

    public var exploreArchiveTab: String {
        switch language {
        case .en: return "Explore Archive"
        case .de: return "Archiv öffnen"
        case .it: return "Esplora Archivio"
        case .fr: return "Explorer l’archive"
        case .es: return "Explorar archivo"
        case .el: return "Εξερεύνηση αρχείου"
        }
    }

    public var editImagesAction: String {
        switch language {
        case .en: return "Open in Image Studio"
        case .de: return "Im Bildstudio öffnen"
        case .it: return "Apri in Studio Immagini"
        case .fr: return "Ouvrir dans Studio d’images"
        case .es: return "Abrir en Estudio de Imagen"
        case .el: return "Άνοιγμα στο Στούντιο Εικόνας"
        }
    }

    public var searchPlaceholder: String {
        switch language {
        case .en: return "Search files…"
        case .de: return "Dateien suchen…"
        case .it: return "Cerca file…"
        case .fr: return "Rechercher…"
        case .es: return "Buscar archivos…"
        case .el: return "Αναζήτηση αρχείων…"
        }
    }

    public func convertImagesButton(_ count: Int) -> String {
        switch language {
        case .en: return "Convert \(count) Image\(count == 1 ? "" : "s")"
        case .de: return "\(count) Bild(er) konvertieren"
        case .it: return "Converti \(count) immagin\(count == 1 ? "e" : "i")"
        case .fr: return "Convertir \(count) image\(count == 1 ? "" : "s")"
        case .es: return "Convertir \(count) imagen\(count == 1 ? "" : "es")"
        case .el: return "Μετατροπή \(count) εικόνων"
        }
    }
}
