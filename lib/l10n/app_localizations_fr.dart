// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get onlyChannelsYou =>
      'Seules les chaînes que vous avez ajoutées peuvent être supprimées. Masquez plutôt celle-ci.';

  @override
  String get music => 'Musique';

  @override
  String get nothingInThe => 'Rien dans la bibliothèque ne correspond.';

  @override
  String get chooseSongsOr => 'Choisissez des morceaux ou des clips.';

  @override
  String get blockChannel => 'Chaîne de blocs';

  @override
  String thisOverlapsOn(Object title, Object clash) {
    return 'Cela chevauche « $title » ($clash) sur la même chaîne.';
  }

  @override
  String get chooseSomeShows =>
      'Choisissez des séries ou des films à diffuser dans le bloc.';

  @override
  String nothingInThis(Object shortLabel) {
    return 'Rien dans ce mélange n\'est classé $shortLabel ou plus. Choisissez une classification plus basse ou d\'autres séries.';
  }

  @override
  String get theLineupsShows =>
      'Les séries de la grille n\'ont aucun épisode. Choisissez d\'autres séries.';

  @override
  String get addAShow => 'Ajoutez une série à la grille.';

  @override
  String get chooseAChannel => 'Choisissez une chaîne.';

  @override
  String get theBlockHas =>
      'Le bloc doit se terminer à une autre heure que son début.';

  @override
  String get pickAtLeast => 'Choisissez au moins un jour.';

  @override
  String get giveTheBlock => 'Donnez un titre au bloc.';

  @override
  String get thisChannelDoesnt => 'Cette chaîne n\'a pas de créneaux.';

  @override
  String get onlyShuffledChannels =>
      'Seules les chaînes en lecture aléatoire peuvent être remélangées.';

  @override
  String get chooseSomethingFor => 'Choisissez ce que la chaîne doit diffuser.';

  @override
  String get onlyChannelsYouAdded =>
      'Seules les chaînes que vous avez ajoutées peuvent changer de programme.';

  @override
  String get myChannel => 'Ma chaîne';

  @override
  String get noneOfYour => 'Aucun de vos serveurs n\'a pu être joint.';

  @override
  String scanning(Object where) {
    return 'Analyse de $where…';
  }

  @override
  String get buildingChannels => 'Création des chaînes…';

  @override
  String get notSignedIn => 'Non connecté.';

  @override
  String isAlreadyIn(Object name) {
    return '$name est déjà dans ce profil';
  }

  @override
  String get thatServerIs => 'Ce serveur n\'est plus dans ce profil';

  @override
  String get yourSessionExpired =>
      'Votre session a expiré. Veuillez vous reconnecter.';

  @override
  String get m3uPlaylist => 'Liste de lecture M3U';

  @override
  String hasNoLive(Object serverName) {
    return '$serverName n\'a aucune chaîne en direct';
  }

  @override
  String couldntReach(Object serverName) {
    return 'Impossible de joindre $serverName';
  }

  @override
  String liveTv(Object serverName) {
    return 'TV en direct $serverName';
  }

  @override
  String liveTvIs(Object serverName) {
    return 'La TV en direct $serverName est déjà une source';
  }

  @override
  String get notSignedIn2 => 'Non connecté';

  @override
  String get newGroup => 'Nouveau groupe';

  @override
  String get thisBackupIs =>
      'Cette sauvegarde est endommagée : un de ses logos de chaîne est illisible.';

  @override
  String get thisBackupIsDamaged =>
      'Cette sauvegarde est endommagée : ses réglages d\'export TV en direct sont illisibles.';

  @override
  String thisBackupIsDamagedS(Object name, Object what) {
    return 'Cette sauvegarde est endommagée : $what de $name est illisible.';
  }

  @override
  String get liveTvSources => 'Sources TV en direct';

  @override
  String thisBackupCant(Object problem) {
    return 'Cette sauvegarde ne peut pas être restaurée. $problem';
  }

  @override
  String get thisBackupIsDamagedIts =>
      'Cette sauvegarde est endommagée : ses profils sont illisibles.';

  @override
  String get thisFileIs =>
      'Ce fichier est trop volumineux pour être une sauvegarde Nightingale TV.';

  @override
  String get thisBackupWas =>
      'Cette sauvegarde a été créée par une version plus récente de Nightingale TV.';

  @override
  String get thisFileIsnt =>
      'Ce fichier n\'est pas une sauvegarde Nightingale TV ou il est endommagé.';

  @override
  String restoredTheBackup(Object toLocal) {
    return 'Sauvegarde du $toLocal restaurée.';
  }

  @override
  String couldntRestoreThe(Object e) {
    return 'Impossible de restaurer la sauvegarde : $e';
  }

  @override
  String couldntSaveA(Object e) {
    return 'Impossible d\'enregistrer d\'abord une sauvegarde : $e';
  }

  @override
  String get automatic => 'Automatique';

  @override
  String get nc1718 => 'NC-17 / 18 et plus';

  @override
  String get tvMaR => 'TV-MA / R et plus';

  @override
  String get tv14Pg => 'TV-14 / PG-13 et plus';

  @override
  String get off => 'Désactivé';

  @override
  String get nowAndThen => 'De temps en temps';

  @override
  String get always => 'Toujours';

  @override
  String get truncate => 'Couper';

  @override
  String get offlineImage => 'Image hors antenne';

  @override
  String get filler => 'Bouche-trou';

  @override
  String get leastWatchedFirst => 'Les moins vus d\'abord';

  @override
  String get shuffled => 'Aléatoire';

  @override
  String get inOrderShows => 'Dans l\'ordre (les séries alternent)';

  @override
  String get channelsWhereEverything =>
      'Chaînes dont tout le contenu, blocs compris, est classé TV-Y, TV-Y7, TV-G ou G.';

  @override
  String get musicVideoAnd => 'Chaînes de clips et de radio.';

  @override
  String get channelsThatPlay =>
      'Chaînes qui diffusent des films, sans épisodes ni musique.';

  @override
  String get channelsFromYour => 'Chaînes issues de vos sources TV en direct.';

  @override
  String get channelsYouMarked =>
      'Chaînes que vous avez marquées comme favorites.';

  @override
  String get everyChannel => 'Toutes les chaînes.';

  @override
  String get kids => 'Enfants';

  @override
  String get movies => 'Films';

  @override
  String get liveTv2 => 'TV en direct';

  @override
  String get favorites => 'Favoris';

  @override
  String get all => 'Tout';

  @override
  String get theAccentsAre =>
      'Les accents sont un thème, avec « theme » ou « channel » pour chacun.';

  @override
  String get thoseArentRetro => 'Ce ne sont pas des réglages rétro.';

  @override
  String get theOverlayTheme =>
      'Le thème d\'incrustation est standard, vcr, cableBox ou stationIdent.';

  @override
  String get theCrtEffect =>
      'L\'effet CRT est off, softTube, livingRoom, arcade, studioMonitor ou custom.';

  @override
  String get theSurroundImage => 'L\'image d\'entourage est un nom de fichier.';

  @override
  String get theSurroundIs =>
      'L\'entourage est black, charcoal, channel ou image.';

  @override
  String get thePictureShape =>
      'La forme de l\'image est original, fill43 ou fit43.';

  @override
  String get channelColor => 'Couleur de la chaîne';

  @override
  String get theme => 'Thème';

  @override
  String get stationIdent => 'Habillage de chaîne';

  @override
  String get cableBox => 'Décodeur';

  @override
  String get vcr => 'Magnétoscope';

  @override
  String get standard => 'Standard';

  @override
  String get custom => 'Personnalisé';

  @override
  String get studioMonitor => 'Moniteur de studio';

  @override
  String get arcade => 'Arcade';

  @override
  String get livingRoom => 'Salon';

  @override
  String get softTube => 'Tube doux';

  @override
  String get customColorIs =>
      'La couleur personnalisée est natural, warm, faded ou vivid.';

  @override
  String get customLinesIs => 'Les lignes personnalisées sont 240 ou 480.';

  @override
  String customIsOff(Object key) {
    return '$key personnalisé est off, low, medium ou high.';
  }

  @override
  String get thatIsntA => 'Ce n\'est pas un style personnalisé.';

  @override
  String get vivid => 'Vive';

  @override
  String get faded => 'Délavée';

  @override
  String get warm => 'Chaude';

  @override
  String get natural => 'Naturelle';

  @override
  String get high => 'Élevé';

  @override
  String get medium => 'Moyen';

  @override
  String get low => 'Faible';

  @override
  String get image => 'Image';

  @override
  String get charcoal => 'Anthracite';

  @override
  String get black => 'Noir';

  @override
  String get n43Fit => '4:3 ajusté';

  @override
  String get n43Fill => '4:3 rempli';

  @override
  String get original => 'Original';

  @override
  String get thisChannelIs => 'Cette chaîne n\'est pas à l\'antenne';

  @override
  String get offAir => 'Hors antenne';

  @override
  String get tail => 'Remplissage';

  @override
  String get postRoll => 'Post-roll';

  @override
  String get midRoll => 'Mid-roll';

  @override
  String get preRoll => 'Pré-roll';

  @override
  String get commercials => 'Publicités';

  @override
  String get bumpers => 'Jingles';

  @override
  String get pleaseStandBy => 'VEUILLEZ PATIENTER';

  @override
  String get offTheAir => 'HORS ANTENNE';

  @override
  String get wellBeRight => 'Nous revenons tout de suite';

  @override
  String upNextAt(Object at) {
    return 'À suivre à $at';
  }

  @override
  String backOnThe(Object next, Object title) {
    return 'De retour à l\'antenne $next avec $title';
  }

  @override
  String get processor => 'Processeur';

  @override
  String get graphicsCardNvenc => 'Carte graphique (NVENC)';

  @override
  String get graphicsCardVaapi => 'Carte graphique (VAAPI)';

  @override
  String get signInTo =>
      'Connectez ce profil sur la TV pour exporter ses chaînes.';

  @override
  String get signInToThis =>
      'Connectez ce profil ici pour exporter ses chaînes.';

  @override
  String portIsIn(Object port) {
    return 'Le port $port est utilisé par un autre programme. Choisissez un autre port, puis mettez-le à jour dans Plex, Jellyfin ou Emby.';
  }

  @override
  String anotherProfileAlready(Object port) {
    return 'Un autre profil utilise déjà le port $port.';
  }

  @override
  String get pickAPort => 'Choisissez un port entre 1024 et 65535.';

  @override
  String get movie => 'Film';

  @override
  String backOnTheAir(Object start, Object title) {
    return 'De retour à l\'antenne $start avec $title.';
  }

  @override
  String get images => 'Images';

  @override
  String get couldNotRead =>
      'Impossible de lire cette image. Essayez PNG, JPG, WebP ou SVG.';

  @override
  String get thatFileIs => 'Ce fichier n\'est pas un SVG valide.';

  @override
  String get thatImageIs =>
      'Cette image dépasse 20 Mo. Veuillez en choisir une plus petite.';

  @override
  String get other => 'Autres';

  @override
  String get seasonsHolidays => 'Saisons et fêtes';

  @override
  String get newsWeather => 'Actualités et météo';

  @override
  String get sports => 'Sport';

  @override
  String get genres => 'Genres';

  @override
  String get kidsFamily => 'Enfants et famille';

  @override
  String get tvMovies => 'TV et films';

  @override
  String get theServerWould => 'Le serveur n\'a pas converti cet élément.';

  @override
  String get theServerHas =>
      'Le serveur n\'a aucune version lisible de cet élément.';

  @override
  String get externalLabel => 'Externes';

  @override
  String get scanningChannelSources => 'Analyse des sources de chaînes…';

  @override
  String didNotAnswer(Object serverUrl) {
    return '$serverUrl n\'a pas répondu comme un serveur Jellyfin.';
  }

  @override
  String noJellyfinServer(Object serverUrl, Object message) {
    return 'Aucun serveur Jellyfin trouvé à $serverUrl. $message';
  }

  @override
  String serverErrorOn(Object statusCode, Object path) {
    return 'Erreur serveur $statusCode sur $path.';
  }

  @override
  String get wrongUsernameOr =>
      'Nom d\'utilisateur ou mot de passe incorrect, ou session expirée.';

  @override
  String couldNotReach(Object e) {
    return 'Impossible de joindre le serveur ($e).';
  }

  @override
  String get theServerTook => 'Le serveur a mis trop de temps à répondre.';

  @override
  String get theServerWouldNot => 'Le serveur n\'a pas converti cette chaîne.';

  @override
  String get musicVideo => 'Clip musical';

  @override
  String movie2(Object year) {
    return 'Film · $year';
  }

  @override
  String get commercial => 'Publicité';

  @override
  String couldntReachThe(Object what) {
    return '$what : impossible de joindre';
  }

  @override
  String theIsToo(Object what) {
    return '$what : trop volumineux';
  }

  @override
  String theSAddress(Object what) {
    return '$what : l\'adresse n\'est pas une adresse web';
  }

  @override
  String get noGuideInformation => 'Aucune information de programme';

  @override
  String get serverLiveTv => 'TV en direct du serveur';

  @override
  String get theChannelHas => 'La chaîne n\'a pas d\'adresse de flux.';

  @override
  String get couldntReadThe => 'Impossible de lire le guide';

  @override
  String get couldntReachTheGuide => 'Impossible de joindre le guide';

  @override
  String get theSourceHas => 'La source n\'a pas de liste de lecture';

  @override
  String get couldntReachThePlaylist =>
      'Impossible de joindre la liste de lecture';

  @override
  String get couldntReadThePlaylist =>
      'Impossible de lire le fichier de liste de lecture';

  @override
  String couldntRefresh(Object name) {
    return 'Impossible d\'actualiser $name';
  }

  @override
  String get thePlaylistHas => 'La liste de lecture n\'a aucune chaîne';

  @override
  String get thatIsntAn => 'Ce n\'est pas une liste de lecture M3U';

  @override
  String get thatIsntAnXmltv => 'Ce n\'est pas un guide XMLTV';

  @override
  String get theGuideIs => 'Le guide est trop volumineux (plus de 1 Go)';

  @override
  String get nightingaleTvBackups => 'Sauvegardes Nightingale TV';

  @override
  String get uninstallingThisApp =>
      'Désinstaller cette appli supprime ses profils, chaînes et réglages, sauf si vous les sauvegardez ou les transférez d\'abord.';

  @override
  String theStoreVersion(Object officialName) {
    return 'La version Google Play s\'installe à côté de celle-ci comme appli distincte, « $officialName », avec sa propre configuration. Elle est gratuite pendant 14 jours, puis un achat unique soutient le projet. Une fois installée, votre configuration peut y être transférée d\'ici.';
  }

  @override
  String updatesFromGoogle(Object ownBuildName) {
    return 'Les mises à jour de Google Play et les APK officiels de Nightingale TV s\'installent par-dessus celle-ci et conservent votre configuration. Une version personnelle s\'installe comme appli distincte, « $ownBuildName », et votre configuration peut y être transférée d\'ici.';
  }

  @override
  String get yourOwnBuild => 'Votre version personnelle';

  @override
  String get officialNightingaleTv => 'APK officiel de Nightingale TV';

  @override
  String get installedFromGoogle => 'Installé depuis Google Play';

  @override
  String get nightingaleTvOwn => 'Nightingale TV (version personnelle)';

  @override
  String get sleepTimerOff => 'Minuteur de veille désactivé';

  @override
  String get sleepAtEnd => 'Veille à la fin du programme';

  @override
  String sleepInMin(Object minutes) {
    return 'Veille dans $minutes min';
  }

  @override
  String get forced => 'Forcés';

  @override
  String get unknownLanguage => 'Langue inconnue';

  @override
  String didntStart(Object name) {
    return '$name n\'a pas démarré';
  }

  @override
  String get thisDeviceCant =>
      'Cet appareil ne peut pas lire la vidéo de cette chaîne';

  @override
  String get thisChannelsStream =>
      'Le type de flux de cette chaîne n\'est pas pris en charge sur cet appareil';

  @override
  String refusedTheStream(Object name) {
    return '$name a refusé le flux. Il est peut-être lu sur un autre appareil.';
  }

  @override
  String yourAccountCant(Object server) {
    return 'Votre compte $server ne peut pas regarder cette chaîne';
  }

  @override
  String nameYou(Object name) {
    return '$name (vous)';
  }

  @override
  String nameRole(Object name, Object role) {
    return '$name ($role)';
  }

  @override
  String twoSentences(Object first, Object second) {
    return '$first. $second';
  }

  @override
  String cantReach(Object name) {
    return 'Impossible de joindre $name';
  }

  @override
  String allOfS(Object server) {
    return 'Tous les tuners de $server sont occupés';
  }

  @override
  String lostTheSignal(Object name) {
    return 'Signal perdu sur $name';
  }

  @override
  String get couldntPlayThat =>
      'Impossible de lire cette partie. Retour au direct';

  @override
  String get backToLive => 'Retour au direct';

  @override
  String get theServerTookToo =>
      'Le serveur a mis trop de temps à commencer la conversion de ce programme.';

  @override
  String get nothingToPlay => 'Rien à lire sur cette chaîne';

  @override
  String captionsOn(Object shown) {
    return 'Sous-titres activés : $shown';
  }

  @override
  String get captionsOn2 => 'Sous-titres activés';

  @override
  String get captionsOnNo =>
      'Sous-titres activés : aucun sous-titre pour ce programme';

  @override
  String get captionsOff => 'Sous-titres désactivés';

  @override
  String get guest => 'Invité';

  @override
  String get thereHasTo => 'Il doit y avoir au moins un profil adulte.';

  @override
  String kidProfilesNeedPins(Object names) {
    return 'Tant qu\'il y a des profils enfant, chaque profil adulte doit avoir un code PIN pour que les enfants ne puissent pas y passer. Définissez un code PIN pour $names.';
  }

  @override
  String get switchToAnother =>
      'Passez à un autre profil avant de supprimer celui-ci.';

  @override
  String get me => 'Moi';

  @override
  String get couldntOpenA =>
      'Impossible d\'ouvrir un port réseau pour la télécommande.';

  @override
  String get notPaired => 'Non associé';

  @override
  String get phone => 'Téléphone';

  @override
  String get thatCodeDoesnt =>
      'Ce code ne correspond pas. Vérifiez le code sur la TV.';

  @override
  String get openMenuPhone =>
      'Ouvrez Menu → Autres appareils → Télécommande sur la TV pour associer';

  @override
  String yourAccountCantWatch(Object serverName) {
    return 'Votre compte $serverName ne peut pas regarder la TV en direct';
  }

  @override
  String get enterYourServer => 'Saisissez l\'adresse de votre serveur.';

  @override
  String get needsSignIn => 'Connexion requise';

  @override
  String get cantBeReached => 'Injoignable';

  @override
  String isNotAnswering(Object name) {
    return '$name ne répond à aucune de ses adresses. Est-il allumé ?';
  }

  @override
  String get everyServerOn =>
      'Tous les serveurs de ce compte Plex sont déjà dans ce profil.';

  @override
  String get thisPlexAccount =>
      'Ce compte Plex n\'a aucun serveur. Demandez à son propriétaire de le partager avec vous.';

  @override
  String quickConnectStopped(Object message) {
    return 'Quick Connect s\'est arrêté : $message';
  }

  @override
  String get enterYourUsername => 'Saisissez votre nom d\'utilisateur.';

  @override
  String get plexDidNot => 'Plex n\'a pas changé d\'utilisateur.';

  @override
  String plexTvError(Object statusCode) {
    return 'Erreur plex.tv $statusCode.';
  }

  @override
  String get yourPlexSign => 'Votre connexion Plex a expiré.';

  @override
  String couldNotReachPlex(Object e) {
    return 'Impossible de joindre plex.tv ($e).';
  }

  @override
  String get plexTvTook => 'plex.tv a mis trop de temps à répondre.';

  @override
  String sharedBy(Object name, Object ownerName) {
    return '$name — Partagé par $ownerName';
  }

  @override
  String theServerWouldNotConvert(Object transcodeDecisionText) {
    return 'Le serveur n\'a pas converti cet élément ($transcodeDecisionText).';
  }

  @override
  String get theServerHasNo =>
      'Le serveur n\'a aucun fichier pour cet élément. Actualisez la bibliothèque.';

  @override
  String didNotAnswerLike(Object serverUrl) {
    return '$serverUrl n\'a pas répondu comme un serveur Plex.';
  }

  @override
  String noPlexServer(Object serverUrl, Object message) {
    return 'Aucun serveur Plex trouvé à $serverUrl. $message';
  }

  @override
  String get thePlexSign => 'La connexion Plex a expiré.';

  @override
  String channelIsNot(Object channelId) {
    return 'La chaîne $channelId n\'est sur aucun DVR.';
  }

  @override
  String get noSuchUser => 'Utilisateur introuvable.';

  @override
  String get yourCurrentPassword => 'Votre mot de passe actuel est incorrect.';

  @override
  String get signInFirst => 'Connectez-vous d\'abord.';

  @override
  String thereIsAlready(Object name) {
    return 'Il existe déjà un utilisateur nommé $name.';
  }

  @override
  String get thisAccountIs => 'Ce compte est désactivé.';

  @override
  String get chooseAnAdmin => 'Choisissez un compte administrateur.';

  @override
  String useAtMost(Object maxNameLength) {
    return 'Utilisez au plus $maxNameLength caractères pour le nom d\'utilisateur.';
  }

  @override
  String get enterAUser => 'Saisissez un nom d\'utilisateur.';

  @override
  String useAtLeast(Object minPasswordLength) {
    return 'Utilisez au moins $minPasswordLength caractères.';
  }

  @override
  String get tooManyWrong =>
      'Trop de mots de passe incorrects. Réessayez dans une minute.';

  @override
  String get wrongUserName => 'Nom d\'utilisateur ou mot de passe incorrect.';

  @override
  String get openTheSetup =>
      'Ouvrez le lien de configuration dans le journal du serveur.';

  @override
  String get makeSomeoneElse =>
      'Nommez d\'abord quelqu\'un d\'autre administrateur.';

  @override
  String get noSuchProfile => 'Profil introuvable.';

  @override
  String get onlyAnAdmin => 'Seul un administrateur peut faire cela.';

  @override
  String get thatProfileIsnt => 'Ce profil ne vous est pas attribué.';

  @override
  String get enterAGrown =>
      'Saisissez le code PIN d\'un adulte pour modifier les réglages d\'un profil enfant.';

  @override
  String get enterThisProfiles => 'Saisissez le code PIN de ce profil.';

  @override
  String get reloadThePage => 'Rechargez la page et réessayez.';

  @override
  String somethingWentWrong(Object e) {
    return 'Une erreur s\'est produite : $e';
  }

  @override
  String get signInToThisProfile => 'Connectez-vous d\'abord à ce profil.';

  @override
  String get changedInAnother =>
      'Modifié dans une autre fenêtre. Affichage de la dernière version.';

  @override
  String get wrongPin => 'Code PIN incorrect.';

  @override
  String get tooManyWrongPins =>
      'Trop de codes PIN incorrects. Réessayez dans une minute.';

  @override
  String get theRoleIs => 'Le rôle est « admin » ou « user ».';

  @override
  String get noSuchBackup => 'Sauvegarde introuvable.';

  @override
  String get backupsAreOff => 'Les sauvegardes sont désactivées.';

  @override
  String get noSuchEncoder => 'Encodeur introuvable.';

  @override
  String get allow1To => 'Autorisez de 1 à 16 flux.';

  @override
  String get noSuchQuality => 'Qualité introuvable.';

  @override
  String get processorOnly => 'Processeur uniquement';

  @override
  String get liveTvExport => 'L\'export TV en direct n\'est pas actif.';

  @override
  String get thoseArentPremiere => 'Ce ne sont pas des réglages de premières.';

  @override
  String get theLogoMode => 'Le mode du logo est always, nowAndThen ou off.';

  @override
  String get thatIsntAPicture =>
      'Ce n\'est pas une image du dossier des logos personnalisés.';

  @override
  String couldntSaveBackupNothingReset(Object e) {
    return 'Impossible d\'enregistrer d\'abord une sauvegarde, rien n\'a donc été réinitialisé : $e';
  }

  @override
  String get theKindIs => 'Le type est « block », « music » ou « custom ».';

  @override
  String get thatIsntAPlay => 'Ce n\'est pas un ordre de lecture.';

  @override
  String get musicChannelsOnly =>
      'Les chaînes musicales sont uniquement en aléatoire.';

  @override
  String get channelNumbersStart => 'Les numéros de chaîne commencent à 1.';

  @override
  String get slotLengthsAre =>
      'Les créneaux durent 15, 30, 60, 90 ou 120 minutes.';

  @override
  String get thatIsntAChannel => 'Ce n\'est pas une chaîne.';

  @override
  String get noSuchChannel => 'Chaîne introuvable.';

  @override
  String get thatPictureIs =>
      'Cette image est trop volumineuse (5 Mo au maximum).';

  @override
  String get unknownAction => 'Action inconnue.';

  @override
  String get noSuchServer => 'Serveur introuvable.';

  @override
  String get startSigningIn => 'Commencez d\'abord la connexion.';

  @override
  String get aRestoreIs => 'Une restauration est déjà en cours.';

  @override
  String get uploadTheBackup => 'Envoyez de nouveau la sauvegarde.';

  @override
  String get discoveryIsOff =>
      'La découverte est désactivée : ajoutez le tuner par son adresse. Lancez le conteneur en réseau hôte pour l\'activer.';

  @override
  String get sendKeys => 'Envoyez « keys ».';

  @override
  String get enterThePlaylists =>
      'Saisissez l\'adresse de la liste de lecture ou choisissez un fichier';

  @override
  String get uploadTheFile => 'Envoyez de nouveau le fichier.';

  @override
  String get kidProfilesGet =>
      'Les profils enfants n\'ont pas de chaînes en direct.';

  @override
  String liveTvIsAlready(Object name) {
    return 'La TV en direct $name est déjà ajoutée';
  }

  @override
  String get noSuchSource => 'Source introuvable.';

  @override
  String get thatFileIsToo =>
      'Ce fichier est trop volumineux (32 Mo au maximum).';

  @override
  String get aPinIs => 'Un code PIN comporte 4 chiffres.';

  @override
  String get noSuchRating => 'Classification introuvable.';

  @override
  String get noSuchKind => 'Type introuvable.';

  @override
  String get onlyAnAdminCan => 'Seul un administrateur peut modifier cela.';

  @override
  String shouldBeA(Object key) {
    return '« $key » doit être une liste de textes.';
  }

  @override
  String shouldBeAn(Object key) {
    return '« $key » doit être un objet.';
  }

  @override
  String shouldBeTrue(Object key) {
    return '« $key » doit être vrai ou faux.';
  }

  @override
  String shouldBeANumber(Object key) {
    return '« $key » doit être un nombre.';
  }

  @override
  String shouldBeText(Object key) {
    return '« $key » doit être un texte.';
  }

  @override
  String get expectedAJson => 'Objet JSON attendu.';

  @override
  String get thatIsToo => 'C\'est trop à envoyer en une fois.';

  @override
  String get aQualityLimit =>
      'Une limite de qualité est d\'au moins 500 kbit/s.';

  @override
  String get orderShouldName =>
      '« order » doit nommer chaque serveur une fois.';

  @override
  String get orderIsMissing => '« order » est absent.';

  @override
  String get signOutOf =>
      'Déconnectez le profil pour changer son serveur principal.';

  @override
  String get thoseArentPool => 'Ce ne sont pas des dossiers de groupe.';

  @override
  String get sendRoots => 'Envoyez « roots ».';

  @override
  String get thatIsntAPool => 'Ce n\'est pas un type de groupe.';

  @override
  String get giveThePool => 'Donnez un nom au groupe.';

  @override
  String get liveChannelsHave => 'Les chaînes en direct n\'ont pas de pauses.';

  @override
  String get sendAPlan => 'Envoyez un plan.';

  @override
  String get thatIsntABreak => 'Ce n\'est pas un plan de pauses.';

  @override
  String get noSuchPool => 'Groupe introuvable.';

  @override
  String get thatIsntAProgramming => 'Ce n\'est pas un bloc de programmes.';

  @override
  String get noSuchBlock => 'Bloc introuvable.';

  @override
  String get sendEveryTab => 'Envoyez chaque onglet une fois.';

  @override
  String get sendChannelids => 'Envoyez « channelIds ».';

  @override
  String get giveTheGroup => 'Donnez un nom au groupe.';

  @override
  String get noSuchGroup => 'Groupe introuvable.';

  @override
  String get restoringBringsBack =>
      'La restauration rétablit vos profils, chaînes, blocs et réglages. Chaque profil se connecte une fois à son serveur.';

  @override
  String channels(Object profiles, int channels) {
    String _temp0 = intl.Intl.pluralLogic(
      channels,
      locale: localeName,
      other: '$profiles · $channels chaînes',
      one: '$profiles · $channels chaîne',
    );
    return '$_temp0';
  }

  @override
  String get theresABackup =>
      'Une sauvegarde de votre configuration se trouve sur cet appareil :';

  @override
  String get welcomeBack => 'Bon retour';

  @override
  String get moveOkSelect => '◀▶ Déplacer    OK Sélectionner';

  @override
  String get startFresh => 'Repartir de zéro';

  @override
  String get restoreIt => 'La restaurer';

  @override
  String get couldntRestore => 'Restauration impossible';

  @override
  String get cancel => 'Annuler';

  @override
  String get useYourPhone => 'Utiliser votre téléphone ou ordinateur';

  @override
  String get openABackup => 'Ouvrir un fichier de sauvegarde';

  @override
  String get setUpThis =>
      'Configurez cette TV à partir d\'une sauvegarde Nightingale TV : vos profils, chaînes, blocs et réglages. Chaque profil se connecte une fois à son serveur.';

  @override
  String get restoreFromA => 'Restaurer une sauvegarde';

  @override
  String get close => 'Fermer';

  @override
  String get thereYouCan =>
      'Vous pourrez y télécharger une sauvegarde de cette TV ou en envoyer une à restaurer ici. Tout envoi est d\'abord confirmé sur cette TV. La page se ferme avec cette fenêtre.';

  @override
  String get onAPhone =>
      'Sur un téléphone, une tablette ou un ordinateur connecté au même Wi-Fi que cette TV, scannez le code ou ouvrez :';

  @override
  String get couldntOpenANetwork =>
      'Impossible d\'ouvrir un port réseau pour la page.';

  @override
  String get thePageStopped =>
      'La page s\'est arrêtée après 15 minutes d\'inactivité. Fermez ceci et rouvrez-la.';

  @override
  String and(Object namesCount, Object last) {
    return '$namesCount et $last';
  }

  @override
  String get listSeparator => ', ';

  @override
  String labelValue(Object label, Object value) {
    return '$label : $value';
  }

  @override
  String get restore => 'Restaurer';

  @override
  String get liveTvExportMoves =>
      'L\'export TV en direct passe sur cet appareil. Désactivez-le sur l\'ancien.';

  @override
  String willNeedTo(Object need) {
    return '$need devra se reconnecter à son serveur.';
  }

  @override
  String get itSetsUp => 'Cette TV sera configurée comme dans la sauvegarde.';

  @override
  String get itReplacesEverything =>
      'Tout sera remplacé sur cette TV. Votre configuration actuelle est d\'abord sauvegardée.';

  @override
  String restoreTheBackup(Object toLocal) {
    return 'Restaurer la sauvegarde du $toLocal ?';
  }

  @override
  String get delete => 'Supprimer';

  @override
  String get saveToFile => 'Enregistrer dans un fichier';

  @override
  String get moveOkSelectEsc =>
      '▲▼◀▶ Déplacer    OK Sélectionner    ESC Retour';

  @override
  String get backupRestore => 'Sauvegarde et restauration';

  @override
  String get aBackupHolds =>
      'Une sauvegarde contient chaque profil avec ses chaînes, blocs, publicités et réglages. Elle est tenue à jour à chaque changement. Les mots de passe de connexion n\'y figurent jamais.';

  @override
  String couldntSaveThe(Object e) {
    return 'Impossible d\'enregistrer la sauvegarde : $e';
  }

  @override
  String thatDidntWork(Object e) {
    return 'Cela n\'a pas fonctionné : $e';
  }

  @override
  String get aNewChannel =>
      'Une nouvelle chaîne est hors antenne en dehors du bloc, comme une chaîne qui s\'arrête la nuit.';

  @override
  String get aNewChannelJust => 'Une nouvelle chaîne rien que pour ce bloc';

  @override
  String get moveOkChoose => '▲▼ Déplacer    OK Choisir    ESC Retour';

  @override
  String get chooseAChannel2 => 'Choisir une chaîne';

  @override
  String episodes(Object keyCount) {
    return 'Épisodes : $keyCount';
  }

  @override
  String get moveOkAdd => '▲▼ Déplacer    OK Ajouter    ESC Retour';

  @override
  String get addAShow2 => 'Ajouter une série';

  @override
  String get remove => 'Retirer';

  @override
  String episodes2(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count épisodes',
      one: '$count épisode',
    );
    return '$_temp0';
  }

  @override
  String get month => '+ Mois';

  @override
  String get day => '+ Jour';

  @override
  String get day2 => '− Jour';

  @override
  String get month2 => '− Mois';

  @override
  String get save => 'Enregistrer';

  @override
  String get everyDay => 'Tous les jours';

  @override
  String get weekends => 'Week-ends';

  @override
  String get weekdays => 'Jours de semaine';

  @override
  String get days => 'JOURS';

  @override
  String get starts => 'Début';

  @override
  String get time => 'HEURE';

  @override
  String get premieresAreOff => 'Les premières sont désactivées';

  @override
  String get premieresAreOn => 'Les premières sont activées';

  @override
  String get onTheAir => 'À L\'ANTENNE';

  @override
  String get episodesAddedTo =>
      'Les épisodes ajoutés à votre serveur ces deux dernières semaines sont diffusés en première dans un créneau nocturne sur la chaîne de leur série : un nouvel épisode par série chaque nuit, jusqu\'à deux heures, marqué NOUVEAU. Les blocs de programmes ont la priorité.';

  @override
  String get moveOkSelectEscCancel =>
      '▲▼◀▶ Déplacer    OK Sélectionner    ESC Annuler';

  @override
  String get newEpisodePremieres => 'Premières des nouveaux épisodes';

  @override
  String get theChannelGoes =>
      'La chaîne reprend ses programmes habituels à ces heures.';

  @override
  String delete2(Object title) {
    return 'Supprimer « $title » ?';
  }

  @override
  String get addAnotherShow => 'Ajouter une autre série';

  @override
  String get missingShow => 'Série manquante';

  @override
  String runsThenStarts(Object start) {
    return 'Dure $start, puis recommence.';
  }

  @override
  String get fillsTheBlock => 'Remplit le bloc.';

  @override
  String longerThanThe(Object end, Object title) {
    return 'Plus long que le bloc : il se termine à $end et coupe $title.';
  }

  @override
  String get onTheAirNow => 'À L\'ANTENNE MAINTENANT';

  @override
  String nextAiring(Object start) {
    return 'PROCHAINE DIFFUSION · $start';
  }

  @override
  String inAll(Object runtime) {
    return '$runtime au total';
  }

  @override
  String movies2(int movies) {
    String _temp0 = intl.Intl.pluralLogic(
      movies,
      locale: localeName,
      other: '$movies films',
      one: '$movies film',
    );
    return '$_temp0';
  }

  @override
  String shows(int showsCount) {
    String _temp0 = intl.Intl.pluralLogic(
      showsCount,
      locale: localeName,
      other: '$showsCount séries',
      one: '$showsCount série',
    );
    return '$_temp0';
  }

  @override
  String get nothingYetChoose =>
      'Rien pour l\'instant. Choisissez des séries ou des films.';

  @override
  String get nothingYetAdd =>
      'Rien pour l\'instant. Ajoutez des séries à la grille.';

  @override
  String get plays => 'DIFFUSE';

  @override
  String onLabel(Object number, Object name) {
    return 'Sur $number $name';
  }

  @override
  String get noChannelChosen => 'Aucune chaîne choisie';

  @override
  String get onANew =>
      'Sur une nouvelle chaîne (hors antenne le reste du temps)';

  @override
  String get untitledBlock => 'Bloc sans titre';

  @override
  String get deleteBlock => 'Supprimer le bloc';

  @override
  String get blockIsOff => 'Le bloc est désactivé';

  @override
  String get blockIsOn => 'Le bloc est activé';

  @override
  String get onlyShowsAnd =>
      'Uniquement les séries et films classés à ce niveau ou plus. Ceux sans classification sont exclus.';

  @override
  String get anyRating => 'Toute classification';

  @override
  String get minimumRating => 'Classification minimale';

  @override
  String get chooseShowsMovies => 'Choisir des séries et des films';

  @override
  String get showsAndMovies =>
      'Les séries et films de votre choix, dans l\'ordre ou au hasard.';

  @override
  String get yourShowsIn =>
      'Vos séries dans cet ordre, chacune diffusant son épisode suivant à chaque passage. S\'il reste du temps, la grille recommence.';

  @override
  String get aLineup => 'Une grille';

  @override
  String get aMix => 'Un mélange';

  @override
  String get whatItPlays => 'CE QUI EST DIFFUSÉ';

  @override
  String get repeatsEveryYear => 'Se répète chaque année.';

  @override
  String get to => 'Au';

  @override
  String get from => 'Du';

  @override
  String get onlyBetweenDates => 'Seulement entre deux dates';

  @override
  String get allYear => 'Toute l\'année';

  @override
  String get dates => 'DATES';

  @override
  String get nextDay => ' (lendemain)';

  @override
  String get ends => 'Fin';

  @override
  String get channel => 'CHAÎNE';

  @override
  String get saturdayMorningCartoons => 'Dessins animés du samedi matin';

  @override
  String get title => 'Titre';

  @override
  String get newProgrammingBlock => 'Nouveau bloc de programmes';

  @override
  String get newLateNight => 'Nouveau bloc de fin de soirée';

  @override
  String get editProgrammingBlock => 'Modifier le bloc de programmes';

  @override
  String next(Object next, Object next2) {
    return 'Prochaine : $next $next2';
  }

  @override
  String get onTheAirNow2 => 'À l\'antenne maintenant';

  @override
  String get noUpcomingAirings => 'Aucune diffusion à venir';

  @override
  String get itsChannelIs =>
      'Sa chaîne n\'existe plus. Choisissez-en une nouvelle.';

  @override
  String get turnedOff => 'Désactivé';

  @override
  String get blocksTakeOver =>
      'Les blocs prennent le contrôle d\'une chaîne aux jours et heures de votre choix, comme les dessins animés du samedi matin. Chaque diffusion reprend là où la précédente s\'est arrêtée.';

  @override
  String get moveOkEdit => '▲▼ Déplacer    OK Modifier    ESC Retour';

  @override
  String get programmingBlocks => 'Blocs de programmes';

  @override
  String get newlyAddedEpisodes =>
      'Épisodes récemment ajoutés, sur la chaîne de leur série';

  @override
  String get onLabel2 => 'Activé';

  @override
  String clips(Object name, int clips) {
    String _temp0 = intl.Intl.pluralLogic(
      clips,
      locale: localeName,
      other: '$name  ·  $clips clips',
      one: '$name  ·  $clips clip',
    );
    return '$_temp0';
  }

  @override
  String get n100MinMovie => 'Film de 100 min';

  @override
  String get n44MinDrama => 'Drame de 44 min';

  @override
  String get n22MinSitcom => 'Sitcom de 22 min';

  @override
  String breaksInside(int midCount) {
    String _temp0 = intl.Intl.pluralLogic(
      midCount,
      locale: localeName,
      other: ', $midCount pauses incluses',
      one: ', $midCount pause incluse',
    );
    return '$_temp0';
  }

  @override
  String noBreaks(Object name) {
    return '$name : aucune pause';
  }

  @override
  String get openAndClose =>
      'Ouvrent et ferment les pauses, depuis les groupes de type Jingles';

  @override
  String get bumpers2 => 'JINGLES';

  @override
  String get toTheHalf => 'À la demi-heure';

  @override
  String get toTheHour => 'À l\'heure pile';

  @override
  String get padsEachSlot =>
      'Complète chaque créneau jusqu\'à l\'heure, pour que les programmes démarrent à temps';

  @override
  String get tail2 => 'REMPLISSAGE';

  @override
  String get afterEachProgram => 'Après chaque programme';

  @override
  String get postRoll2 => 'POST-ROLL';

  @override
  String get length => 'Durée';

  @override
  String get every => 'Toutes les';

  @override
  String min(Object inMinutes) {
    return '$inMinutes min';
  }

  @override
  String get breaksInsideShows =>
      'Pauses dans les séries et films, aux fins d\'actes quand elles sont détectées';

  @override
  String get midRoll2 => 'MID-ROLL';

  @override
  String get beforeEachProgram => 'Avant chaque programme';

  @override
  String get preRoll2 => 'PRÉ-ROLL';

  @override
  String get onePool => 'Un groupe…';

  @override
  String get allBumperPools => 'Tous les groupes de jingles';

  @override
  String get none => 'Aucun';

  @override
  String clipsFrom(Object pool) {
    return 'Clips de : $pool';
  }

  @override
  String get allPools => 'Tous les groupes';

  @override
  String clips2(Object label) {
    return 'Clips $label';
  }

  @override
  String get leave => 'Quitter';

  @override
  String get yourChangesTo =>
      'Vos modifications des réglages de pause seront perdues.';

  @override
  String get leaveWithoutSaving => 'Quitter sans enregistrer ?';

  @override
  String get size => 'Taille';

  @override
  String get captions => 'Sous-titres';

  @override
  String get sampleCaption => 'Exemple de sous-titre';

  @override
  String get theServerDraws =>
      'Le serveur incruste ces sous-titres dans l\'image, leur taille ne peut donc pas changer ici.';

  @override
  String get findingSubtitles => 'Recherche de sous-titres…';

  @override
  String get noSubtitlesFor => 'Aucun sous-titre pour ce programme';

  @override
  String hrMin(Object inHours, Object inMinutes) {
    return '$inHours h $inMinutes min';
  }

  @override
  String days2(Object toStringAsFixed) {
    return '$toStringAsFixed jours';
  }

  @override
  String get theChannelGoesAway =>
      'La chaîne disparaît, avec ses blocs de programmes et ses places dans les groupes de chaînes.';

  @override
  String remove2(Object name) {
    return 'Retirer « $name » ?';
  }

  @override
  String contentOf(Object name) {
    return 'Contenu de $name';
  }

  @override
  String get newChannel => 'Nouvelle chaîne';

  @override
  String get defaultCard => 'Carte par défaut';

  @override
  String get changeOfflineImage => 'Changer l\'image hors antenne…';

  @override
  String get offlineImage2 => 'Image hors antenne…';

  @override
  String fillerPool(Object poolName) {
    return 'Groupe de remplissage : $poolName';
  }

  @override
  String get slotLength => 'DURÉE DU CRÉNEAU';

  @override
  String get hideFromGuide => 'Masquer du guide';

  @override
  String get showInGuide => 'Afficher dans le guide';

  @override
  String get favorite => 'Favori';

  @override
  String get unfavorite => 'Retirer des favoris';

  @override
  String mainSetting(Object label) {
    return 'Réglage principal ($label)';
  }

  @override
  String get channelLogo => 'LOGO DE LA CHAÎNE';

  @override
  String breaksOn(Object name) {
    return 'Pauses sur $name';
  }

  @override
  String get custom2 => 'Personnalisé…';

  @override
  String get commercials2 => 'PUBLICITÉS';

  @override
  String get removeChannel => 'Retirer la chaîne';

  @override
  String get reshuffle => 'Remélanger';

  @override
  String get editContent => 'Modifier le contenu';

  @override
  String get number => 'Numéro +';

  @override
  String get number2 => 'Numéro −';

  @override
  String get sourcesLogo => 'Logo de la source';

  @override
  String get changeIcon => 'Changer l\'icône';

  @override
  String get rename => 'Renommer';

  @override
  String get channelName => 'Nom de la chaîne';

  @override
  String programmingBlocks2(int blockCount) {
    String _temp0 = intl.Intl.pluralLogic(
      blockCount,
      locale: localeName,
      other: '$blockCount blocs de programmes',
      one: '$blockCount bloc de programmes',
    );
    return '$_temp0';
  }

  @override
  String repeatsEvery(Object loop) {
    return 'se répète toutes les $loop';
  }

  @override
  String programs(Object playlistCount) {
    return 'Programmes : $playlistCount';
  }

  @override
  String get programmingBlocksOnly => 'Blocs de programmes uniquement';

  @override
  String channelThere(Object n) {
    return 'chaîne $n là-bas';
  }

  @override
  String channel2(Object number) {
    return 'CHAÎNE $number';
  }

  @override
  String get noChannelsYet => 'Aucune chaîne pour l\'instant';

  @override
  String get guideRange => 'PORTÉE DU GUIDE';

  @override
  String get channelsEditOk =>
      '▲▼ Chaînes    ▶ Modifier    OK Sélectionner    ESC Retour';

  @override
  String get channelsIcons => 'Chaînes et icônes';

  @override
  String get howFarAhead =>
      'Jusqu\'où le guide affiche les programmes à partir de maintenant.';

  @override
  String hours(Object hours) {
    return '$hours heures';
  }

  @override
  String get theChannelLogo =>
      'Le logo de la chaîne dans le coin de l\'image, sur la TV et dans l\'export TV en direct.';

  @override
  String get name => 'Nom';

  @override
  String get ok => 'OK';

  @override
  String get channels2 => 'CHAÎNES';

  @override
  String get groupName => 'Nom du groupe';

  @override
  String group(Object name) {
    return 'Groupe : $name';
  }

  @override
  String get deleteGroup => 'Supprimer le groupe';

  @override
  String get itsTabLeaves =>
      'Son onglet quitte le guide. Les chaînes restent dans votre grille.';

  @override
  String channels3(int membersCount) {
    String _temp0 = intl.Intl.pluralLogic(
      membersCount,
      locale: localeName,
      other: '$membersCount chaînes',
      one: '$membersCount chaîne',
    );
    return '$_temp0';
  }

  @override
  String get channelsYouPicked => 'Chaînes que vous avez choisies.';

  @override
  String get theTabsAt =>
      'Les onglets en haut du guide, dans cet ordre. Les onglets masqués et ceux sans chaîne ne sont pas affichés.';

  @override
  String get channelGroups => 'Groupes de chaînes';

  @override
  String get shown => 'Affiché';

  @override
  String get down => 'Bas';

  @override
  String get up => 'Haut';

  @override
  String get automatic2 => '· automatique';

  @override
  String channels4(Object channelIdsCount) {
    return '· Chaînes : $channelIdsCount';
  }

  @override
  String get create => 'Créer';

  @override
  String get commercialsNeverShow =>
      'Les publicités n\'apparaissent jamais dans l\'historique de votre serveur.';

  @override
  String get theSameAds =>
      'Les mêmes publicités passent pour tout le monde, à chaque fois.';

  @override
  String get bumperPoolsClips =>
      'Les clips des groupes de jingles ouvrent et ferment les pauses, et ne passent jamais comme publicités.';

  @override
  String get howBreaksWork => 'COMMENT FONCTIONNENT LES PAUSES';

  @override
  String get withATail =>
      'Avec un remplissage, les créneaux sont complétés jusqu\'à l\'heure.';

  @override
  String get adsShrinkTo =>
      'Les publicités s\'ajustent au créneau, et aucune pause ne dépasse 5 minutes.';

  @override
  String get aShortBreak =>
      'Une courte pause avant l\'émission, une pause toutes les 10 minutes pendant (12 pour les films), aux fins d\'actes quand elles sont détectées, et le reste après.';

  @override
  String get pickAutomaticFor =>
      'Choisissez Automatique pour des pauses comme à la télévision, ou Personnalisé pour les régler vous-même.';

  @override
  String workingOn(Object current) {
    return 'Traitement de $current…';
  }

  @override
  String get analysis => 'ANALYSE';

  @override
  String couldNotBe(Object failed) {
    return '$failed n\'ont pas pu être analysés (nouvel essai si le fichier change)';
  }

  @override
  String programsWithBreak(Object programsDone, Object programsTotal) {
    return 'Programmes avec points de pause : $programsDone sur $programsTotal';
  }

  @override
  String longVideosSplit(Object reelsDone, Object reelsTotal) {
    return 'Longues vidéos découpées : $reelsDone sur $reelsTotal';
  }

  @override
  String folders(int folders, Object idCount) {
    String _temp0 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: '$folders dossiers  ·  $idCount',
      one: '$folders dossier  ·  $idCount',
    );
    return '$_temp0';
  }

  @override
  String fromCommercialPools(Object clips, int used) {
    String _temp0 = intl.Intl.pluralLogic(
      used,
      locale: localeName,
      other: '$clips de $used groupes de publicités.',
      one: '$clips de $used groupe de publicités.',
    );
    return '$_temp0';
  }

  @override
  String get breaksStartOnce =>
      'Les pauses commencent dès qu\'un groupe a des clips. Ajoutez à un groupe des dossiers contenant des vidéos.';

  @override
  String get breaksStartOnceA =>
      'Les pauses commencent dès qu\'un groupe a des clips. Ses longues vidéos sont en cours de découpage.';

  @override
  String get breaksStartOnceAPool =>
      'Les pauses commencent dès qu\'un groupe a des clips. Créez un groupe ci-dessous.';

  @override
  String breaksAreOff(Object clips) {
    return 'Les pauses sont désactivées. $clips prêts dans vos groupes.';
  }

  @override
  String get breaksAreOff2 => 'Les pauses sont désactivées.';

  @override
  String clips3(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n clips',
      one: '$n clip',
    );
    return '$_temp0';
  }

  @override
  String lastScanFailed(Object syncError) {
    return 'Échec de la dernière analyse : $syncError';
  }

  @override
  String get newPool => 'Nouveau groupe';

  @override
  String get pickTheFolders =>
      'Choisissez les dossiers de votre serveur qui contiennent publicités et jingles. Leurs vidéos quittent vos chaînes habituelles et remplissent les pauses. Réglez le type d\'un groupe sur Jingles pour que ses clips ouvrent et ferment les pauses.';

  @override
  String get pools => 'GROUPES';

  @override
  String get breakSettings => 'Réglages des pauses…';

  @override
  String get commercialBreaks => 'PAUSES PUBLICITAIRES';

  @override
  String get breakSettings2 => 'Réglages des pauses';

  @override
  String breakPointsAlso(Object ffmpegWarning, Object count) {
    return '$ffmpegWarning$count Les points de pause tombent aussi plus naturellement avec.';
  }

  @override
  String waiting(Object waiting) {
    return ' ($waiting en attente).';
  }

  @override
  String get fullStop => '.';

  @override
  String get longCommercialVideos =>
      'Les longues vidéos publicitaires sans chapitres ne peuvent pas être découpées sur cet appareil';

  @override
  String get installFfmpegTo =>
      'Installez ffmpeg pour découper les longues vidéos publicitaires';

  @override
  String get picturesOnThis =>
      'Images de cet appareil, les plus récentes d\'abord. Les grandes sont réduites à 512 px.';

  @override
  String get noPicturesOn =>
      'Aucune image sur cet appareil. Copiez un PNG ou JPG dans son dossier Download ou sur une clé USB, puis réessayez.';

  @override
  String get lookingForPictures => 'Recherche d\'images…';

  @override
  String get couldntReadThePictures =>
      'Impossible de lire les images de cet appareil.';

  @override
  String get nightingaleTvIsnt =>
      'Nightingale TV n\'est pas autorisé à voir les images de cet appareil. Autorisez « Photos et vidéos » dans Paramètres Android › Applications › Nightingale TV › Autorisations, puis réessayez.';

  @override
  String get moveOkChooseEsc => '◀▶▲▼ Déplacer    OK Choisir    ESC Annuler';

  @override
  String get chooseAPicture => 'Choisir une image';

  @override
  String thePoolHasnt(Object error) {
    return '$error  Le groupe n\'a pas changé.';
  }

  @override
  String nothingHasChanged(Object error) {
    return '$error  Rien n\'a changé.';
  }

  @override
  String get couldntReachTheServer => 'Impossible de joindre le serveur';

  @override
  String get tryAgain => 'Réessayer';

  @override
  String get nothingInside => 'Vide';

  @override
  String get noMovies => 'Aucun film';

  @override
  String inside(Object childrenCount) {
    return '$childrenCount à l\'intérieur';
  }

  @override
  String get video => 'Vidéo';

  @override
  String collection(Object name) {
    return '$name (collection)';
  }

  @override
  String get included => 'Inclus';

  @override
  String get nothingInside2 => 'Vide.';

  @override
  String get loadingFolders => 'Chargement des dossiers…';

  @override
  String get pressOnA =>
      'Appuyez sur ▶ sur une bibliothèque pour voir son contenu.';

  @override
  String get done => 'Terminé';

  @override
  String ticked(Object _pickedCount) {
    return '$_pickedCount cochés';
  }

  @override
  String get nothingTickedYet =>
      'Rien de coché. Cochez une bibliothèque pour tout utiliser, ou ▶ pour choisir son contenu.';

  @override
  String get wholeLibrary => 'Bibliothèque entière';

  @override
  String get libraries => 'BIBLIOTHÈQUES';

  @override
  String get loadingLibraries => 'Chargement des bibliothèques…';

  @override
  String get moveOkTick =>
      '▲▼ Déplacer    OK Cocher    ▶ Ouvrir    ◀ Remonter    ESC Annuler';

  @override
  String foldersFor(Object poolName) {
    return 'Dossiers de $poolName';
  }

  @override
  String get chooseFolders => 'Choisir des dossiers';

  @override
  String get chooseWhatPlays => 'Choisissez ce qui passe sur cette chaîne';

  @override
  String get endsEarly => 'Se termine plus tôt';

  @override
  String get madeFromThis =>
      'Créé à partir des séries et films de cette chaîne et mis à jour avec la bibliothèque. Modifiez quoi que ce soit et il devient le vôtre.';

  @override
  String get fromTheLineup => 'De la grille';

  @override
  String yesterday(Object t) {
    return 'hier $t';
  }

  @override
  String today(Object t) {
    return 'aujourd\'hui $t';
  }

  @override
  String behind(Object d) {
    return '$d de retard';
  }

  @override
  String hr(Object h) {
    return '$h h';
  }

  @override
  String get underAMinute => 'moins d\'une minute';

  @override
  String get noProgramming => 'Aucun programme';

  @override
  String get today2 => 'AUJOURD\'HUI';

  @override
  String get tuning => 'RÉGLAGE…';

  @override
  String get offAir2 => 'HORS ANTENNE';

  @override
  String get noSignal => 'PAS DE SIGNAL';

  @override
  String left(Object now) {
    return '$now restantes';
  }

  @override
  String get nothingScheduled => 'Rien de prévu';

  @override
  String get back => 'Retour';

  @override
  String get sleep => 'Veille';

  @override
  String get menu => 'Menu';

  @override
  String get nightingaleTvGuide => 'GUIDE NIGHTINGALE TV';

  @override
  String nowPlaying(Object title) {
    return 'En cours : $title';
  }

  @override
  String get mMenu => 'M Menu';

  @override
  String get escBackTo => 'ESC Retour à la TV';

  @override
  String get channelsTabsTime =>
      '▲▼ Chaînes     ▲ Onglets     ◀▶ Heure     OK Regarder     ';

  @override
  String get color => 'Couleur';

  @override
  String get channelsUsingIt =>
      'Les chaînes qui l\'utilisent reviennent à une icône par défaut.';

  @override
  String get deleteThisIcon => 'Supprimer cette icône ?';

  @override
  String get uploadImage => 'Importer une image…';

  @override
  String get pngJpgWebp =>
      'PNG, JPG, WebP, GIF ou SVG. Les grandes images sont réduites automatiquement à 512 px.';

  @override
  String get genericBadgesOnly =>
      'Badges génériques uniquement. Importez un vrai logo de chaîne sous « Mes icônes ».';

  @override
  String get tv => 'TV';

  @override
  String get useThisBadge => 'Utiliser ce badge';

  @override
  String get preview => 'Aperçu';

  @override
  String get shape => 'Forme';

  @override
  String get callLettersUp => 'Indicatif (jusqu\'à 5 lettres)';

  @override
  String iconFor(Object name) {
    return 'Icône de $name';
  }

  @override
  String get couldntReadThat =>
      'Impossible de lire cette image. Essayez-en une autre.';

  @override
  String get myIcons => 'Mes icônes';

  @override
  String get showLogos => 'Logos de séries';

  @override
  String get badges => 'Badges';

  @override
  String get builtIn => 'Intégrées';

  @override
  String get couldntMoveThe => 'Impossible de transférer la configuration';

  @override
  String get send => 'Envoyer';

  @override
  String thisBacksUp(Object counterpartName) {
    return 'Vos profils, chaînes et réglages sont sauvegardés maintenant et ouverts dans $counterpartName, qui demande confirmation avant de les restaurer. Rien ne change ici.';
  }

  @override
  String sendYourSetup(Object counterpartName) {
    return 'Envoyer votre configuration à $counterpartName ?';
  }

  @override
  String get parentalControls => 'Contrôle parental';

  @override
  String get notNow => 'Pas maintenant';

  @override
  String bringMySetup(Object counterpartName) {
    return 'Récupérer ma configuration depuis $counterpartName';
  }

  @override
  String moveMySetup(Object counterpartName) {
    return 'Transférer ma configuration vers $counterpartName';
  }

  @override
  String get uninstallingEitherOne =>
      'Désinstaller l\'une des deux avant de transférer la configuration que vous voulez garder supprime cette configuration.';

  @override
  String andAreSeparate(Object appName, Object counterpartName) {
    return '$appName et $counterpartName sont des applis distinctes, chacune avec ses propres profils, chaînes et réglages.';
  }

  @override
  String get thankYouFor => 'Merci de soutenir Nightingale TV !';

  @override
  String isAlsoOn(Object counterpartName) {
    return '$counterpartName est aussi sur cet appareil';
  }

  @override
  String get aboutThisInstall => 'À PROPOS DE CETTE INSTALLATION';

  @override
  String couldntOpen(Object counterpartName) {
    return 'Impossible d\'ouvrir $counterpartName.';
  }

  @override
  String get nothingIsSet =>
      'Rien n\'est encore configuré ici, il n\'y a donc rien à transférer.';

  @override
  String yourSetupIs(Object counterpartName) {
    return 'Votre configuration est en route vers $counterpartName';
  }

  @override
  String get guide => 'GUIDE';

  @override
  String ofLabel(Object n, Object keysCount) {
    return '$n sur $keysCount';
  }

  @override
  String get saving => 'Enregistrement…';

  @override
  String ofChosen(Object _checkedCount, Object total) {
    return '$_checkedCount sur $total choisis';
  }

  @override
  String get channelOrGroup => 'Nom de chaîne ou de groupe';

  @override
  String get search => 'Rechercher';

  @override
  String get moveOkCheck => '▲▼ Déplacer    OK Cocher    ESC Retour';

  @override
  String chooseChannels(Object name) {
    return 'Choisir des chaînes : $name';
  }

  @override
  String get add => 'Ajouter';

  @override
  String get readingThePlaylist => 'Lecture de la liste…';

  @override
  String nowThePlaylists(Object guideUrl) {
    return 'Actuel : le guide de la liste de lecture, $guideUrl';
  }

  @override
  String get leaveEmptyTo =>
      'Laissez vide pour utiliser le guide indiqué par la liste de lecture';

  @override
  String get xmltvGuideAddress => 'Adresse du guide XMLTV';

  @override
  String get guideOptional => 'GUIDE (FACULTATIF)';

  @override
  String get httpProviderExample =>
      'http://fournisseur.example/get.php?username=…&type=m3u_plus';

  @override
  String get playlistAddress => 'Adresse de la liste de lecture';

  @override
  String get playlist => 'LISTE DE LECTURE';

  @override
  String get myIptv => 'Mon IPTV';

  @override
  String get useAnAddress => 'Utiliser plutôt une adresse';

  @override
  String get chooseAFile => 'Choisir un fichier';

  @override
  String get chooseAnotherFile => 'Choisir un autre fichier';

  @override
  String get moveOkSelectEscBack =>
      '▲▼ Déplacer    OK Sélectionner    ESC Retour';

  @override
  String edit(Object name) {
    return 'Modifier $name';
  }

  @override
  String get addAnM3u => 'Ajouter une liste de lecture M3U';

  @override
  String get m3uPlaylists => 'Listes de lecture M3U';

  @override
  String get xmltvGuides => 'Guides XMLTV';

  @override
  String get anIptvPlaylist =>
      'Une liste de lecture IPTV (adresse web ou fichier), avec un guide XMLTV si vous en avez un.';

  @override
  String get theChannelsAnd =>
      'Les chaînes et le guide du tuner de votre serveur (antenne, décodeur ou IPTV).';

  @override
  String readingSChannels(Object server) {
    return 'Lecture des chaînes de $server…';
  }

  @override
  String checkingLiveTv(Object server) {
    return 'Vérification de la TV en direct $server…';
  }

  @override
  String get addALive => 'Ajouter une source TV en direct';

  @override
  String get itsChannelsLeave =>
      'Ses chaînes quittent le guide, leurs groupes et les favoris.';

  @override
  String get renameSource => 'Renommer la source';

  @override
  String get edit2 => 'Modifier';

  @override
  String get refreshNow => 'Actualiser maintenant';

  @override
  String get chooseChannels2 => 'Choisir des chaînes';

  @override
  String get playlistFile => 'Fichier de liste de lecture';

  @override
  String get notRefreshedYet => 'Pas encore actualisé';

  @override
  String refreshed(Object lastRefresh) {
    return 'Actualisé $lastRefresh';
  }

  @override
  String lastRefreshFailed(Object lastError) {
    return 'Échec de la dernière actualisation : $lastError';
  }

  @override
  String get refreshing => 'Actualisation…';

  @override
  String ofChannels(Object label, Object keyCount, Object channelsCount) {
    return '$label · Chaînes : $keyCount sur $channelsCount';
  }

  @override
  String get noSourcesYet => 'Aucune source pour l\'instant.';

  @override
  String get addSource => 'Ajouter une source';

  @override
  String get realBroadcastsAnd =>
      'De vraies émissions et l\'IPTV dans votre guide : la TV en direct de votre serveur, ou une liste M3U avec un guide XMLTV. Leurs chaînes rejoignent la grille après les vôtres.';

  @override
  String notStreamingOf(Object runningCount, Object streamLimit) {
    return 'Aucune diffusion. $runningCount flux utilisés sur $streamLimit.';
  }

  @override
  String get savePort => 'Enregistrer le port';

  @override
  String get port => 'Port';

  @override
  String get xmltv => 'XMLTV';

  @override
  String get tuner => 'Tuner';

  @override
  String get enterAPort => 'Saisissez un numéro de port.';

  @override
  String pinFor(Object name) {
    return 'Code PIN de $name';
  }

  @override
  String get letPlexFind => 'Laisser Plex le trouver automatiquement';

  @override
  String get discovery => 'DÉCOUVERTE';

  @override
  String get encoder => 'ENCODEUR';

  @override
  String nowAtOnce(Object streamLimit) {
    return 'Actuel : $streamLimit à la fois. Chaque chaîne regardée ailleurs compte pour un flux.';
  }

  @override
  String get streamsAtOnce => 'FLUX SIMULTANÉS';

  @override
  String get quality => 'QUALITÉ';

  @override
  String get lineups => 'GRILLES';

  @override
  String get liveTvExport2 => 'Export TV en direct';

  @override
  String get automaticDiscoveryIsnt =>
      'La découverte automatique n\'est pas disponible sur ce PC. Ajoutez le tuner dans Plex, Jellyfin ou Emby par son adresse.';

  @override
  String get anyoneOnYour =>
      'Toute personne sur votre réseau domestique peut regarder cette grille.';

  @override
  String get watchYourChannels =>
      'Regardez vos chaînes dans Plex, Jellyfin, Emby ou toute appli IPTV sur votre réseau domestique. Nightingale TV doit rester ouvert pour cela.';

  @override
  String get offline => 'Hors ligne';

  @override
  String get online => 'En ligne';

  @override
  String get added => 'Ajouté';

  @override
  String get chooseAServer => 'Choisir un serveur';

  @override
  String get whosSigningIn => 'Qui se connecte ?';

  @override
  String get openPlexTv => 'Ouvrir plex.tv/link';

  @override
  String get waitingForThe => 'En attente de l\'association du code…';

  @override
  String get goToPlex =>
      'Allez sur plex.tv/link sur votre téléphone ou ordinateur et saisissez ce code.';

  @override
  String get signInWith => 'Se connecter avec Plex';

  @override
  String get waitingForApproval => 'En attente d\'approbation…';

  @override
  String onYourPhone(Object label) {
    return 'Sur votre téléphone ou ordinateur, ouvrez $label → votre profil → Quick Connect et saisissez ce code :';
  }

  @override
  String get quickConnect => 'Quick Connect';

  @override
  String get signIn => 'Se connecter';

  @override
  String get password => 'Mot de passe';

  @override
  String get username => 'Nom d\'utilisateur';

  @override
  String signInTo2(Object name) {
    return 'Se connecter à $name';
  }

  @override
  String get differentServer => 'Autre serveur';

  @override
  String get signInWithPassword => 'Se connecter avec un mot de passe';

  @override
  String get quickConnectUse => 'Quick Connect (avec votre téléphone)';

  @override
  String get connect => 'Connexion';

  @override
  String get serverAddress => 'Adresse du serveur';

  @override
  String get connectToYour => 'Connexion à votre serveur';

  @override
  String get nightingaleTvTurns =>
      'Nightingale TV transforme vos vidéos en chaînes permanentes avec un guide des programmes. Connectez Jellyfin, Emby, Plex, YouTube ou un partage SMB, comme un NAS. Zappez et regardez ce qui passe.';

  @override
  String get yourLibraryOn => 'Votre bibliothèque.\nÀ l\'antenne, 24 h/24.';

  @override
  String get welcomeToNightingale => 'Bienvenue sur Nightingale TV';

  @override
  String signInFor(Object name) {
    return 'Connexion pour $name';
  }

  @override
  String signInToAgain(Object name) {
    return 'Se reconnecter à $name';
  }

  @override
  String get addAServer => 'Ajouter un serveur';

  @override
  String foundNewPrograms(Object list) {
    return 'Trouvé : $list. Les nouveaux programmes passent sur leurs chaînes juste après ce qui est diffusé.';
  }

  @override
  String get libraryRefreshed => 'Bibliothèque actualisée';

  @override
  String get nothingNew => 'Rien de nouveau';

  @override
  String get yourChannelsAre => 'Vos chaînes sont à jour.';

  @override
  String get refreshFailed => 'Échec de l\'actualisation';

  @override
  String get moveOkSelectEscBackTo =>
      '▲▼ Déplacer    OK Sélectionner    ESC Retour à la TV';

  @override
  String get noPoolsYet => 'aucun groupe pour l\'instant';

  @override
  String updatedAt(Object fetchedAt, Object fetchedAt2) {
    return 'Mis à jour $fetchedAt à $fetchedAt2';
  }

  @override
  String get libraryLabel => 'BIBLIOTHÈQUE';

  @override
  String get account => 'Compte';

  @override
  String get mediaServer => 'SERVEUR MULTIMÉDIA';

  @override
  String get watching => 'REGARDE';

  @override
  String get exitNightingaleTv => 'Quitter Nightingale TV';

  @override
  String get signOut => 'Se déconnecter';

  @override
  String get yourChannelLineup =>
      'Votre grille de chaînes est effacée. Les icônes personnalisées sont conservées.';

  @override
  String get signOut2 => 'Se déconnecter ?';

  @override
  String get nothingWasReset => 'Rien n\'a été réinitialisé';

  @override
  String get reset => 'Réinitialiser';

  @override
  String get rebuildsTheDefault =>
      'Recrée les chaînes par défaut à partir de votre bibliothèque. Les noms, icônes et numéros modifiés sont réinitialisés. Les chaînes ajoutées sont conservées. Une sauvegarde est d\'abord enregistrée pour pouvoir les récupérer dans Sauvegarde et restauration.';

  @override
  String get resetChannelLineup => 'Réinitialiser la grille ?';

  @override
  String get resetChannelLineup2 => 'Réinitialiser la grille';

  @override
  String get refreshLibrary => 'Actualiser la bibliothèque';

  @override
  String get refreshingLibrary => 'Actualisation de la bibliothèque…';

  @override
  String get servers => 'Serveurs';

  @override
  String get manageServers => 'Gérer les serveurs';

  @override
  String get phoneRemote => 'Télécommande';

  @override
  String get profiles => 'Profils';

  @override
  String get retroLook => 'Style rétro';

  @override
  String get playback => 'Lecture';

  @override
  String get switchProfile => 'Changer de profil';

  @override
  String get sleepTimer => 'Minuteur de veille';

  @override
  String get backToTv => 'Retour à la TV';

  @override
  String get removeAll => 'Tout retirer';

  @override
  String pairedLastUsed(Object paired, Object lastUsed) {
    return 'associé $paired · dernière utilisation $lastUsed';
  }

  @override
  String get noPhonesPaired => 'Aucun téléphone associé pour l\'instant.';

  @override
  String get pairedPhones => 'TÉLÉPHONES ASSOCIÉS';

  @override
  String get blockedByThis => 'Bloqué par le pare-feu de cet ordinateur';

  @override
  String get someWiFi =>
      'Certains réseaux Wi-Fi isolent les appareils (isolation AP ou client). Si le téléphone ne se connecte toujours pas, désactivez ce réglage pour votre Wi-Fi.';

  @override
  String get thePhoneHas =>
      'Le téléphone doit être sur le même Wi-Fi que cette TV, pas sur un réseau invité ou des données mobiles.';

  @override
  String get ifThePhone =>
      'Si le téléphone ne se connecte pas, le pare-feu de cet ordinateur le bloque peut-être. Ouvrez un terminal sur cet ordinateur et exécutez :';

  @override
  String get checkAgain => 'Vérifier de nouveau';

  @override
  String get thenChooseCheck => 'Puis choisissez Vérifier de nouveau.';

  @override
  String get thisComputersFirewall =>
      'Le pare-feu de cet ordinateur empêche les téléphones d\'atteindre la télécommande. Pour les autoriser, ouvrez un terminal sur cet ordinateur et exécutez :';

  @override
  String get notConfirmedYet =>
      'Pas encore confirmé · aucun téléphone connecté';

  @override
  String get working => 'Fonctionne';

  @override
  String workingLastUsed(Object name, Object lastUsed) {
    return 'Fonctionne · dernière utilisation par $name, $lastUsed';
  }

  @override
  String get theRemoteIs => 'La télécommande est désactivée.';

  @override
  String get orScanThe =>
      'ou scannez le code avec l\'appareil photo du téléphone.';

  @override
  String get andEnter => 'et saisissez  ';

  @override
  String get onYourPhoneOpen => 'SUR VOTRE TÉLÉPHONE, OUVREZ';

  @override
  String get useYourPhoneAs =>
      'Utilisez votre téléphone comme télécommande : ouvrez-y une page web pour changer de chaîne, afficher le guide ou toucher une chaîne pour la regarder. Rien à installer.';

  @override
  String get everyPairedPhone =>
      'Chaque téléphone associé cesse de fonctionner comme télécommande jusqu\'à ce qu\'il scanne de nouveau le code de cet écran.';

  @override
  String get removeAllPhones => 'Retirer tous les téléphones ?';

  @override
  String get thoseDidntMatch => 'Ils ne correspondent pas. Réessayez.';

  @override
  String get enterTheSame => 'Saisissez de nouveau les 4 mêmes chiffres.';

  @override
  String get choose4Digits => 'Choisissez 4 chiffres.';

  @override
  String get thatPinIsnt => 'Ce code PIN est incorrect. Réessayez.';

  @override
  String get clock => 'HORLOGE';

  @override
  String get captions2 => 'SOUS-TITRES';

  @override
  String get audio => 'AUDIO';

  @override
  String get maximumStreamingBitrate => 'DÉBIT DE DIFFUSION MAXIMAL';

  @override
  String get converting => 'CONVERSION';

  @override
  String get afterThisLong =>
      'Après ce délai sans appui sur une touche, Nightingale TV demande si quelqu\'un regarde. Sans réponse en une minute, il se met en veille : la lecture s\'arrête et votre serveur cesse la diffusion. Pas pendant un minuteur de veille.';

  @override
  String get askIfIm => 'Demander si je regarde encore';

  @override
  String get liveTvStill =>
      'La TV en direct apparaît toujours sur le tableau de bord.';

  @override
  String get offWhatYou =>
      'Désactivé : ce que vous regardez ici ne change jamais les compteurs de lecture, marques de visionnage ou points de reprise sur votre serveur, et n\'apparaît pas sur son tableau de bord.';

  @override
  String get pauseSkipAnd =>
      'Mettez en pause, sautez et relancez ce qui passe. Désactivé : chaque chaîne suit l\'horaire, comme la télévision en continu.';

  @override
  String get pauseAndRewind => 'Pause et retour en arrière';

  @override
  String get showsTheTime => 'Affiche l\'heure dans le coin de l\'image.';

  @override
  String get onScreenClock => 'Horloge à l\'écran';

  @override
  String get showACountdown =>
      'Affiche un compte à rebours avant le début des publicités et avant le retour du programme.';

  @override
  String get breakNotices => 'Annonces de pause';

  @override
  String get theSizeOf =>
      'La taille des sous-titres sur tous les programmes et chaînes.';

  @override
  String get whileItsOn =>
      'Lorsqu\'il est activé, le son surround (Dolby, DTS) est décodé par cet appareil au lieu d\'être transmis à un récepteur.';

  @override
  String get evensOutThe =>
      'Égalise le volume pendant que vous regardez : les publicités et programmes forts sont baissés, les faibles montés, sans avoir à prendre la télécommande.';

  @override
  String get volumeLeveling => 'Égalisation du volume';

  @override
  String get pickALower =>
      'Choisissez un débit plus bas si les émissions se bloquent ou saccadent en Wi-Fi ou à distance. Original n\'est jamais converti à cause du débit.';

  @override
  String get connectedThroughPlex =>
      'Connecté via Plex Relay : la qualité est limitée.';

  @override
  String get offNightingaleTv =>
      'Désactivé : Nightingale TV lit toujours vos fichiers originaux en pleine qualité et votre serveur n\'a aucun travail supplémentaire. Activé : votre serveur convertit une série ou un film uniquement s\'il dépasse le débit maximal ou si le fichier original ne se lit pas. La conversion utilise le processeur ou la carte graphique de votre serveur. Les publicités lisent toujours les fichiers originaux.';

  @override
  String get transcodeOnlyIf =>
      'Convertir seulement si nécessaire (expérimental)';

  @override
  String get longerVideosAd =>
      'Les vidéos plus longues (compilations de publicités) sont découpées en publicités, aux chapitres ou lorsque l\'image devient noire et silencieuse.';

  @override
  String get videosOf5 =>
      'Les vidéos de 5 secondes à 3 minutes forment chacune un clip.';

  @override
  String get commercialsFillBreaks =>
      'Les publicités remplissent les pauses. Réglez le type sur Jingles pour les habillages de chaîne et les clips « Nous revenons tout de suite ».';

  @override
  String get bumpersTakeAt =>
      'Les jingles occupent au plus la moitié d\'une pause, sauf en pré-roll. Un jingle trop long est ignoré.';

  @override
  String stillToSplit(Object unsplit) {
    return '$unsplit à découper';
  }

  @override
  String longOnesSplit(int reelsCount) {
    String _temp0 = intl.Intl.pluralLogic(
      reelsCount,
      locale: localeName,
      other: '$reelsCount longues vidéos découpées en clips',
      one: '$reelsCount longue vidéo découpée en clips',
    );
    return '$_temp0';
  }

  @override
  String get deletePool => 'Supprimer le groupe';

  @override
  String get addFolders => 'Ajouter des dossiers…';

  @override
  String get libraryLabel2 => 'Bibliothèque';

  @override
  String get noFoldersYet => 'Aucun dossier pour l\'instant.';

  @override
  String get folders2 => 'DOSSIERS';

  @override
  String get type => 'TYPE';

  @override
  String get poolName => 'Nom du groupe';

  @override
  String get commercialPool => 'Groupe de publicités';

  @override
  String get itsVideosGo =>
      'Ses vidéos retournent sur vos chaînes habituelles. Les pauses qui y puisaient utilisent désormais tous les groupes.';

  @override
  String get now => 'Maintenant';

  @override
  String get watch => 'Regarder';

  @override
  String get tuning2 => 'Réglage…';

  @override
  String get fullScreen => 'Plein écran';

  @override
  String get noChannels => 'Aucune chaîne';

  @override
  String get theirChannelsProgramming =>
      'Ses chaînes, blocs de programmes et réglages sont supprimés, et cette TV est déconnectée de son serveur.';

  @override
  String delete3(Object name) {
    return 'Supprimer $name ?';
  }

  @override
  String get giveTheProfile => 'Donnez un nom au profil.';

  @override
  String get deleteProfile => 'Supprimer le profil';

  @override
  String get removePin => 'Retirer le code PIN';

  @override
  String get setAPin => 'Définir un code PIN';

  @override
  String get changePin => 'Changer le code PIN';

  @override
  String get noPinAnyone =>
      'Pas de code PIN. Tout le monde peut ouvrir ce profil.';

  @override
  String get lockedThePin =>
      'Verrouillé. Le code PIN est nécessaire pour ouvrir ce profil.';

  @override
  String get pin => 'Code PIN';

  @override
  String get showsAndMoviesWith =>
      'Les séries et films sans classification sont exclus.';

  @override
  String get allowedToWatch => 'PEUT REGARDER';

  @override
  String get kid => 'Enfant';

  @override
  String get grownUp => 'Adulte';

  @override
  String get whoItsFor => 'POUR QUI';

  @override
  String get color2 => 'COULEUR';

  @override
  String get editProfile => 'Modifier le profil';

  @override
  String get newProfile => 'Nouveau profil';

  @override
  String get watchingNow => 'Regarde maintenant';

  @override
  String get noPin => 'Pas de code PIN';

  @override
  String get pinLocked => 'Verrouillé par code PIN';

  @override
  String kid2(Object label, Object description) {
    return 'Enfant · $label ($description)';
  }

  @override
  String get addProfile => 'Ajouter un profil';

  @override
  String get everyoneGetsTheir =>
      'Chacun a sa propre connexion au serveur, ses chaînes et ses blocs de programmes. Les profils enfants ne voient que les séries et films adaptés à leur âge.';

  @override
  String enterSPin(Object name) {
    return 'Saisissez le code PIN de $name';
  }

  @override
  String get whosWatching => 'Qui regarde ?';

  @override
  String get moveOkChoose2 => '◀▶ Déplacer    OK Choisir';

  @override
  String get enterAGrownUps => 'Saisissez le code PIN d\'un adulte.';

  @override
  String get grownUpsOnly => 'Réservé aux adultes';

  @override
  String get yourChannelYour => 'Votre chaîne, votre style';

  @override
  String get testPattern => 'Mire de test';

  @override
  String get upNext8 => 'À SUIVRE  ·  20:00';

  @override
  String get thisDevice => 'CET APPAREIL';

  @override
  String get glow => 'LUEUR';

  @override
  String get curvature => 'COURBURE';

  @override
  String get vignette => 'VIGNETTE';

  @override
  String get mask => 'MASQUE';

  @override
  String get lines => 'LIGNES';

  @override
  String get scanlines => 'LIGNES DE BALAYAGE';

  @override
  String get customCrtStyle => 'STYLE CRT PERSONNALISÉ';

  @override
  String accent(Object label) {
    return 'ACCENT ($label)';
  }

  @override
  String get overlayTheme => 'THÈME D\'INCRUSTATION';

  @override
  String get crtEffect => 'EFFET CRT';

  @override
  String get surround => 'ENTOURAGE';

  @override
  String get pictureShape => 'FORME DE L\'IMAGE';

  @override
  String get surroundImage => 'Image d\'entourage';

  @override
  String get notAvailableOn => 'Non disponible sur cet appareil';

  @override
  String get offTurnsOff =>
      'Désactivé coupe tous les effets CRT sur cet appareil uniquement. La forme de l\'image, l\'entourage et les thèmes d\'incrustation restent inchangés.';

  @override
  String get effectsOnThis => 'Effets sur cet appareil';

  @override
  String get retroLook2 => 'STYLE RÉTRO';

  @override
  String get theseSettingsApply =>
      'Ces réglages s\'appliquent aux écrans où l\'appli est ouverte. Ils ne s\'appliquent pas à l\'export TV en direct.';

  @override
  String get sameAsThe => 'Comme le profil';

  @override
  String get streamsFromThis =>
      'Les flux de ce serveur restent en dessous. La limite du profil (Lecture) s\'applique toujours : la plus basse l\'emporte.';

  @override
  String qualityLimit(Object name) {
    return 'Limite de qualité · $name';
  }

  @override
  String mbps(Object toStringAsFixed) {
    return '$toStringAsFixed Mbit/s';
  }

  @override
  String get itsProgramsLeave =>
      'Ses programmes quittent vos chaînes, qui gardent leurs numéros. Les sources et dossiers de publicités qu\'il contient sont indiqués comme introuvables jusqu\'à ce que vous les changiez.';

  @override
  String remove3(Object name) {
    return 'Retirer $name ?';
  }

  @override
  String get signingOutOf =>
      'Déconnecter ce profil change son serveur principal.';

  @override
  String signedInAs(Object user) {
    return 'Connecté en tant que $user';
  }

  @override
  String get mainServer => 'Serveur principal';

  @override
  String get qualityLimit2 => 'Limite de qualité';

  @override
  String get moveDown => 'Descendre';

  @override
  String get moveUp => 'Monter';

  @override
  String get signInAgain => 'Se reconnecter';

  @override
  String get programsFromEvery =>
      'Les programmes de tous les serveurs rejoignent une même grille. Un titre présent sur plusieurs serveurs est lu depuis le premier de cette liste qui répond (Lire depuis) ; s\'il ne répond plus, le suivant prend le relais.';

  @override
  String get sleepingPressAny =>
      'En veille · Appuyez sur une touche pour regarder';

  @override
  String goingToSleep(Object seconds) {
    return 'Mise en veille dans $seconds';
  }

  @override
  String get goingToSleep2 => 'Mise en veille';

  @override
  String goingToSleepIn(Object hint) {
    return 'Mise en veille dans 1 minute. $hint';
  }

  @override
  String get pressAnyButton =>
      'Appuyez sur une touche pour continuer à regarder';

  @override
  String goingToSleepIn0(Object padLeft) {
    return 'Mise en veille dans 0:$padLeft';
  }

  @override
  String get keepWatching => 'Continuer à regarder';

  @override
  String get areYouStill => 'Regardez-vous toujours ?';

  @override
  String sleepTimerMin(Object left) {
    return 'Minuteur de veille · $left min restantes';
  }

  @override
  String get whatsOnNow => 'Ce qui passe n\'a pas d\'heure de fin fixe.';

  @override
  String endOfThis(Object programEnd) {
    return 'Fin de ce programme · $programEnd';
  }

  @override
  String get endOfThisProgram => 'Fin de ce programme';

  @override
  String get moveOkToggle => '▲▼◀▶ Déplacer    OK Basculer    ESC Annuler';

  @override
  String get usedWhenNo =>
      'Utilisé quand aucune série n\'est choisie. Restreint aussi les films.';

  @override
  String get genres2 => 'GENRES';

  @override
  String get includeMovies => 'Inclure les films';

  @override
  String get add2 => 'Ajouter…';

  @override
  String get notFoundOn => 'Introuvable sur le serveur';

  @override
  String get collectionsFolders => 'COLLECTIONS ET DOSSIERS';

  @override
  String get playOrder => 'ORDRE DE LECTURE';

  @override
  String get clear => 'Effacer';

  @override
  String get shows2 => 'SÉRIES';

  @override
  String get pickSomethingTo => 'Choisissez quelque chose à diffuser.';

  @override
  String everyMovie(Object genreText) {
    return 'chaque film $genreText';
  }

  @override
  String placedMovies(Object genreText) {
    return 'des films $genreText';
  }

  @override
  String get placedMovies2 => 'des films';

  @override
  String get everyMovie2 => 'chaque film';

  @override
  String everyShow(Object genreText) {
    return 'chaque série $genreText';
  }

  @override
  String placedShows(Object genreText) {
    return 'des séries $genreText';
  }

  @override
  String get placedShows2 => 'des séries';

  @override
  String or(Object genresCount, Object last) {
    return '$genresCount ou $last';
  }

  @override
  String decadesGenres(Object decades, Object genres) {
    return '$decades $genres';
  }

  @override
  String get settingUpYour => 'Configuration de vos chaînes';

  @override
  String get couldntLoadYour => 'Impossible de charger votre bibliothèque';

  @override
  String upNext(Object title) {
    return 'À suivre : $title';
  }

  @override
  String firstUp(Object title) {
    return 'Pour commencer : $title';
  }

  @override
  String backTo(Object title) {
    return 'Retour à $title';
  }

  @override
  String programmingResumesIn(Object left) {
    return 'Reprise des programmes dans $left';
  }

  @override
  String inLabel(Object commercialBreakLabel, Object left) {
    return '$commercialBreakLabel dans $left';
  }

  @override
  String startingWith(Object title) {
    return 'Commence par $title';
  }

  @override
  String upNext2(Object start) {
    return 'À SUIVRE  ·  $start';
  }

  @override
  String next2(Object start, Object title) {
    return 'Ensuite $start : $title';
  }

  @override
  String backOn(Object backOnAir) {
    return 'De retour $backOnAir';
  }

  @override
  String get offTheAir2 => 'Hors antenne';

  @override
  String get commercialBreak => 'Pause publicitaire';

  @override
  String tryingAgainAt(Object end) {
    return 'Nouvel essai à $end';
  }

  @override
  String get exitFullScreen => 'Quitter le plein écran';

  @override
  String get guide2 => 'Guide';

  @override
  String thereIsNo(Object number) {
    return 'La chaîne $number n\'existe pas';
  }

  @override
  String get liveChannelsCant =>
      'Les chaînes en direct ne peuvent pas être mises en pause';

  @override
  String get curvatureAndGlow =>
      'Courbure et lueur désactivées : cet appareil ne suit pas';

  @override
  String get pressBackAgain => 'Appuyez de nouveau sur Retour pour quitter';

  @override
  String backAt(Object backAt) {
    return 'Retour à $backAt';
  }

  @override
  String get live => 'DIRECT';

  @override
  String get newLabel => 'NOUVEAU';

  @override
  String nowPlayingOn(Object name) {
    return 'EN COURS SUR $name';
  }

  @override
  String ch(Object padLeft) {
    return 'CH $padLeft';
  }

  @override
  String get paused => 'EN PAUSE';

  @override
  String get seekBar => 'Barre de lecture';

  @override
  String get live2 => 'Direct';

  @override
  String get forward30 => 'Avancer 30';

  @override
  String get pause => 'Pause';

  @override
  String get play => 'Lecture';

  @override
  String get back10 => 'Reculer 10';

  @override
  String get restart => 'Reprendre au début';

  @override
  String somethingWentWrong2(Object status) {
    return 'Une erreur s\'est produite ($status).';
  }

  @override
  String get thatIsTooBig => 'C\'est trop volumineux.';

  @override
  String get notFound => 'Introuvable.';

  @override
  String get youCantDo => 'Vous ne pouvez pas faire cela.';

  @override
  String get cantReachThe =>
      'Impossible de joindre le serveur. Vérifiez qu\'il fonctionne.';

  @override
  String signOut3(Object userName) {
    return 'Déconnecter $userName';
  }

  @override
  String get changePassword => 'Changer le mot de passe';

  @override
  String get users => 'Utilisateurs';

  @override
  String get backups2 => 'Sauvegardes';

  @override
  String get serverAndSign => 'Serveur et connexion';

  @override
  String get channels5 => 'Chaînes';

  @override
  String get thatProfileIsntYours =>
      'Ce profil n\'est pas le vôtre ou il n\'existe plus.';

  @override
  String get download => 'Télécharger';

  @override
  String get itReplacesThe =>
      'Cela remplace les profils, chaînes et réglages ici.';

  @override
  String get restoreThisBackup => 'Restaurer cette sauvegarde ?';

  @override
  String get restoring => 'Restauration…';

  @override
  String get restoreFromAFile => 'Restaurer depuis un fichier…';

  @override
  String get downloadABackup => 'Télécharger une sauvegarde maintenant';

  @override
  String get aBackupHoldsThe =>
      'Une sauvegarde contient les profils, chaînes, blocs, logos, réglages d\'export et comptes utilisateurs (jamais les mots de passe ni les jetons de connexion).';

  @override
  String get restoredTheBackup2 => 'Sauvegarde restaurée.';

  @override
  String fromItReplaces(Object whenValue, Object device, Object profiles) {
    return 'Du $whenValue ($device) : $profiles. Cela remplace les profils, chaînes et réglages ici.';
  }

  @override
  String nextAiring2(Object start, Object end) {
    return 'Prochaine diffusion : $start $end';
  }

  @override
  String programsInIts(Object total) {
    return 'Programmes dans sa liste : $total';
  }

  @override
  String get workingOutWhat => 'Calcul du contenu…';

  @override
  String get later => 'Plus tard';

  @override
  String get earlier => 'Plus tôt';

  @override
  String get eachAiringPlays =>
      'Chaque diffusion joue dans l\'ordre les épisodes suivants de chaque place, puis recommence s\'il reste du temps.';

  @override
  String get aLineupOf => 'Une grille de séries';

  @override
  String get whatItPlays2 => 'Ce qui est diffusé';

  @override
  String get onlyPartOf => 'Seulement une partie de l\'année';

  @override
  String get runsPastMidnight => 'Continue après minuit le jour suivant.';

  @override
  String get whenLabel => 'Quand';

  @override
  String get aNewChannelFor => 'Une nouvelle chaîne pour ce bloc';

  @override
  String get channel3 => 'Chaîne';

  @override
  String get blocks => 'Blocs';

  @override
  String get newBlock => 'Nouveau bloc';

  @override
  String get programmingBlock => 'Bloc de programmes';

  @override
  String get aBlockTakes =>
      'Un bloc prend le contrôle d\'une chaîne à heures fixes : « Dessins animés du samedi matin », le samedi de 7 h à midi.';

  @override
  String get overlayTheme2 => 'Thème d\'incrustation';

  @override
  String get crtEffect2 => 'Effet CRT';

  @override
  String get chooseSurroundImage => 'Choisir une image d\'entourage…';

  @override
  String get surround2 => 'Entourage';

  @override
  String get pictureShape2 => 'Forme de l\'image';

  @override
  String get chooseOfflineImage => 'Choisir une image hors antenne…';

  @override
  String get fillerPool2 => 'Groupe de remplissage';

  @override
  String minutes(Object inMinutes) {
    return '$inMinutes minutes';
  }

  @override
  String get slotLength2 => 'Durée du créneau';

  @override
  String get everyProgramStarts =>
      'Chaque programme démarre à l\'heure. Le remplissage complète le reste de chaque créneau.';

  @override
  String get itLeavesThe => 'Elle quitte la grille.';

  @override
  String get itsProgrammingBlocks =>
      'Ses blocs de programmes sont également retirés.';

  @override
  String get removeThisChannel => 'Retirer cette chaîne';

  @override
  String get channelLogo2 => 'Logo de la chaîne';

  @override
  String get editCustomBreaks => 'Modifier les pauses personnalisées…';

  @override
  String get musicChannelsOnlyShuffle =>
      'Les chaînes musicales sont uniquement en aléatoire, jamais deux fois de suite le même artiste.';

  @override
  String get playOrder2 => 'Ordre de lecture';

  @override
  String get saveWhatIt => 'Enregistrer le contenu';

  @override
  String get canBeA =>
      'Peut être la chaîne d\'origine d\'une série pour ses derniers épisodes.';

  @override
  String get hiddenFromThe => 'Masquée du guide';

  @override
  String get chooseIcon => 'Choisir une icône…';

  @override
  String get icon => 'Icône';

  @override
  String get saveNameAnd => 'Enregistrer le nom et le numéro';

  @override
  String get aChannelAlready =>
      'Une chaîne déjà sur ce numéro échange sa place avec celle-ci.';

  @override
  String get number3 => 'Numéro';

  @override
  String get nameAndNumber => 'Nom et numéro';

  @override
  String get decadesNoneAny => 'Décennies (aucune : toutes)';

  @override
  String get genresNoneAny => 'Genres (aucun : tous)';

  @override
  String musicVideos(Object musicVideos) {
    return 'Clips ($musicVideos)';
  }

  @override
  String songs(Object songs) {
    return 'Morceaux ($songs)';
  }

  @override
  String get newMusicChannel => 'Nouvelle chaîne musicale';

  @override
  String get aNightlySlot =>
      'Un créneau nocturne pour les derniers épisodes des séries, sur la chaîne d\'origine de chacune.';

  @override
  String get mainSettings => 'Réglages principaux';

  @override
  String get glow2 => 'Lueur';

  @override
  String get curvature2 => 'Courbure';

  @override
  String get vignette2 => 'Vignette';

  @override
  String get mask2 => 'Masque';

  @override
  String get lines2 => 'Lignes';

  @override
  String get scanlines2 => 'Lignes de balayage';

  @override
  String get customCrtStyle2 => 'Style CRT personnalisé';

  @override
  String accent2(Object label) {
    return 'Accent ($label)';
  }

  @override
  String get hidden => 'Masquée';

  @override
  String get blockChannel2 => 'Chaîne de blocs';

  @override
  String live3(Object source) {
    return 'Direct · $source';
  }

  @override
  String ofChannels2(Object shownCount, Object channelsCount) {
    return 'Chaînes : $shownCount sur $channelsCount';
  }

  @override
  String get searchChannels => 'Rechercher des chaînes';

  @override
  String get resetLineup => 'Réinitialiser la grille';

  @override
  String get everyChannelEdit =>
      'Toutes les modifications de chaînes sont annulées et la grille par défaut est recréée. Les chaînes ajoutées sont conservées. Une sauvegarde est d\'abord enregistrée.';

  @override
  String get musicChannel => 'Chaîne musicale';

  @override
  String get newBlockChannel => 'Nouvelle chaîne de blocs';

  @override
  String get channelsOwnPlans => 'Plans propres aux chaînes';

  @override
  String get setTypeBumpers => 'Définir le type : Jingles';

  @override
  String get setTypeCommercials => 'Définir le type : Publicités';

  @override
  String get chooseFolders2 => 'Choisir des dossiers…';

  @override
  String get plansThatDrew =>
      'Les plans qui y puisaient utilisent désormais tous les groupes, et ses vidéos retournent sur les chaînes.';

  @override
  String get renamePool => 'Renommer le groupe';

  @override
  String get poolActions => 'Actions du groupe';

  @override
  String get aPoolIs =>
      'Un groupe est un ensemble de dossiers de bibliothèque dont les vidéos remplissent les pauses au lieu d\'être diffusées. Son type indique si ses clips passent comme publicités ou comme jingles, qui ouvrent et ferment les pauses.';

  @override
  String get pools2 => 'Groupes';

  @override
  String get breaks => 'Pauses';

  @override
  String clipsInAll(Object clips) {
    return 'Clips dans tous les groupes de publicités : $clips';
  }

  @override
  String get tunerAddress => 'Adresse du tuner';

  @override
  String get changePort => 'Changer le port';

  @override
  String get exportThisProfile => 'Exporter ce profil';

  @override
  String get letsPlexAnd =>
      'Permet à Plex et à d\'autres de trouver les tuners sur le réseau.';

  @override
  String get discovery2 => 'Découverte';

  @override
  String get encoder2 => 'Encodeur';

  @override
  String automaticOnThis(Object streamLimitInUse) {
    return 'Automatique : $streamLimitInUse sur cette machine.';
  }

  @override
  String get streamsAtOnce2 => 'Flux simultanés';

  @override
  String get quality2 => 'Qualité';

  @override
  String get settings => 'Réglages';

  @override
  String get eachExportedProfile =>
      'Chaque profil exporté est un tuner pour Plex, Jellyfin ou Emby. Ajoutez-le dans leurs réglages DVR par son adresse.';

  @override
  String get channelsInThis => 'Chaînes de ce groupe';

  @override
  String get chooseChannels3 => 'Choisir des chaînes…';

  @override
  String channels7(Object channelIds) {
    return 'Chaînes : $channelIds';
  }

  @override
  String get itsChannelsStay => 'Ses chaînes restent dans la grille.';

  @override
  String get renameGroup => 'Renommer le groupe';

  @override
  String get groupActions => 'Actions du groupe';

  @override
  String get yourGroup => 'Votre groupe';

  @override
  String get theOrderOf =>
      'L\'ordre des onglets dans le guide et ceux qui sont affichés.';

  @override
  String get guideTabs => 'Onglets du guide';

  @override
  String get make => 'Créer';

  @override
  String get breaksBetweenPrograms => 'Pauses entre les programmes';

  @override
  String breaksInside2(int mids) {
    String _temp0 = intl.Intl.pluralLogic(
      mids,
      locale: localeName,
      other: '$mids pauses incluses',
      one: '$mids pause incluse',
    );
    return '$_temp0';
  }

  @override
  String songs2(Object songs) {
    return 'Morceaux : $songs';
  }

  @override
  String get newEpisode => 'Nouvel épisode';

  @override
  String get noChannelsYet2 => 'Aucune chaîne pour l\'instant.';

  @override
  String get noGuide => 'Pas de guide';

  @override
  String get noneShown => 'Aucune affichée';

  @override
  String get allShown => 'Toutes affichées';

  @override
  String channels8(Object name) {
    return '$name : chaînes';
  }

  @override
  String get orChooseA => 'Ou choisir un fichier de guide…';

  @override
  String get emptyThePlaylists =>
      'Vide : le guide de la liste de lecture, si elle en indique un.';

  @override
  String get guideAddressXmltv => 'Adresse du guide (XMLTV, facultatif)';

  @override
  String get orChooseAPlaylist => 'Ou choisir un fichier de liste de lecture…';

  @override
  String get leaveEmptyToKeep =>
      'Laissez vide pour conserver le fichier de liste de lecture.';

  @override
  String get httpPlaylistM3u => 'http://…/playlist.m3u';

  @override
  String get files => 'Fichiers';

  @override
  String get itsChannelsJoin =>
      'Ses chaînes s\'ajoutent tant que ce profil est connecté à ce serveur.';

  @override
  String guide3(Object guideFile) {
    return 'Guide : $guideFile';
  }

  @override
  String playlistFile2(Object playlistFile) {
    return 'Fichier de liste de lecture : $playlistFile';
  }

  @override
  String refreshed2(Object last, Object context) {
    return 'Actualisé $last $context';
  }

  @override
  String get itsChannelsLeaveThe =>
      'Ses chaînes quittent la grille, les groupes et les favoris.';

  @override
  String read(Object fetched, Object context) {
    return 'Lu $fetched $context.';
  }

  @override
  String showsEpisodesMovies(
    Object series,
    Object episodes,
    Object movies,
    Object songs,
    Object musicVideos,
    Object commercials,
  ) {
    return 'Séries : $series · Épisodes : $episodes · Films : $movies · Morceaux : $songs · Clips : $musicVideos · Vidéos publicitaires : $commercials';
  }

  @override
  String fromAs(Object server, Object user) {
    return 'Depuis $server en tant que $user.';
  }

  @override
  String libraryLabel3(Object name) {
    return '$name : bibliothèque';
  }

  @override
  String get removeThePin => 'Retirer le code PIN';

  @override
  String get pinOptional => 'Code PIN (facultatif)';

  @override
  String get newPinLeave => 'Nouveau code PIN (laissez vide pour le conserver)';

  @override
  String colour(Object i) {
    return 'Couleur $i';
  }

  @override
  String get colour2 => 'Couleur';

  @override
  String get itsChannelsBlocks =>
      'Ses chaînes, blocs et réglages sont supprimés. Une sauvegarde est d\'abord enregistrée.';

  @override
  String get exported => 'Exporté';

  @override
  String kid3(Object label) {
    return 'Enfant · $label';
  }

  @override
  String get noProfilesAre =>
      'Aucun profil ne vous est encore attribué. Demandez à un administrateur.';

  @override
  String signIn2(Object name) {
    return 'Connecter $name';
  }

  @override
  String get theLibraryIs =>
      'La bibliothèque est relue. Les programmes du serveur rejoindront les chaînes une fois terminé.';

  @override
  String get itsLibraryIs =>
      'Sa bibliothèque est lue et ses chaînes créées. Cela prend une à deux minutes.';

  @override
  String isSignedIn(Object name) {
    return '$name est connecté.';
  }

  @override
  String get couldntDoThat => 'Cela n\'a pas fonctionné. Réessayez.';

  @override
  String get itsChannelsStayIt =>
      'Ses chaînes restent. Une connexion est nécessaire pour la lecture.';

  @override
  String signOut4(Object name) {
    return 'Déconnecter $name ?';
  }

  @override
  String get signingIn => 'Connexion…';

  @override
  String wasSignedIn(Object server, Object user) {
    return 'Était connecté à $server en tant que $user. Reconnectez-vous.';
  }

  @override
  String signedInTo(Object server, Object user) {
    return 'Connecté à $server en tant que $user.';
  }

  @override
  String get profileName => 'Nom du profil';

  @override
  String get nameAProfile =>
      'Nommez un profil, connectez-le à votre serveur multimédia, et ses chaînes sont créées et exportées.';

  @override
  String get chooseABackup => 'Choisir un fichier de sauvegarde…';

  @override
  String get moveAHousehold =>
      'Transférez ici un foyer depuis une TV ou un autre serveur : ses profils, chaînes, blocs, logos et réglages d\'export.';

  @override
  String get restoreABackup => 'Restaurer une sauvegarde';

  @override
  String get theServerIs => 'Le serveur démarre…';

  @override
  String get itsProgramsLeaveThe =>
      'Ses programmes quittent les chaînes, qui gardent leurs numéros. Les sources et dossiers de publicités qu\'il contient sont indiqués comme introuvables jusqu\'à ce que vous les changiez.';

  @override
  String addAServerTo(Object name) {
    return 'Ajouter un serveur à $name';
  }

  @override
  String servers2(Object name) {
    return '$name : serveurs';
  }

  @override
  String get makeAccountAnd => 'Créer le compte et se connecter';

  @override
  String get setPasswordAnd => 'Définir le mot de passe et se connecter';

  @override
  String get passwordAgain => 'Confirmer le mot de passe';

  @override
  String get atLeast8 => 'Au moins 8 caractères.';

  @override
  String get userName => 'Nom d\'utilisateur';

  @override
  String get adminAccount => 'Compte administrateur';

  @override
  String get makeTheFirst => 'Créez le premier compte administrateur.';

  @override
  String get setANew =>
      'Définissez un nouveau mot de passe pour un compte administrateur.';

  @override
  String get thisSetupLink =>
      'Ce lien de configuration a déjà servi ou provient d\'un démarrage antérieur. Ouvrez le plus récent dans le journal du serveur, ou connectez-vous.';

  @override
  String get thePasswordsDont => 'Les mots de passe ne correspondent pas.';

  @override
  String get newPasswordAgain => 'Confirmer le nouveau mot de passe';

  @override
  String get newPassword => 'Nouveau mot de passe';

  @override
  String get currentPassword => 'Mot de passe actuel';

  @override
  String get passwordChangedYour =>
      'Mot de passe changé. Vos autres navigateurs sont déconnectés.';

  @override
  String get theNewPasswords =>
      'Les nouveaux mots de passe ne correspondent pas.';

  @override
  String get theyAreSigned =>
      'Cette personne est déconnectée et ne peut plus se reconnecter.';

  @override
  String get cantSignIn => 'Connexion impossible, déconnecté partout.';

  @override
  String get usersReachOnly =>
      'Les utilisateurs n\'accèdent qu\'aux profils ci-dessous.';

  @override
  String get adminsCanDo =>
      'Les administrateurs peuvent tout faire, sur tous les profils.';

  @override
  String get admin => 'Administrateur';

  @override
  String get user => 'Utilisateur';

  @override
  String get leaveEmptyToKeepIt =>
      'Laissez vide pour le conserver. En définir un déconnecte cette personne ailleurs.';

  @override
  String get needsAPassword =>
      'A besoin d\'un mot de passe pour pouvoir se connecter.';

  @override
  String get addUser => 'Ajouter un utilisateur';

  @override
  String get needsAPassword2 => 'A besoin d\'un mot de passe';

  @override
  String get noProfiles => 'Aucun profil';

  @override
  String get pad => 'Compléter';

  @override
  String clips4(Object name, Object clips) {
    return '$name  ·  Clips : $clips';
  }

  @override
  String get clipsFrom2 => 'Clips de';

  @override
  String get channelsUsingItGo =>
      'Les chaînes qui l\'utilisent reviennent à une icône intégrée.';

  @override
  String get uploading => 'Envoi…';

  @override
  String get noneOfYourShows =>
      'Aucune de vos séries n\'a d\'image de logo sur votre serveur.';

  @override
  String get chooseAnIcon => 'Choisir une icône';

  @override
  String get couldntCopySelect =>
      'Copie impossible. Sélectionnez le texte et copiez-le.';

  @override
  String copy(Object label) {
    return 'Copier $label';
  }

  @override
  String get home => 'Accueil';

  @override
  String get thereIsNoPage => 'Il n\'y a pas de page ici.';

  @override
  String get enterPin => 'Saisir le code PIN';

  @override
  String get thisIsA =>
      'C\'est un profil enfant. Modifier ses réglages nécessite le code PIN d\'un adulte.';

  @override
  String hasAPin(Object name) {
    return '$name a un code PIN.';
  }

  @override
  String get profile => 'Profil';

  @override
  String get changingAKid =>
      'Modifier les réglages d\'un profil enfant nécessite le code PIN d\'un profil adulte.';

  @override
  String get aGrownUps => 'Le code PIN d\'un adulte';

  @override
  String get thisProfile => 'ce profil';

  @override
  String movies3(Object movies) {
    return 'Films ($movies)';
  }

  @override
  String get shows3 => 'Séries';

  @override
  String remove4(Object label) {
    return 'Retirer $label';
  }

  @override
  String notFoundOnThe(Object label) {
    return '$label · Introuvable sur le serveur';
  }

  @override
  String get dragACollection =>
      'Faites glisser ici une collection, un dossier ou un film, ou utilisez son bouton Ajouter.';

  @override
  String get collectionsAndFolders => 'Collections et dossiers';

  @override
  String add3(Object name) {
    return 'Ajouter $name';
  }

  @override
  String added2(Object name) {
    return '$name ajouté';
  }

  @override
  String get dragToAdd => 'Faire glisser pour ajouter';

  @override
  String get languageAutomatic => 'Automatique';

  @override
  String dateAtTime(String date, String time) {
    return '$date à $time';
  }

  @override
  String connectingTo(Object server) {
    return 'Connexion à $server…';
  }

  @override
  String get yourServerLower => 'votre serveur';

  @override
  String noServerFoundAt(Object address) {
    return 'Aucun serveur Jellyfin, Emby ou Plex trouvé à $address.';
  }

  @override
  String captionsValue(Object name) {
    return 'Sous-titres : $name';
  }

  @override
  String channelOverrides(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chaînes ont leur propre réglage (Modifier les chaînes).',
      one: '$count chaîne a son propre réglage (Modifier les chaînes).',
    );
    return '$_temp0';
  }

  @override
  String noShowLogosOn(Object kind) {
    return 'Aucune de vos séries n\'a d\'image de logo sur votre serveur $kind.';
  }

  @override
  String fileChosen(Object name) {
    return 'Fichier : $name';
  }

  @override
  String get theOneChosenBefore => 'celui choisi précédemment';

  @override
  String streamingChannels(
    int count,
    Object channels,
    Object viewers,
    Object running,
    Object limit,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Diffusion des chaînes $channels vers $viewers spectateur(s). $running flux utilisés sur $limit.',
      one:
          'Diffusion de la chaîne $channels vers $viewers spectateur(s). $running flux utilisés sur $limit.',
    );
    return '$_temp0';
  }

  @override
  String exportThisLineup(Object name) {
    return '$name : exporter cette grille';
  }

  @override
  String exportThisLineupKid(Object name) {
    return '$name (enfant) : exporter cette grille';
  }

  @override
  String encoderInUse(Object encoder) {
    return 'Encodeur utilisé : $encoder';
  }

  @override
  String get checking => 'vérification…';

  @override
  String countShows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count séries',
      one: '$count série',
    );
    return '$_temp0';
  }

  @override
  String countEpisodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count épisodes',
      one: '$count épisode',
    );
    return '$_temp0';
  }

  @override
  String countMovies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count films',
      one: '$count film',
    );
    return '$_temp0';
  }

  @override
  String countSongs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count morceaux',
      one: '$count morceau',
    );
    return '$_temp0';
  }

  @override
  String countMusicVideos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips',
      one: '$count clip',
    );
    return '$_temp0';
  }

  @override
  String countHidden(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count masquées',
      one: '$count masquée',
    );
    return '$_temp0';
  }

  @override
  String countOnTheAir(int count) {
    return '$count à l\'antenne';
  }

  @override
  String countProgrammingBlocks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count blocs de programmes',
      one: '$count bloc de programmes',
    );
    return '$_temp0';
  }

  @override
  String perServerStats(Object name, Object stats) {
    return '$name : $stats';
  }

  @override
  String get yourServerHasNothingNew =>
      'Votre serveur n\'a rien de nouveau depuis la dernière actualisation. Les nouveaux fichiers apparaissent ici une fois analysés par le serveur : si vous venez d\'en ajouter, analysez d\'abord la bibliothèque sur le serveur, puis actualisez de nouveau.';

  @override
  String serverHasNothingNew(Object server) {
    return '$server n\'a rien de nouveau depuis la dernière actualisation. Les nouveaux fichiers apparaissent ici une fois analysés par le serveur : si vous venez d\'en ajouter, analysez d\'abord la bibliothèque sur le serveur, puis actualisez de nouveau.';
  }

  @override
  String get updateWatchStatusOnYourServer =>
      'Mettre à jour l\'état de visionnage sur votre serveur';

  @override
  String get updateWatchStatusOnYourServers =>
      'Mettre à jour l\'état de visionnage sur vos serveurs';

  @override
  String updateWatchStatusOn(Object name) {
    return 'Mettre à jour l\'état de visionnage sur $name';
  }

  @override
  String get poolFoldersBumpers =>
      'Chaque vidéo de ces dossiers (et de leurs sous-dossiers) ouvre et ferme les pauses, et n\'est jamais diffusée comme programme.';

  @override
  String get poolFoldersCommercials =>
      'Chaque vidéo de ces dossiers (et de leurs sous-dossiers) remplit les pauses, et n\'est jamais diffusée comme programme.';

  @override
  String get newPin => 'Nouveau code PIN';

  @override
  String namedPin(Object name) {
    return 'Code PIN de $name';
  }

  @override
  String get qualitySameAsProfile => 'Qualité : comme le profil';

  @override
  String qualityValue(Object limit) {
    return 'Qualité : $limit';
  }

  @override
  String onChannel(Object channel) {
    return 'sur $channel';
  }

  @override
  String get aChannelThatIsGone => 'une chaîne qui n\'existe plus';

  @override
  String liveFrom(Object source) {
    return 'En direct de $source';
  }

  @override
  String logoAndPremieres(Object mode, Object premieres) {
    return 'Logo $mode · Premières $premieres';
  }

  @override
  String get offLower => 'désactivé';

  @override
  String streamingNow(Object count) {
    return 'Flux en cours : $count.';
  }

  @override
  String streamingNowEncoding(Object count, Object encoder) {
    return 'Flux en cours : $count · encodage avec $encoder.';
  }

  @override
  String kindChosenChannels(Object kind, Object chosen, Object channels) {
    return '$kind · Chaînes : $chosen sur $channels';
  }

  @override
  String backupSummary(
    Object when,
    Object device,
    Object profiles,
    Object channels,
    Object blocks,
    Object logos,
  ) {
    return 'Du $when ($device) : $profiles. Chaînes : $channels, blocs de programmes : $blocks, logos : $logos.';
  }

  @override
  String get backupSavedFirst =>
      'Une sauvegarde de ce qui se trouve ici est d\'abord enregistrée.';

  @override
  String newShows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouvelles séries',
      one: '$count nouvelle série',
    );
    return '$_temp0';
  }

  @override
  String newEpisodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouveaux épisodes',
      one: '$count nouvel épisode',
    );
    return '$_temp0';
  }

  @override
  String newMovies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouveaux films',
      one: '$count nouveau film',
    );
    return '$_temp0';
  }

  @override
  String newSongs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouveaux morceaux',
      one: '$count nouveau morceau',
    );
    return '$_temp0';
  }

  @override
  String playsList(Object list) {
    return 'Diffuse $list.';
  }

  @override
  String newChannels(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouvelles chaînes',
      one: '$count nouvelle chaîne',
    );
    return '$_temp0';
  }

  @override
  String get kidRatingYoung => 'Jeunes enfants';

  @override
  String get kidRatingYoungDescription => 'TV-Y et TV-Y7';

  @override
  String get kidRatingKids => 'Enfants';

  @override
  String get kidRatingKidsDescription => 'Jusqu\'à TV-G et G';

  @override
  String get kidRatingOlder => 'Grands enfants';

  @override
  String get kidRatingOlderDescription => 'Jusqu\'à TV-PG et PG';

  @override
  String countProfilesWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count profils',
      one: '$count profil',
    );
    return '$_temp0';
  }

  @override
  String countChannelsWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chaînes',
      one: '$count chaîne',
    );
    return '$_temp0';
  }

  @override
  String countBlocksWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count blocs',
      one: '$count bloc',
    );
    return '$_temp0';
  }

  @override
  String countSlots(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count créneaux',
      one: '$count créneau',
    );
    return '$_temp0';
  }

  @override
  String videosInFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vidéos dans ses dossiers',
      one: '$count vidéo dans ses dossiers',
    );
    return '$_temp0';
  }

  @override
  String backupProfilesChannelsBlocks(
    Object profiles,
    Object channels,
    Object blocks,
  ) {
    return '$profiles · $channels · $blocks.';
  }

  @override
  String get liveLabel => 'Direct';

  @override
  String get aMidRollOpens =>
      'Un mid-roll s\'ouvre et se ferme sur un jingle, un post-roll s\'ouvre sur un jingle et un pré-roll se ferme sur un jingle. Les publicités remplissent le reste.';

  @override
  String get programsPlayBack => 'Les programmes s\'enchaînent, sans pauses.';

  @override
  String get everyShowFills =>
      'Chaque série remplit un créneau d\'une demi-heure (une heure ou plus pour les longues), pour que le guide reste à l\'heure.';

  @override
  String get chooseHowLong =>
      'Choisissez la durée de chaque pause, leur fréquence et le groupe où chacune puise.';

  @override
  String get copyAction => 'Copier';

  @override
  String get channelKidsZone => 'Zone Enfants';

  @override
  String get channelToonTv => 'Toon TV';

  @override
  String get channelLaughTrack => 'Rires en boîte';

  @override
  String get channelFamilyRoom => 'Salon Famille';

  @override
  String get channelAdventureTv => 'Aventure TV';

  @override
  String get channelSciFiFantasy => 'SF et Fantastique';

  @override
  String get channelMysteryTv => 'Mystère TV';

  @override
  String get channelDramaCentral => 'Drame Central';

  @override
  String get channelCrimeJustice => 'Crime et Justice';

  @override
  String get channelThrillTv => 'Frissons TV';

  @override
  String get channelFrightNight => 'Nuit d\'Épouvante';

  @override
  String get channelRomanceTv => 'Romance TV';

  @override
  String get channelDiscoveryZone => 'Zone Découverte';

  @override
  String get channelMusicTv => 'Musique TV';

  @override
  String get channelRealityTv => 'Téléréalité TV';

  @override
  String get channelGameShowTv => 'Jeux TV';

  @override
  String get channelFrontierTv => 'Far West TV';

  @override
  String get channelHistoryTv => 'Histoire TV';

  @override
  String get channelSportsTv => 'Sport TV';

  @override
  String get channelNewsTv => 'Actu TV';

  @override
  String get channelAllShows => 'Toutes les séries';

  @override
  String get channelMovieChannel => 'Chaîne Cinéma';

  @override
  String get channelMusicVideos => 'Clips musicaux';

  @override
  String get channelMusicRadio => 'Radio Musique';

  @override
  String get genreActionAdventure => 'Action et aventure';

  @override
  String get genreSciFiFantasy => 'SF et fantastique';

  @override
  String get genreKids => 'Enfants';

  @override
  String get genreAnimation => 'Animation';

  @override
  String get genreComedy => 'Comédie';

  @override
  String get genreFamily => 'Famille';

  @override
  String get genreDrama => 'Drame';

  @override
  String get genreCrime => 'Policier';

  @override
  String get genreMystery => 'Mystère';

  @override
  String get genreThriller => 'Thriller';

  @override
  String get genreHorror => 'Horreur';

  @override
  String get genreRomance => 'Romance';

  @override
  String get genreDocumentary => 'Documentaire';

  @override
  String get genreMusic => 'Musique';

  @override
  String get genreReality => 'Téléréalité';

  @override
  String get genreGameShows => 'Jeux télévisés';

  @override
  String get genreWestern => 'Western';

  @override
  String get genreWar => 'Guerre';

  @override
  String get genreHistory => 'Histoire';

  @override
  String get genreNews => 'Actualités';

  @override
  String get genreTalk => 'Talk-show';

  @override
  String get genreSoap => 'Feuilleton';

  @override
  String get genreSports => 'Sport';

  @override
  String get genreClassical => 'Classique';

  @override
  String get genreElectronic => 'Électronique';

  @override
  String get genreCountry => 'Country';

  @override
  String get genreLatin => 'Latino';

  @override
  String get genreSoundtrack => 'Bande originale';

  @override
  String get genreOldies => 'Rétro';

  @override
  String get genreDance => 'Dance';

  @override
  String get genreFolk => 'Folk';

  @override
  String get genreAlternative => 'Alternatif';

  @override
  String get blockDaytime => 'Journée';

  @override
  String get blockMovieNight => 'Soirée Cinéma';

  @override
  String get blockNewEpisodes => 'Nouveaux épisodes';

  @override
  String get kindShow => 'Série';

  @override
  String get kindShows => 'Séries';

  @override
  String get kindMovies => 'Films';

  @override
  String get kindMusicVideos => 'Clips musicaux';

  @override
  String get kindRadio => 'Radio';

  @override
  String genreMovies(Object genre) {
    return 'Films $genre';
  }

  @override
  String genreMusicVideos(Object genre) {
    return 'Clips $genre';
  }

  @override
  String genreRadio(Object genre) {
    return 'Radio $genre';
  }

  @override
  String kindSuffix(Object name, Object kind) {
    return '$name ($kind)';
  }

  @override
  String kindSuffixNumbered(Object name, Object kind, Object number) {
    return '$name ($kind $number)';
  }

  @override
  String get lateNightTitle => 'Fin de soirée';

  @override
  String get languageTitle => 'Langue';

  @override
  String get stillWatchingOff => 'Désactivé';

  @override
  String afterHours(int hours) {
    return 'Après $hours heures';
  }

  @override
  String get bitrateOriginal => 'Original (sans limite)';

  @override
  String get bitrate40 => '40 Mbit/s · 4K';

  @override
  String get bitrate20 => '20 Mbit/s · 1080p élevé';

  @override
  String get bitrate12 => '12 Mbit/s · 1080p';

  @override
  String get bitrate8 => '8 Mbit/s · 1080p';

  @override
  String get bitrate4 => '4 Mbit/s · 720p';

  @override
  String get noSuchLanguage => 'Langue introuvable.';

  @override
  String get languageField => 'Langue';

  @override
  String get remotePageTitle => 'Télécommande Nightingale TV';

  @override
  String get remotePairTitle => 'Associer à la TV';

  @override
  String get remotePairHelp =>
      'Scannez le code sur la TV (Menu → Autres appareils → Télécommande), ou saisissez le code à 6 chiffres qui y est affiché.';

  @override
  String get remotePairingCode => 'Code d\'association';

  @override
  String get remotePair => 'Associer';

  @override
  String get remoteConnecting => 'Connexion…';

  @override
  String get remoteTabRemote => 'Télécommande';

  @override
  String get remoteUp => 'Haut';

  @override
  String get remoteLeft => 'Gauche';

  @override
  String get remoteRight => 'Droite';

  @override
  String get remoteDown => 'Bas';

  @override
  String get remoteInfo => 'Infos';

  @override
  String get remoteLastCh => 'Préc.';

  @override
  String get remoteCc => 'ST';

  @override
  String get remoteChUp => 'CH +';

  @override
  String get remoteChDown => 'CH −';

  @override
  String get remoteEnter => 'Entrée';

  @override
  String get remoteRemovedFromTv =>
      'Ce téléphone a été retiré de la TV. Scannez le code pour l\'associer de nouveau.';

  @override
  String get remoteCouldntPair => 'Association impossible. Réessayez.';

  @override
  String get remoteCantReachWifi =>
      'Impossible de joindre la TV. Ce téléphone est-il sur le même Wi-Fi ?';

  @override
  String get remoteEnterDigits =>
      'Saisissez les 6 chiffres affichés sur la TV.';

  @override
  String get remoteCantReachTv => 'Impossible de joindre la TV';

  @override
  String get remotePickProfile =>
      'Choisissez un profil avec les flèches et OK.';

  @override
  String remoteWatching(Object name) {
    return 'Regarde : $name';
  }

  @override
  String remoteKidName(Object name) {
    return '$name (enfant)';
  }

  @override
  String get transferPageTitle => 'Sauvegarde Nightingale TV';

  @override
  String get transferIntro =>
      'Déplacez une sauvegarde entre cette TV et cet appareil. Gardez la fenêtre de la TV ouverte pendant ce temps.';

  @override
  String get transferDownload => 'Télécharger la sauvegarde';

  @override
  String get transferDownloadHelp =>
      'Une sauvegarde de la configuration actuelle de la TV : profils, chaînes, blocs et réglages.';

  @override
  String get transferRestoreTitle => 'Restaurer depuis un fichier';

  @override
  String transferRestoreHelp(Object file) {
    return 'Envoyez un fichier $file à la TV. Rien ne change tant que vous ne confirmez pas sur la TV.';
  }

  @override
  String get transferChoose => 'Choisir un fichier de sauvegarde…';

  @override
  String get transferFoot =>
      'Seuls les appareils de votre réseau domestique peuvent ouvrir cette page.';

  @override
  String transferSending(Object name) {
    return 'Envoi de $name…';
  }

  @override
  String get transferCheckTv => 'Regardez votre TV pour terminer.';

  @override
  String get transferClosed =>
      'La TV a fermé cette page. Rouvrez-la depuis Sauvegarde et restauration.';

  @override
  String get transferCouldntTake => 'La TV n\'a pas pu accepter ce fichier.';

  @override
  String get transferCouldntReach =>
      'Impossible de joindre la TV. Affiche-t-elle toujours le code ?';

  @override
  String get includeShows => 'Inclure les séries';

  @override
  String get everyShow2 => 'chaque série';

  @override
  String get decades => 'Décennies';

  @override
  String get decadesHeading => 'DÉCENNIES';

  @override
  String decadeYears(Object decade) {
    return '${decade}s';
  }

  @override
  String get channelActionTv => 'Action TV';

  @override
  String get channelSciFiTv => 'SF TV';

  @override
  String get channelFantasyTv => 'Fantastique TV';

  @override
  String get channelMysteryThrills => 'Mystère & Frissons';

  @override
  String get genreAction => 'Action';

  @override
  String get genreAdventure => 'Aventure';

  @override
  String get genreSciFi => 'SF';

  @override
  String get genreFantasy => 'Fantastique';

  @override
  String get genreThrillerMystery => 'Thriller et mystère';

  @override
  String decadeTv(Object decade) {
    return 'TV $decade';
  }

  @override
  String decadeGenreTv(Object decade, Object genre) {
    return '$genre TV $decade';
  }

  @override
  String decadeGenreMovies(Object decade, Object genre) {
    return 'Films $genre $decade';
  }

  @override
  String get errorReports => 'Rapports d\'erreur';

  @override
  String get sendErrorReportsFrom =>
      'Envoyer les rapports d\'erreur depuis cet appareil';

  @override
  String get errorReportsExplain =>
      'Quand quelque chose ne va pas, Nightingale TV envoie un court rapport à son développeur : l\'erreur, la version de l\'appli, le type d\'appareil, et les derniers écrans et numéros de chaîne. Les adresses de serveur, mots de passe et clés, noms et chemins de fichiers sont retirés avant l\'envoi. Les titres et ce que vous regardez ne sont jamais envoyés.';

  @override
  String get errorReportsOff =>
      'Désactivez ceci et rien n\'est envoyé depuis cet appareil ; les rapports en attente sont supprimés.';

  @override
  String get recentReports => 'Rapports récents';

  @override
  String get reportKindTest => 'Rapport de test';

  @override
  String get reportKindVideo => 'Rapport vidéo';

  @override
  String get reportKindError => 'Erreur';

  @override
  String get reportKindExit => 'Fermeture inattendue';

  @override
  String get reportKindSlowStart => 'Démarrage lent';

  @override
  String get errorReportsAutomatic =>
      'Un rapport est aussi envoyé de lui-même quand l\'appli s\'est fermée de façon inattendue ou a démarré lentement, avec les écrans, chaînes, étapes de démarrage et chiffres de mémoire juste avant.';

  @override
  String get sendATestReport => 'Envoyer un rapport de test';

  @override
  String lastReportId(String id) {
    return 'ID du dernier rapport : $id';
  }

  @override
  String get noReportSentYet =>
      'Aucun rapport envoyé depuis cet appareil pour l\'instant.';

  @override
  String get quoteReportId =>
      'Indiquez cet ID quand vous signalez un problème au développeur.';

  @override
  String testReportSent(String id) {
    return 'Rapport de test envoyé : $id';
  }

  @override
  String get testReportNotSent =>
      'Le rapport de test n\'a pas pu être envoyé. Réessayez dans un instant.';

  @override
  String get reportsNotInBuild =>
      'Les rapports d\'erreur ne font pas partie de cette version de Nightingale TV : rien n\'est jamais envoyé.';

  @override
  String get sendAVideoReport => 'Envoyer un rapport vidéo';

  @override
  String get videoReportHelp =>
      'Si l\'image semble fausse, appuyez ici, puis revenez à une chaîne. Après 10 secondes d\'image, le rapport est envoyé et son identifiant s\'affiche sur l\'écran TV.';

  @override
  String get videoReportArmed =>
      'Revenez maintenant à une chaîne. Le rapport vidéo est envoyé après 10 secondes d\'image.';

  @override
  String get videoReportTooSoon =>
      'Un rapport vidéo a été envoyé il y a moins d\'une minute. Réessayez dans un instant.';

  @override
  String videoReportSent(String id) {
    return 'Rapport vidéo envoyé : $id';
  }

  @override
  String get videoReportsExplain =>
      'Un rapport vidéo envoie des informations sur l\'appareil, la vidéo et son décodeur, des grilles de couleurs grossières de l\'image et les dernières lignes du journal de l\'application ; jamais une image de ce que vous regardez. Il en est envoyé un après chaque mise à jour de l\'application, quand une chaîne a été lue pendant 10 secondes.';

  @override
  String get unlockNightingaleTv => 'Débloquer Nightingale TV';

  @override
  String trialDaysLeftMenu(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Il reste $count jours à votre essai gratuit',
      one: 'Il reste 1 jour à votre essai gratuit',
    );
    return '$_temp0';
  }

  @override
  String get purchasePending => 'Achat en attente';

  @override
  String get freeForDaysTitle => 'Gratuit pendant 14 jours';

  @override
  String welcomeTrialPrice(String price) {
    return 'Nightingale TV est gratuit pendant 14 jours. Ensuite, un achat unique de $price le débloque définitivement et soutient le projet.';
  }

  @override
  String get welcomeTrial =>
      'Nightingale TV est gratuit pendant 14 jours. Ensuite, un achat unique le débloque définitivement et soutient le projet.';

  @override
  String get unlockNow => 'Débloquer maintenant';

  @override
  String get startMyFreeTrial => 'Commencer mon essai gratuit';

  @override
  String get lastDayOfTrial => 'Dernier jour de votre essai gratuit';

  @override
  String reminderPrice(String price) {
    return 'À la fin de votre essai gratuit, un achat unique de $price débloque Nightingale TV définitivement et soutient le projet.';
  }

  @override
  String get reminder =>
      'À la fin de votre essai gratuit, un achat unique débloque Nightingale TV définitivement et soutient le projet.';

  @override
  String get freeTrialEnded => 'Votre essai gratuit est terminé';

  @override
  String get unlockScreenText =>
      'Un achat unique débloque Nightingale TV définitivement et soutient le projet. Vos profils, chaînes et réglages sont toujours là.';

  @override
  String unlockForPrice(String price) {
    return 'Débloquer pour $price';
  }

  @override
  String get unlock => 'Débloquer';

  @override
  String get checkMyPurchaseAgain => 'Vérifier à nouveau mon achat';

  @override
  String get redeemPlayCode => 'Utiliser un code Play';

  @override
  String get redeemCodeTitle => 'Utiliser un code';

  @override
  String get redeemCodeText =>
      'Utilisez votre code sur play.google.com/redeem depuis un téléphone ou un ordinateur, connecté au compte Google de cet appareil. Choisissez ensuite Vérifier à nouveau mon achat.';

  @override
  String get noPurchaseFound => 'Aucun achat trouvé';

  @override
  String get noPurchaseFoundText =>
      'Aucun achat de Nightingale TV n\'a été trouvé pour le compte Google de cet appareil. Si vous venez de l\'acheter, réessayez dans un instant.';

  @override
  String get purchaseNotCompleted => 'Achat non effectué';

  @override
  String get purchaseNotCompletedText =>
      'L\'achat n\'a pas pu être effectué. Rien n\'a changé ; réessayez dans un instant.';

  @override
  String get purchasePendingText =>
      'Votre achat est en attente. Nightingale TV fonctionne en attendant et se débloquera tout seul dès qu\'il sera finalisé.';

  @override
  String get unlockedThankYou => 'Débloqué. Merci de soutenir Nightingale TV.';

  @override
  String freeTrialDaysLeftAbout(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Essai gratuit : $count jours restants',
      one: 'Essai gratuit : 1 jour restant',
    );
    return '$_temp0';
  }

  @override
  String couldntReadChannels(Object name) {
    return 'Impossible de lire la liste des chaînes de $name';
  }

  @override
  String channelNoLongerOn(Object server) {
    return 'Cette chaîne n\'est plus sur $server';
  }

  @override
  String channelsNoLongerOnServer(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chaînes ne sont plus sur le serveur',
      one: '1 chaîne n\'est plus sur le serveur',
    );
    return '$_temp0';
  }

  @override
  String get sharing => 'Partage';

  @override
  String get sharingIntroTitle =>
      'Ajoutez des amis qui utilisent Nightingale TV';

  @override
  String get sharingIntroWhat =>
      'Le partage vous permet d\'ajouter des amis qui utilisent aussi Nightingale TV. Chaque profil Nightingale a son propre compte de partage.';

  @override
  String get sharingIntroStored =>
      'Ce qui est enregistré : votre e-mail, votre profil de partage, vos amis et, plus tard, ce que vous partagez et regardez.';

  @override
  String get sharingIntroNoVideo =>
      'Aucune vidéo n\'est jamais envoyée entre utilisateurs.';

  @override
  String get sharingSetUp => 'Configurer';

  @override
  String get sharingEmailPrompt =>
      'Saisissez votre e-mail. Nous vous enverrons un code à 6 chiffres pour vous connecter.';

  @override
  String get sharingEmailLabel => 'E-mail';

  @override
  String get sharingSendCode => 'Envoyer le code';

  @override
  String get sharingNotAnEmail =>
      'Saisissez une adresse e-mail, par exemple nom@example.com.';

  @override
  String sharingCodeSent(Object email) {
    return 'Nous avons envoyé un code à 6 chiffres à $email. Saisissez-le ici.';
  }

  @override
  String get sharingCodeLabel => 'Code à 6 chiffres';

  @override
  String get sharingWrongCode => 'Ce code n\'est pas correct';

  @override
  String get sharingTooManyWrong =>
      'Trop de codes erronés. Demandez un nouveau code.';

  @override
  String get sharingSendNewCode => 'Envoyer un nouveau code';

  @override
  String sharingSendNewCodeIn(Object seconds) {
    return 'Envoyer un nouveau code ($seconds s)';
  }

  @override
  String get sharingOtherEmail => 'Utiliser un autre e-mail';

  @override
  String get sharingUnavailable =>
      'Le partage n\'est pas disponible pour le moment. Réessayez plus tard.';

  @override
  String get sharingProfileTitle => 'Votre profil de partage';

  @override
  String get sharingProfileIntro =>
      'Vos amis voient ceci. Votre e-mail n\'est jamais affiché.';

  @override
  String get sharingNameLabel => 'Nom affiché';

  @override
  String get sharingHandleLabel => 'Identifiant';

  @override
  String get sharingHandleRules => '3 à 20 lettres, chiffres ou _.';

  @override
  String get sharingHandleTaken => 'Cet identifiant est déjà pris.';

  @override
  String get sharingNameRequired => 'Saisissez un nom affiché.';

  @override
  String get sharingAvatar => 'Avatar';

  @override
  String get sharingStationLabel => 'Nom de la station (facultatif)';

  @override
  String get sharingAddFriend => 'Ajouter un ami';

  @override
  String get sharingCodeHelp =>
      'Un ami saisit ce code dans Nightingale TV, sous Partage → Ajouter un ami, ou ouvre le lien. Il fonctionne une fois et expire au bout de 7 jours.';

  @override
  String get sharingNewCode => 'Nouveau code';

  @override
  String get sharingSendInvite => 'Envoyer l\'invitation';

  @override
  String get sharingEnterCode => 'Saisir un code';

  @override
  String sharingInviteText(Object link) {
    return 'Ajoutez-moi comme ami sur Nightingale TV : $link';
  }

  @override
  String get sharingFriends => 'Amis';

  @override
  String get sharingNoFriends =>
      'Pas encore d\'amis. Partagez votre code pour en ajouter.';

  @override
  String get sharingBlocked => 'Bloqués';

  @override
  String get sharingRemoveFriend => 'Retirer l\'ami';

  @override
  String sharingRemoveFriendConfirm(Object name) {
    return 'Retirer $name de vos amis ? Vous ne serez plus amis, ni l\'un ni l\'autre.';
  }

  @override
  String get sharingBlock => 'Bloquer';

  @override
  String sharingBlockConfirm(Object name) {
    return 'Bloquer $name ? Cette personne est retirée de vos amis et ne peut plus utiliser vos codes.';
  }

  @override
  String get sharingUnblock => 'Débloquer';

  @override
  String sharingUnblockConfirm(Object name) {
    return 'Débloquer $name ? Cette personne pourra vous ajouter de nouveau avec un nouveau code.';
  }

  @override
  String get sharingSignOutConfirm =>
      'Déconnecter ce profil du partage ? Votre compte de partage et vos amis sont conservés. Reconnectez-vous avec votre e-mail.';

  @override
  String get sharingDeleteAccount => 'Supprimer le compte de partage';

  @override
  String sharingDeleteConfirm(Object handle) {
    return 'Cela supprime votre compte de partage, votre profil de partage (@$handle), vos amis, vos invitations et tout ce qui y est enregistré, et le déconnecte sur tous les appareils. Cette action est définitive.';
  }

  @override
  String get sharingDeleted => 'Votre compte de partage a été supprimé.';

  @override
  String get sharingCodeFieldLabel => 'Code de l\'ami';

  @override
  String get sharingNotACode =>
      'Un code compte 6 lettres et chiffres, par exemple AB3K·9Q.';

  @override
  String sharingAddFriendQuestion(Object name, Object handle) {
    return 'Ajouter $name (@$handle) comme ami ?';
  }

  @override
  String get sharingOwnCode => 'C\'est votre propre code';

  @override
  String get sharingInviteGone =>
      'Cette invitation a expiré ou a déjà été utilisée';

  @override
  String get sharingTooManyTries => 'Trop d\'essais. Réessayez plus tard';

  @override
  String sharingNowFriends(Object name) {
    return '$name et vous êtes maintenant amis.';
  }

  @override
  String get sharingSwitchToAdult =>
      'Passez à un profil adulte pour ajouter des amis.';

  @override
  String get sharingEditProfile => 'Modifier';

  @override
  String sharingStation(Object station) {
    return 'Station : $station';
  }

  @override
  String get sharingLiveCantShare =>
      'Les chaînes en direct passent par votre propre tuner et ne peuvent pas être partagées';

  @override
  String get sharingMusicCantShare =>
      'Les chaînes musicales ne peuvent pas être partagées';

  @override
  String get sharingCopyCantShare =>
      'Les chaînes partagées avec vous ne peuvent pas être repartagées';

  @override
  String get sharingTooBig =>
      'Les chaînes de plus de 20 000 programmes ne peuvent pas être partagées';

  @override
  String get sharingNoneMatch =>
      'Aucun de ces programmes n\'est sur vos serveurs';

  @override
  String get sharingUpdateApp =>
      'Mettez Nightingale TV à jour pour ajouter cette chaîne.';

  @override
  String sharingStopsFollowing(Object name) {
    return 'Cette chaîne ne suivra plus les modifications de $name.';
  }

  @override
  String sharingNewShares(Object name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chaînes',
      one: '1 chaîne',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'les ajouter',
      one: 'l\'ajouter',
    );
    return '$name a partagé $_temp0 avec vous. Ouvrez Menu → Profils et compte → Partage pour $_temp1.';
  }

  @override
  String sharingNewSharesMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chaînes ont été partagées',
      one: '1 chaîne a été partagée',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'les ajouter',
      one: 'l\'ajouter',
    );
    return '$_temp0 avec vous. Ouvrez Menu → Profils et compte → Partage pour $_temp1.';
  }

  @override
  String get sharingSharedWithYou => 'Partagé avec vous';

  @override
  String get sharingNothingShared =>
      'Rien en attente. Les chaînes que vos amis partagent avec vous apparaissent ici.';

  @override
  String sharingMatched(Object matched, Object total) {
    return '$matched programmes sur $total trouvés';
  }

  @override
  String sharingAddedAs(Object number) {
    return 'Ajoutée comme chaîne $number';
  }

  @override
  String get sharingDecline => 'Refuser';

  @override
  String get sharingShareChannels => 'Partager des chaînes';

  @override
  String get sharingShareChannelsHelp =>
      'Vos amis reçoivent une description de chaque chaîne, que leur appli reconstruit à partir de leurs propres serveurs. Aucune vidéo n\'est envoyée.';

  @override
  String get sharingChannelsYouShare => 'Chaînes que vous partagez';

  @override
  String get sharingNoChannelsShared => 'Vous ne partagez aucune chaîne.';

  @override
  String get sharingStopSharing => 'Arrêter le partage';

  @override
  String sharingStopSharingConfirm(Object name) {
    return 'Arrêter de partager $name ? Vos amis gardent leur copie, mais ne recevront plus vos modifications.';
  }

  @override
  String sharingWith(Object names) {
    return 'Avec $names';
  }

  @override
  String get sharingShareWith => 'Partager avec';

  @override
  String get sharingShare => 'Partager';

  @override
  String get sharingGetLink => 'Obtenir un lien';

  @override
  String sharingSharedWith(Object names) {
    return 'Partagé avec $names';
  }

  @override
  String get sharingLinkHelp =>
      'La personne qui utilise ce code dans les 7 jours devient votre ami et reçoit ces chaînes. Il ne fonctionne qu\'une fois.';

  @override
  String sharingChannelsInviteText(Object link) {
    return 'Voici quelques chaînes de mon Nightingale TV : $link';
  }

  @override
  String get sharingPickChannel => 'Choisissez au moins une chaîne.';

  @override
  String get sharingPickFriend =>
      'Choisissez au moins un ami, ou utilisez Obtenir un lien.';

  @override
  String get sharingNoFriendsToShare =>
      'Pas encore d\'amis. Obtenez un lien pour partager avec quelqu\'un de nouveau.';

  @override
  String get sharingShareEllipsis => 'Partager…';

  @override
  String sharingSharedBy(Object name, Object handle) {
    return 'Partagée par $name (@$handle)';
  }

  @override
  String get sharingKeepUpdated => 'Garder à jour';

  @override
  String sharingKeepUpdatedHelp(Object name) {
    return 'Suivre les modifications de $name sur cette chaîne';
  }

  @override
  String get sharingNoLongerUpdated => 'N\'est plus mise à jour';

  @override
  String sharingChannelsOffer(Object name, Object handle, Object names) {
    return '$name (@$handle) a partagé ces chaînes avec vous : $names. Ajouter $name comme ami et les recevoir ?';
  }

  @override
  String sharingNowFriendsChannels(Object name) {
    return 'Vous et $name êtes amis maintenant. Ses chaînes vous attendent dans Partagé avec vous.';
  }

  @override
  String get sharedTab => 'Partagées';

  @override
  String get sharedTabRule =>
      'Chaînes ajoutées depuis les partages de vos amis';

  @override
  String get presenceSetting => 'Montrer ce que je regarde';

  @override
  String presenceSettingValue(Object value) {
    return 'Montrer ce que je regarde : $value';
  }

  @override
  String get presenceQuestion => 'Laisser vos amis voir ce que vous regardez ?';

  @override
  String get presenceExplain =>
      'Pendant que vous regardez, vos amis voient la série ou le film et la chaîne. Rien d\'autre, et plus rien dès que vous arrêtez. Regarder en privé, dans les boutons du lecteur, le masque jusqu\'à la fermeture de l\'app. Vous pouvez changer cela dans Partage à tout moment.';

  @override
  String presenceWatchingOn(Object title, Object channel) {
    return 'Regarde $title sur $channel';
  }

  @override
  String presenceWatchingChannel(Object channel) {
    return 'Regarde $channel';
  }

  @override
  String presenceIsWatching(Object name) {
    return '$name regarde';
  }

  @override
  String presenceAndOthersWatching(Object name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count amis regardent',
      one: '1 ami regardent',
    );
    return '$name et $_temp0';
  }

  @override
  String presenceWatchingToo(Object name) {
    return '$name regarde aussi';
  }

  @override
  String presenceAndOthersWatchingToo(Object name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count amis regardent',
      one: '1 ami regardent',
    );
    return '$name et $_temp0 aussi';
  }

  @override
  String presenceNoticeOne(Object name) {
    return '$name regarde en ce moment';
  }

  @override
  String presenceNoticeMany(Object names) {
    return '$names regardent en ce moment';
  }

  @override
  String get watchPrivately => 'Regarder en privé';

  @override
  String get watchingPrivately => 'En privé';

  @override
  String get watchTogether => 'Regarder ensemble';

  @override
  String partyStartTitle(Object title) {
    return 'Regarder $title ensemble';
  }

  @override
  String get partyStartHelp =>
      'Chacun le lit depuis ses propres serveurs, en même temps. Choisissez jusqu\'à 7 amis ou obtenez un lien.';

  @override
  String get partyNoFriends =>
      'Pas encore d\'amis : obtenez un lien pour inviter quelqu\'un.';

  @override
  String get partyGetLink => 'Obtenir un lien';

  @override
  String get partyStart => 'Lancer';

  @override
  String get partyLinkHelp =>
      'Toute personne qui ouvre ce lien devient votre ami et peut se joindre à vous.';

  @override
  String partyInviteBanner(Object name, Object title) {
    return '$name vous invite à regarder $title ensemble';
  }

  @override
  String partyInviteBannerNoTitle(Object name) {
    return '$name vous invite à regarder ensemble';
  }

  @override
  String get partyJoin => 'Rejoindre';

  @override
  String get partyNotNow => 'Plus tard';

  @override
  String partyJoinQuestion(Object name) {
    return 'Rejoindre la séance de $name ?';
  }

  @override
  String partyOn(Object title, Object channel) {
    return '$title sur $channel';
  }

  @override
  String get partyInSync => 'Synchronisé';

  @override
  String get partyCatchingUp => 'Rattrapage';

  @override
  String get partyNotOnServers => 'Pas sur vos serveurs';

  @override
  String partyMissingTitle(Object title) {
    return 'Pas sur vos serveurs : $title';
  }

  @override
  String get partyMissingRejoin => 'Vous reprendrez au programme suivant.';

  @override
  String get partyInvite => 'Inviter';

  @override
  String get partyLeave => 'Quitter';

  @override
  String get partyStay => 'Rester';

  @override
  String get partyLeaveQuestion => 'Quitter la séance ?';

  @override
  String get partyLeaveHostDetail =>
      'Vous êtes l\'hôte : la séance se termine pour tout le monde.';

  @override
  String get partyLeaveGuestDetail => 'Vous retrouverez vos propres chaînes.';

  @override
  String get partyHost => 'Hôte';

  @override
  String partyJoined(Object name) {
    return '$name a rejoint la séance';
  }

  @override
  String partyLeft(Object name) {
    return '$name est parti';
  }

  @override
  String partyPaused(Object name) {
    return '$name a mis en pause';
  }

  @override
  String partyResumed(Object name) {
    return '$name a repris';
  }

  @override
  String partySkipped(Object name) {
    return '$name s\'est déplacé dans le programme';
  }

  @override
  String partyRestarted(Object name) {
    return '$name a relancé le programme';
  }

  @override
  String partyWentLive(Object name) {
    return '$name est revenu au direct';
  }

  @override
  String partyEnded(Object name) {
    return '$name a terminé la séance';
  }

  @override
  String get partyLost => 'Séance perdue';

  @override
  String get partyFull => 'Cette séance est complète';

  @override
  String get partyOver => 'Cette séance est terminée';

  @override
  String get partyWatchParties => 'Séances à plusieurs';

  @override
  String get partyNoInvites => 'Aucune invitation pour l\'instant.';

  @override
  String partyChannelName(Object channel) {
    return 'Séance · $channel';
  }

  @override
  String get partyReactions => 'Réactions';

  @override
  String partyInvited(Object names) {
    return 'Invités : $names';
  }

  @override
  String get smbGuestsRefused =>
      'Cet ordinateur n\'accepte pas les invités. Saisissez un nom d\'utilisateur et un mot de passe.';

  @override
  String get smbNoAccess => 'Pas d\'accès';

  @override
  String smbShareGone(String name) {
    return '$name n\'existe plus.';
  }

  @override
  String smbReadingFiles(String name) {
    return 'Lecture des fichiers de $name…';
  }

  @override
  String smbScanningFolders(String name, int count) {
    return 'Analyse de $name : $count dossiers…';
  }

  @override
  String smbShareOnHost(String share, String host) {
    return '$share sur $host';
  }

  @override
  String get smbNotAnAddress =>
      'Ce n\'est pas l\'adresse d\'un partage. Saisissez-la sous la forme smb://ordinateur/partage ou \\\\ordinateur\\partage.';

  @override
  String smbCantReach(String host) {
    return 'Impossible de joindre $host.';
  }

  @override
  String smbAnotherShare(String name) {
    return 'Ce partage n\'est pas $name.';
  }

  @override
  String get smbMapOne => 'Indiquez ce que contient au moins un dossier.';

  @override
  String get smbShareButton => 'Partage SMB';

  @override
  String get smbFindTitle => 'Ajouter un partage';

  @override
  String get smbFindHelp =>
      'Choisissez un ordinateur ou un NAS, ou saisissez l\'adresse de son partage.';

  @override
  String get smbAddress => 'Adresse du partage';

  @override
  String get smbSearching => 'Recherche d\'ordinateurs…';

  @override
  String get smbSearchAgain => 'Chercher à nouveau';

  @override
  String get smbNoneFound =>
      'Aucun ordinateur trouvé. Saisissez l\'adresse du partage.';

  @override
  String smbSharesOn(String host) {
    return 'Partages de $host';
  }

  @override
  String smbNoShares(String host) {
    return '$host n\'a aucun partage que vous pouvez ouvrir.';
  }

  @override
  String get smbOld => 'SMB1 : ancien et non chiffré';

  @override
  String smbSignInTo(String host) {
    return 'Se connecter à $host';
  }

  @override
  String get smbDomain => 'Domaine (facultatif)';

  @override
  String get smbAsGuest => 'Se connecter en invité';

  @override
  String smbWhatsIn(String share) {
    return 'Que contient $share ?';
  }

  @override
  String get smbMapHelp =>
      'Indiquez ce que contient chaque dossier. Les dossiers laissés à « Rien » sont ignorés ; un dossier dans un dossier choisi peut avoir son propre choix. OK sur le nom d\'un dossier l\'ouvre.';

  @override
  String get smbTypeNone => 'Rien';

  @override
  String get smbTypeTv => 'Séries';

  @override
  String get smbTypeMovies => 'Films';

  @override
  String get smbTypeMusic => 'Musique';

  @override
  String get smbTypeMusicVideos => 'Clips musicaux';

  @override
  String get smbTypeHome => 'Vidéos personnelles';

  @override
  String get smbTypeCommercials => 'Publicités';

  @override
  String get smbTypeBumpers => 'Jingles';

  @override
  String smbAsAbove(String type) {
    return '$type (comme au-dessus)';
  }

  @override
  String get smbUp => 'Dossier parent';

  @override
  String get smbHistoryName => 'Nom de l\'historique';

  @override
  String get smbHistoryHelp =>
      'Les téléviseurs qui utilisent le même nom d\'historique partagent les compteurs de lecture et les points de reprise. Ils sont gardés dans un dossier caché .nightingale du partage ; rien d\'autre n\'y est modifié.';

  @override
  String get smbKeepLocal => 'Garder l\'historique sur cet appareil';

  @override
  String get smbReadOnly =>
      'Ce partage est en lecture seule : l\'historique reste sur cet appareil.';

  @override
  String get smbFoldersDone => 'Terminé';

  @override
  String smbFilesLeft(int count) {
    return 'Lecture de $count fichiers';
  }

  @override
  String smbHistoryOnShare(String name) {
    return 'Historique : sur le partage, sous « $name »';
  }

  @override
  String get smbHistoryOnDevice => 'Historique : sur cet appareil';

  @override
  String get smbHistoryReadOnly =>
      'Historique : sur cet appareil (le partage est en lecture seule)';

  @override
  String get smbFolders => 'Dossiers';

  @override
  String smbCantPlay(int count) {
    return 'Illisibles ($count)';
  }

  @override
  String smbCantPlayTitle(String name) {
    return 'Illisibles · $name';
  }

  @override
  String get smbCantPlayHelp =>
      'Ces fichiers ne sont pas programmés. Vérifiez à nouveau après avoir réparé un fichier ou associé un Nightingale TV qui convertit.';

  @override
  String get smbCheckAgain => 'Vérifier à nouveau';

  @override
  String get smbCantPlayNone => 'Tous les fichiers sont lisibles.';

  @override
  String get smbReasonDamaged => 'Endommagé';

  @override
  String get smbReasonNoVideo => 'Aucune vidéo';

  @override
  String get smbReasonTooMuch =>
      'Trop lourd pour cet appareil, et aucun autre Nightingale TV pour le convertir';

  @override
  String smbRenameTitle(String name) {
    return 'Renommer $name';
  }

  @override
  String smbFoldersTitle(String name) {
    return 'Dossiers · $name';
  }

  @override
  String get smbSave => 'Enregistrer';

  @override
  String get smbQualityNote =>
      'Les fichiers d\'un partage sont convertis pour tenir par un autre Nightingale TV associé ; sans lui, ils sont lus tels quels, car les convertir sur cet appareil n\'allégerait pas le réseau.';

  @override
  String get smbHomeCantShare =>
      'Les vidéos personnelles ne peuvent pas être partagées';

  @override
  String get smbHomeVideo => 'Vidéo personnelle';

  @override
  String get licencesTitle => 'Licences';

  @override
  String get licencesHelp =>
      'Nightingale TV est un logiciel libre sous GNU GPL 3. Il utilise ces logiciels, chacun sous sa propre licence.';

  @override
  String get colorPurple => 'Violet';

  @override
  String get colorGreen => 'Vert';

  @override
  String get colorAmber => 'Ambre';

  @override
  String get colorTeal => 'Bleu canard';

  @override
  String get colorMagenta => 'Magenta';

  @override
  String get colorOlive => 'Olive';

  @override
  String get colorSlate => 'Ardoise';

  @override
  String get colorCocoa => 'Cacao';

  @override
  String get colorWine => 'Bordeaux';

  @override
  String get guideColor => 'Couleur dans le guide';

  @override
  String guideColorTitle(String name) {
    return 'Couleur dans le guide · $name';
  }

  @override
  String get guideColorHelp =>
      'Les programmes de ce serveur ont cette couleur dans le guide.';

  @override
  String guideColorUsedBy(String color, String name) {
    return '$color · $name';
  }

  @override
  String get serverColorsSetting => 'Couleurs des serveurs dans le guide';

  @override
  String get serverColorsHelp =>
      'Chaque programme a la couleur du serveur d\'où il est lu, avec une légende sous le guide.';

  @override
  String playsFrom(String name) {
    return 'Depuis $name';
  }

  @override
  String get convertForOthers => 'Convertir pour d\'autres téléviseurs';

  @override
  String get convertForOthersHelp =>
      'Les téléviseurs qui ne peuvent pas lire un fichier d\'un partage demandent à cet ordinateur de le convertir. Il lui faut le même partage dans un de ses profils, et il ne convertit que les fichiers des dossiers associés de ce partage.';

  @override
  String convertCode(String code) {
    return 'Code d\'association : $code';
  }

  @override
  String get convertPairedTvs => 'Téléviseurs associés';

  @override
  String get convertNoTvs => 'Aucun téléviseur associé pour l\'instant.';

  @override
  String get convertHelpers => 'Convertir sur d\'autres Nightingale TV';

  @override
  String get convertHelpersHelp =>
      'Un Nightingale TV sur un ordinateur ou le serveur Docker peut convertir les fichiers des partages que cet appareil ne lit pas, ou pas assez vite. Activez-y « Convertir pour d\'autres téléviseurs », puis associez-le avec le code affiché.';

  @override
  String get convertFind => 'Chercher sur le réseau';

  @override
  String get convertTypeAddress => 'Saisir son adresse';

  @override
  String get convertAddress => 'Adresse du Nightingale TV';

  @override
  String convertEnterCode(String name) {
    return 'Code affiché sur $name';
  }

  @override
  String convertWrongCode(String name) {
    return 'Ce code n\'est pas bon, ou $name n\'a pas répondu.';
  }

  @override
  String get convertNoneFound =>
      'Aucun Nightingale TV qui convertit n\'a été trouvé. Vérifiez que « Convertir pour d\'autres téléviseurs » y est activé, ou saisissez son adresse.';

  @override
  String convertAddShareOn(String share, String name) {
    return 'Ajoutez $share sur $name';
  }

  @override
  String convertNotAnswering(String name) {
    return '$name ne répond pas';
  }

  @override
  String get convertPair => 'Associer';

  @override
  String get serverKindsHelp =>
      'Vous pouvez ajouter Jellyfin, Emby, Plex, YouTube et des partages SMB (un NAS, ou le dossier partagé d\'un ordinateur).';

  @override
  String get youTube => 'YouTube';

  @override
  String get youTubeTerms =>
      'En vous connectant, vous acceptez les conditions d\'utilisation de YouTube, les conditions d\'utilisation de Nightingale TV et la politique de confidentialité de Nightingale TV.';

  @override
  String get youTubeTermsOfService => 'Conditions d\'utilisation de YouTube';

  @override
  String get privacyPolicy => 'Politique de confidentialité';

  @override
  String get termsOfService => 'Conditions d\'utilisation';

  @override
  String youTubeEnterCode(String address) {
    return 'Sur votre téléphone ou ordinateur, allez sur $address et saisissez ce code.';
  }

  @override
  String get openGoogleDevice => 'Ouvrir google.com/device';

  @override
  String get signInWasCancelled => 'La connexion a été annulée';

  @override
  String get youTubeChannelsTitle => 'Chaînes YouTube';

  @override
  String youTubePickedOf(int count, int limit) {
    return '$count sur $limit';
  }

  @override
  String get notSubscribed => 'Pas abonné';

  @override
  String get searchSubscriptions => 'Rechercher dans vos abonnements';

  @override
  String get noSubscriptions => 'Ce compte n\'a aucun abonnement';

  @override
  String get noSubscriptionsMatch => 'Aucun abonnement ne correspond';

  @override
  String removeYouTubeChannels(String names) {
    return 'Retirer $names du guide ?';
  }

  @override
  String youTubeChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chaînes',
      one: '1 chaîne',
    );
    return '$_temp0';
  }

  @override
  String get googleClient => 'Client Google';

  @override
  String get googleClientShared => 'Celui de Nightingale TV';

  @override
  String get googleClientOwn => 'Le vôtre';

  @override
  String youTubeDailyLimit(String time) {
    return 'La limite quotidienne de YouTube est atteinte. Les nouvelles vidéos arriveront après $time.';
  }

  @override
  String get useMyOwnClient => 'Utiliser mon propre client';

  @override
  String get youTubeOwnClientHint =>
      'Impossible de vous connecter avec le client de Nightingale TV ? Utilisez votre propre client Google.';

  @override
  String get useMyOwnGoogleClient => 'Utiliser mon propre client Google';

  @override
  String get signInToYouTubeAgain => 'Reconnectez-vous à YouTube';

  @override
  String get ownClientTitle => 'Votre propre client Google';

  @override
  String get clientId => 'ID client';

  @override
  String get clientSecret => 'Code secret du client';

  @override
  String get openClientFile => 'Ouvrir un fichier';

  @override
  String get clientFileNotRead =>
      'Ce fichier n\'est pas un fichier de client Google';

  @override
  String get useThisClient => 'Utiliser ce client';

  @override
  String get useSharedClient => 'Utiliser le client de Nightingale TV';

  @override
  String get ownClientStep1 =>
      'Ouvrez console.cloud.google.com et créez un projet.';

  @override
  String get ownClientStep2 => 'Activez YouTube Data API v3.';

  @override
  String get ownClientStep3 =>
      'Configurez l\'écran de consentement OAuth avec le champ d\'application youtube.readonly.';

  @override
  String get ownClientStep4 =>
      'Passez son état de publication à « En production ».';

  @override
  String get ownClientStep5 =>
      'Créez un client OAuth de type « TV et appareils à saisie limitée ».';

  @override
  String get ownClientStep6 =>
      'Saisissez ici son ID client et son code secret, ou ouvrez le fichier téléchargé.';

  @override
  String ownClientGuide(String address) {
    return 'Le guide complet : $address';
  }

  @override
  String get clientRefused =>
      'Google n\'a pas accepté ce client. Il doit être de type « TV et appareils à saisie limitée ».';

  @override
  String get noVideosYet => 'Pas encore de vidéos';

  @override
  String get youTubeRefusedPlayer => 'YouTube n\'a pas accepté ce lecteur';

  @override
  String get youTubeNeedsWebView =>
      'YouTube a besoin d\'Android System WebView';

  @override
  String getItFromPlayStore(String address) {
    return 'Disponible sur le Play Store : $address';
  }

  @override
  String youTubeChannelSource(String title) {
    return 'Chaîne YouTube : $title';
  }

  @override
  String publishedOn(String date) {
    return 'Publiée le $date';
  }

  @override
  String get youTubeCantBeShared =>
      'Les chaînes YouTube ne peuvent pas être partagées';

  @override
  String get youTubeAlreadyRemovedQuota =>
      'Réessayez quand la limite quotidienne de YouTube sera réinitialisée.';

  @override
  String get youTubeAccount => 'Compte YouTube';

  @override
  String get couldNotReachGoogle => 'Impossible de joindre Google. Réessayez.';

  @override
  String get youTubeDailyLimitShort =>
      'La limite quotidienne de YouTube est atteinte.';

  @override
  String get youTubeNoBreaks =>
      'Les chaînes YouTube n\'ont pas de pauses publicitaires.';

  @override
  String get youTubeNoBlocks =>
      'Les chaînes YouTube ne peuvent pas avoir de blocs de programmes.';

  @override
  String get youTubeAccessNeeded =>
      'Nightingale TV doit voir vos abonnements YouTube. Saisissez le nouveau code et autorisez-le.';

  @override
  String get youTubeRemoveBody =>
      'Ses chaînes quittent la grille, et l\'accès de Nightingale TV à votre compte YouTube prend fin.';

  @override
  String get playerQuality => 'Qualité';

  @override
  String playerQualityValue(String value) {
    return 'Qualité : $value';
  }

  @override
  String get playerQualityAuto => 'Auto';

  @override
  String get playerQualityOriginal => 'Originale';

  @override
  String playerQualityMbps(int mbps) {
    return '$mbps Mbit/s';
  }

  @override
  String get youTubeNoClient =>
      'Cette version n\'a pas de client YouTube. Son fichier README explique comment en ajouter un.';

  @override
  String youTubeSharedLimit(int limit) {
    return 'Le client de Nightingale TV permet $limit chaînes YouTube. Pour plus, utilisez votre propre client Google dans Gérer les serveurs → YouTube → Client Google.';
  }

  @override
  String youTubeSharedTooMany(int limit) {
    return 'Le client de Nightingale TV permet $limit chaînes YouTube. Retirez-en d\'abord quelques-unes dans Chaînes.';
  }

  @override
  String lastBackedUp(Object when) {
    return 'Dernière sauvegarde : $when';
  }

  @override
  String get notBackedUpYet => 'Pas encore sauvegardé.';

  @override
  String get undoRestore => 'Annuler la restauration';

  @override
  String get undoLineupReset => 'Annuler la réinitialisation de la grille';

  @override
  String undoDeleting(Object name) {
    return 'Annuler la suppression de $name';
  }

  @override
  String get undoDeletingAProfile => 'Annuler la suppression du profil';

  @override
  String get undoUpdate => 'Annuler la mise à jour';

  @override
  String get undoLineupCleanup => 'Annuler le nettoyage de la grille';

  @override
  String get undoLineupRebuild => 'Annuler la reconstruction de la grille';

  @override
  String get lineupRebuiltTitle => 'Vos chaînes ont été reconstruites';

  @override
  String lineupRebuiltMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chaînes',
      one: '1 chaîne',
    );
    return 'Chaque série, film et chanson passe maintenant sur une seule chaîne, pour que vos chaînes ne se répètent plus. Votre bibliothèque forme maintenant $_temp0. Pour revenir à l\'ancienne grille, restaurez le point d\'annulation dans Sauvegardes.';
  }

  @override
  String channelsSetting(String value) {
    return 'Chaînes : $value';
  }

  @override
  String channelsAutomaticUpTo(int capacity) {
    return 'Automatique (jusqu\'à $capacity)';
  }

  @override
  String channelsFillUpTo(int capacity) {
    String _temp0 = intl.Intl.pluralLogic(
      capacity,
      locale: localeName,
      other:
          'Votre bibliothèque remplit jusqu\'à $capacity chaînes sans répétitions.',
      one: 'Votre bibliothèque remplit 1 chaîne sans répétitions.',
    );
    return '$_temp0';
  }

  @override
  String get channelsAutomaticHelp =>
      'Automatique crée chaque chaîne que votre bibliothèque remplit, jusqu\'à 60.';

  @override
  String get howManyChannels => 'Combien de chaînes ?';

  @override
  String get musicChannels => 'Chaînes musicales';

  @override
  String musicChannelsValue(String value) {
    return 'Chaînes musicales : $value';
  }

  @override
  String get musicChannelsHelp =>
      'Chaînes radio et de clips créées à partir de votre musique. Celles que vous avez créées restent.';

  @override
  String get lineupSettings => 'Grille';

  @override
  String get clearWatchHistory => 'Effacer l\'historique de visionnage';

  @override
  String get clearWatchHistoryQuestion =>
      'Effacer l\'historique de visionnage ?';

  @override
  String clearWatchHistoryMessage(String name) {
    return 'Ce que cette appli retient de ce que $name a regardé est effacé, sur chaque appareil du foyer : les programmes vus récemment n\'attendent plus en fin de chaîne. Ce que retiennent vos serveurs et partages reste.';
  }

  @override
  String get watchHistoryCleared => 'Historique de visionnage effacé';

  @override
  String undoTitle(Object action, Object time) {
    return '$action · $time';
  }

  @override
  String undoPointSaved(Object when, Object profiles) {
    return 'Enregistrée le $when : $profiles';
  }

  @override
  String get pickThePlaylistFileAgain =>
      'Choisissez à nouveau le fichier de liste de lecture';

  @override
  String get pickTheGuideFileAgain =>
      'Choisissez à nouveau le fichier du guide';

  @override
  String get playlistFileNotOnDevice =>
      'Le fichier de liste de lecture n\'est pas sur cet appareil';

  @override
  String get guideFileNotOnDevice =>
      'Le fichier du guide n\'est pas sur cet appareil';

  @override
  String get youTubeServerOwnClient =>
      'En mode serveur, c\'est votre propre client Google qui est utilisé.';

  @override
  String get uploadJsonFile => 'Importer un fichier JSON';

  @override
  String get continueStep => 'Continuer';

  @override
  String get allStreamsInUse => 'Tous les flux sont utilisés';

  @override
  String get allStreamsWatchingLive =>
      'Tous les flux sont utilisés. Lecture en direct.';

  @override
  String get channelIsntPlaying =>
      'Cette chaîne n\'est pas diffusée pour le moment';

  @override
  String get notAvailableInBrowser => 'Non disponible dans le navigateur';

  @override
  String get mute => 'Couper le son';

  @override
  String get unmute => 'Rétablir le son';

  @override
  String get volume => 'Volume';

  @override
  String get channelUp => 'Chaîne suivante';

  @override
  String get channelDown => 'Chaîne précédente';

  @override
  String get onDemand => 'À la demande';

  @override
  String get onDemandTitle => 'À la demande';

  @override
  String get moreOfThisShow => 'Plus de cette série';

  @override
  String moreOfShow(String show) {
    return 'Plus de $show';
  }

  @override
  String get watchOnDemand => 'Regarder à la demande';

  @override
  String get nextEpisode => 'Épisode suivant';

  @override
  String get watchChannel => 'Regarder la chaîne';

  @override
  String get playThisEpisode => 'Lire cet épisode';

  @override
  String get playMovie => 'Lire le film';

  @override
  String playNextCode(String code) {
    return 'Lire la suite : $code';
  }

  @override
  String resumeCode(String code) {
    return 'Reprendre $code';
  }

  @override
  String get resume => 'Reprendre';

  @override
  String get playFromTheStart => 'Lire depuis le début';

  @override
  String get continueWatching => 'Reprendre la lecture';

  @override
  String get anyGenre => 'Tous les genres';

  @override
  String get anyDecade => 'Toutes les décennies';

  @override
  String seasonNumber(int number) {
    return 'Saison $number';
  }

  @override
  String get specials => 'Épisodes spéciaux';

  @override
  String nextUpOnDemand(String episode) {
    return 'À suivre : $episode';
  }

  @override
  String get nothingOnDemand => 'Rien à regarder à la demande pour l\'instant.';

  @override
  String get nothingMatches => 'Aucun résultat.';

  @override
  String get watched => 'Vu';

  @override
  String get allWatched => 'Tout est vu';

  @override
  String get searchTitles => 'Rechercher séries et films';

  @override
  String get playOnLiveTv => 'Lire sur la TV en direct';

  @override
  String get onDemandSameQueue =>
      'Tous ceux qui regardent la chaîne À la demande de ce profil voient la même file d\'attente.';

  @override
  String queuedOnDemandChannel(int number) {
    return 'Ajouté à la file de la chaîne À la demande, $number.';
  }

  @override
  String get pickSomethingOnDemand =>
      'Choisissez quelque chose dans À la demande';

  @override
  String get onDemandChannelName => 'À la demande';

  @override
  String minutesLeft(int minutes) {
    return 'Encore $minutes min';
  }

  @override
  String onDemandChannelLine(int number) {
    return 'Chaîne À la demande : $number';
  }

  @override
  String get undoJoiningTheHousehold => 'Annuler l\'adhésion au foyer';

  @override
  String undoChangesFrom(Object device) {
    return 'Annuler les changements de $device';
  }

  @override
  String get accountIntroNever =>
      'Aucune vidéo, aucun mot de passe ni aucune connexion à un serveur n\'est jamais stocké. Chaque appareil se connecte lui-même à vos serveurs.';

  @override
  String get accountOptOut =>
      'Sans connexion, tout reste sur cet appareil, comme maintenant.';

  @override
  String get accountOfficialBackend => 'Back-end de Nightingale TV';

  @override
  String get accountSignInTitle => 'Se connecter à Nightingale TV';

  @override
  String get accountFeatureEverywhere =>
      'Les profils, chaînes et réglages de votre foyer sur chaque téléviseur, téléphone et ordinateur connecté.';

  @override
  String get accountFeatureContinue =>
      'Continuer à regarder reprend sur n\'importe lequel.';

  @override
  String get accountFeatureNewTv =>
      'Un nouveau téléviseur se configure tout seul dès que vous vous connectez.';

  @override
  String get accountFeatureLive =>
      'Les changements apparaissent sur les autres appareils en quelques secondes.';

  @override
  String get accountStoredOfficial =>
      'Stocké sur le back-end de Nightingale TV : votre e-mail, ainsi que la configuration et l\'état de lecture de ce foyer.';

  @override
  String get accountStoredOwn =>
      'Stocké sur votre propre projet Supabase : votre e-mail, ainsi que la configuration et l\'état de lecture de ce foyer.';

  @override
  String get accountUseOfficial => 'Se connecter au back-end de Nightingale TV';

  @override
  String get accountOffline =>
      'Impossible de joindre le back-end. Vérifiez la connexion Internet et réessayez.';

  @override
  String get accountPasswordIntro =>
      'Connectez-vous avec un e-mail et un mot de passe sur votre projet Supabase. Aucun e-mail n\'est envoyé.';

  @override
  String get accountPassword => 'Mot de passe';

  @override
  String get accountPasswordAgain => 'Confirmer le mot de passe';

  @override
  String get accountCreate => 'Créer un compte';

  @override
  String get accountHaveAccount => 'J\'ai déjà un compte';

  @override
  String get accountForgot => 'Mot de passe oublié ?';

  @override
  String get accountForgotBody =>
      'Réinitialisez-le dans votre tableau de bord Supabase, sous Authentication, puis Users.';

  @override
  String get accountWrongPassword =>
      'Cet e-mail et ce mot de passe ne correspondent pas.';

  @override
  String get accountEmailTaken =>
      'Cet e-mail a déjà un compte. Connectez-vous plutôt.';

  @override
  String get accountWeakPassword => 'Utilisez au moins 8 caractères.';

  @override
  String get accountPasswordsDiffer =>
      'Les deux mots de passe ne correspondent pas.';

  @override
  String get accountConfirmEmail =>
      'Confirmez le compte depuis vos e-mails, puis connectez-vous.';

  @override
  String get onboardingContinue => 'Continuer';

  @override
  String get onboardingSkip => 'Ignorer';

  @override
  String get onboardingTryAgain => 'Réessayer';

  @override
  String get sharingDeleteKeepsAccount =>
      'Votre compte reste, et chaque appareil continue de synchroniser sa configuration.';

  @override
  String get accountBackend => 'Back-end';

  @override
  String accountBackendIs(Object name) {
    return 'Back-end : $name';
  }

  @override
  String get accountUseOwnBackend => 'Utiliser votre propre Supabase';

  @override
  String accountUseBuild(Object name) {
    return 'Utiliser $name';
  }

  @override
  String get accountNoBackend =>
      'Utilisez votre propre projet Supabase : SELF_HOSTING.md explique comment en créer un.';

  @override
  String get accountOwnBackendIntro =>
      'Saisissez l\'adresse de votre projet Supabase et sa clé publique (publishable key).';

  @override
  String get accountBackendTitle => 'Votre propre Supabase';

  @override
  String get accountBackendPageIntro =>
      'Collez l\'adresse et la clé publique de votre projet Supabase. Votre téléviseur les vérifie avant de les garder.';

  @override
  String get accountBackendAddress => 'Adresse du projet';

  @override
  String get accountBackendKey => 'Clé publique (publishable key)';

  @override
  String get accountBackendSend => 'Envoyer au téléviseur';

  @override
  String get accountBackendMissing => 'Remplissez l\'adresse et la clé.';

  @override
  String get accountCheckTv => 'Terminez sur votre téléviseur';

  @override
  String get accountCheckBackend => 'Vérifier et utiliser';

  @override
  String get accountChecking => 'Vérification…';

  @override
  String get accountSecretKey =>
      'Utilisez la clé publique (publishable key), jamais la clé secrète (secret key).';

  @override
  String get accountNotSetUp =>
      'Ce projet Supabase n\'est pas configuré pour Nightingale TV. SELF_HOSTING.md explique comment faire.';

  @override
  String get accountUnreachable =>
      'Impossible de joindre un projet Supabase à cette adresse.';

  @override
  String get accountNeedsUpdate => 'Ce back-end doit être mis à jour.';

  @override
  String get accountNeedsUpdateOwn => 'Lancez supabase/deploy.sh migrations.';

  @override
  String get accountChangeBackendTitle => 'Changer de back-end ?';

  @override
  String get accountChangeBackendBody =>
      'Cet appareil arrête de se synchroniser avec le back-end actuel et garde sa configuration. Rien n\'y est supprimé.';

  @override
  String get accountJoinTitle => 'Ce téléviseur a sa propre configuration';

  @override
  String get accountJoinBody =>
      'Votre compte a déjà un foyer. Choisissez celui que ce téléviseur garde. Dans les deux cas, Sauvegarde et restauration peut l\'annuler.';

  @override
  String get accountJoinAccount => 'Utiliser le foyer de votre compte';

  @override
  String get accountJoinReplace =>
      'Le remplacer par la configuration de ce téléviseur';

  @override
  String accountSide(Object profiles, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$profiles · $count chaînes',
      one: '$profiles · 1 chaîne',
    );
    return '$_temp0';
  }

  @override
  String get accountJoinUndoNote =>
      'L\'annulation rétablit la configuration de ce téléviseur et le déconnecte de votre compte. Chaque profil se reconnecte ensuite à ses serveurs.';

  @override
  String accountSignedInAs(Object email) {
    return 'Connecté en tant que $email';
  }

  @override
  String accountSynced(Object when) {
    return 'Synchronisé $when';
  }

  @override
  String get accountNotYet => 'Pas encore synchronisé';

  @override
  String accountSending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Envoi de $count changements…',
      one: 'Envoi de 1 changement…',
    );
    return '$_temp0';
  }

  @override
  String accountCantReach(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changements seront envoyés à son retour.',
      one: '1 changement sera envoyé à son retour.',
      zero: 'Rien n\'est en attente.',
    );
    return 'Impossible de joindre le back-end. $_temp0';
  }

  @override
  String get accountFullFiles => 'Votre compte est plein : logos et fichiers.';

  @override
  String get accountFullRecords =>
      'Votre compte est plein : chaînes et réglages.';

  @override
  String get accountFullDevices =>
      'Ce compte a 10 appareils. Retirez-en un dans Appareils d\'abord.';

  @override
  String get accountWaitingUndo =>
      'Des changements d\'un autre appareil attendent : aucun point d\'annulation n\'a pu être enregistré avant.';

  @override
  String get accountSignedOutRefused =>
      'Déconnecté. Reconnectez-vous pour continuer la synchronisation.';

  @override
  String get accountRemoved =>
      'Cet appareil a été retiré de votre compte. Sa configuration est conservée.';

  @override
  String get accountSyncNow => 'Synchroniser maintenant';

  @override
  String get accountDevices => 'Appareils';

  @override
  String get accountThisDevice => 'Cet appareil';

  @override
  String accountLastSynced(Object when) {
    return 'Dernière synchronisation $when';
  }

  @override
  String get accountKindTv => 'Android TV';

  @override
  String get accountKindPhone => 'Téléphone';

  @override
  String get accountKindLinux => 'Linux';

  @override
  String get accountKindServer => 'Serveur Docker';

  @override
  String accountRemoveTitle(Object name) {
    return 'Retirer $name ?';
  }

  @override
  String get accountRemoveBody =>
      'Il arrête de se synchroniser à sa prochaine connexion et garde sa configuration.';

  @override
  String get accountSignOutTitle => 'Se déconnecter de votre compte ?';

  @override
  String get accountSignOutBody =>
      'Cet appareil arrête la synchronisation et garde sa configuration. Les autres appareils du foyer continuent.';

  @override
  String accountSignOutWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count changements faits ici n\'ont pas été envoyés et seront perdus.',
      one: '1 changement fait ici n\'a pas été envoyé et sera perdu.',
    );
    return '$_temp0';
  }

  @override
  String get accountDelete => 'Supprimer les données du compte';

  @override
  String get accountDeleteTitle => 'Supprimer les données du compte ?';

  @override
  String get accountDeleteBody =>
      'Cela supprime du back-end les profils, chaînes, réglages, l\'état de lecture, les logos et les appareils du foyer. Chaque appareil se déconnecte de votre compte et garde sa propre configuration.';

  @override
  String get accountDeleted =>
      'Données du compte supprimées. Chaque appareil garde sa propre configuration.';

  @override
  String get accountJustNow => 'à l\'instant';

  @override
  String accountMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'il y a $count minutes',
      one: 'il y a 1 minute',
    );
    return '$_temp0';
  }

  @override
  String accountHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'il y a $count heures',
      one: 'il y a 1 heure',
    );
    return '$_temp0';
  }

  @override
  String get accountJoinReplaceServer =>
      'Le remplacer par la configuration de ce serveur';

  @override
  String get accountServerIntro =>
      'Gardez les profils, chaînes et réglages de ce serveur à l\'unisson avec les téléviseurs du foyer. Les comptes du serveur et leurs profils restent sur le serveur.';

  @override
  String get audioMono => 'Mono';

  @override
  String get audioStereo => 'Stéréo';

  @override
  String get audioCommentary => 'Commentaire';

  @override
  String get audioDescriptionTrack => 'Audiodescription';

  @override
  String get audioButton => 'Audio';

  @override
  String audioValue(Object name) {
    return 'Audio : $name';
  }

  @override
  String get audioOnlyOne => 'Une seule piste audio';

  @override
  String get captionStyleRow => 'Style';

  @override
  String get captionStyleTitle => 'Style des sous-titres';

  @override
  String get captionUseSystemStyle => 'Utiliser le style du système';

  @override
  String get captionPresetDefault => 'Par défaut';

  @override
  String get captionWhiteOnBlack => 'Blanc sur noir';

  @override
  String get captionBlackOnWhite => 'Noir sur blanc';

  @override
  String get captionYellowOnBlack => 'Jaune sur noir';

  @override
  String get captionYellowOnBlue => 'Jaune sur bleu';

  @override
  String get captionCustom => 'Personnalisé';

  @override
  String get captionCustomize => 'Personnaliser';

  @override
  String get captionStyleFixed =>
      'Ces sous-titres gardent leur propre apparence, leur style ne peut donc pas changer ici.';

  @override
  String get captionTextColor => 'Couleur du texte';

  @override
  String get captionTextOpacity => 'Opacité du texte';

  @override
  String get captionBackgroundColor => 'Couleur de fond';

  @override
  String get captionBackgroundOpacity => 'Opacité du fond';

  @override
  String get captionEdge => 'Contour';

  @override
  String get captionFont => 'Police';

  @override
  String get captionColorWhite => 'Blanc';

  @override
  String get captionColorYellow => 'Jaune';

  @override
  String get captionColorGreen => 'Vert';

  @override
  String get captionColorCyan => 'Cyan';

  @override
  String get captionColorBlue => 'Bleu';

  @override
  String get captionColorMagenta => 'Magenta';

  @override
  String get captionColorRed => 'Rouge';

  @override
  String get captionColorBlack => 'Noir';

  @override
  String get captionEdgeNone => 'Aucun';

  @override
  String get captionEdgeOutline => 'Contour';

  @override
  String get captionEdgeDropShadow => 'Ombre portée';

  @override
  String get captionEdgeRaised => 'En relief';

  @override
  String get captionEdgeDepressed => 'En creux';

  @override
  String get captionFontDefault => 'Par défaut';

  @override
  String get captionFontSans => 'Sans serif';

  @override
  String get captionFontSerif => 'Serif';

  @override
  String get captionFontMono => 'Chasse fixe';

  @override
  String captionPercent(int percent) {
    return '$percent %';
  }

  @override
  String get captionSizeSmall => 'Petit';

  @override
  String get captionSizeMedium => 'Moyen';

  @override
  String get captionSizeLarge => 'Grand';

  @override
  String get captionSizeExtraLarge => 'Très grand';

  @override
  String get seeAll => 'Tout voir';

  @override
  String onDemandRowHeading(Object row, int count) {
    return '$row · $count';
  }

  @override
  String get scrollBack => 'Défiler en arrière';

  @override
  String get scrollForward => 'Défiler en avant';

  @override
  String get menuPictureSound => 'Image et son';

  @override
  String get menuProfilesAccount => 'Profils et compte';

  @override
  String get menuOtherDevices => 'Autres appareils';

  @override
  String get menuSystem => 'Système';

  @override
  String get menuOnAir => 'À l\'antenne';

  @override
  String get menuWhatPlays => 'Programmation';

  @override
  String get menuOnScreen => 'À l\'écran';

  @override
  String get menuEditChannels => 'Modifier les chaînes';

  @override
  String get menuNumberOfChannels => 'Nombre de chaînes';

  @override
  String get menuGuideRange => 'Portée du guide';

  @override
  String get menuOrder => 'Ordre';

  @override
  String get menuUseDefaultCard => 'Utiliser la carte par défaut';

  @override
  String get menuYourImage => 'Votre image';

  @override
  String get menuReshuffleNow => 'Remélanger maintenant';

  @override
  String get menuContent => 'Contenu';

  @override
  String get menuMainSettingOnly => 'Réglage principal';

  @override
  String get menuSetForChannel => 'Réglé pour cette chaîne';

  @override
  String menuChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chaînes',
      one: '1 chaîne',
    );
    return '$_temp0';
  }

  @override
  String menuSleepLeft(Object minutes) {
    return 'Encore $minutes min';
  }

  @override
  String get menuNumberTitle => 'Numéro de chaîne';

  @override
  String get menuNumberSwap =>
      'Si une autre chaîne a ce numéro, les deux s\'échangent.';

  @override
  String get menuNumberTooLow => 'Le numéro doit être 1 ou plus.';

  @override
  String menuVersion(Object version) {
    return 'Version $version';
  }

  @override
  String get menuAboutChannels =>
      'Votre grille, le guide et ce qui passe sur vos chaînes.';

  @override
  String get menuAboutPictureSound =>
      'Comment les programmes s\'affichent : qualité, sous-titres, son et look rétro.';

  @override
  String get menuAboutServers =>
      'La provenance des programmes : vos serveurs multimédias, les sources de TV en direct et la bibliothèque.';

  @override
  String get menuAboutProfilesAccount =>
      'Qui regarde, le compte du foyer, le partage et l\'historique.';

  @override
  String get menuAboutOtherDevices =>
      'Utilisez votre téléphone comme télécommande et envoyez vos chaînes vers d\'autres TV.';

  @override
  String get menuAboutSystem =>
      'Langue, sauvegardes, rapports d\'erreurs et licences.';

  @override
  String get menuAddYouTube => 'Ajouter YouTube';

  @override
  String get colorDefault => 'Par défaut';
}
