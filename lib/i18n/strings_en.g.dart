///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

part of 'strings.g.dart';

// Path: <root>
typedef TranslationsEn = Translations; // ignore: unused_element
class Translations with BaseTranslations<AppLocale, Translations> {
	/// Returns the current translations of the given [context].
	///
	/// Usage:
	/// final t = Translations.of(context);
	static Translations of(BuildContext context) => InheritedLocaleData.of<AppLocale, Translations>(context).translations;

	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	Translations({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: AppLocale.en,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  );

	/// Metadata for the translations of <en>.
	final TranslationMetadata<AppLocale, Translations> _meta;
	@override TranslationMetadata<AppLocale, Translations> get $meta => _meta;

	late final Translations _root = this; // ignore: unused_field

	Translations $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => Translations(meta: meta ?? this.$meta);

	// Translations
	late final Translations$common$en common = Translations$common$en.internal(_root);
	late final Translations$home$en home = Translations$home$en.internal(_root);
	late final Translations$sentry$en sentry = Translations$sentry$en.internal(_root);
	late final Translations$settings$en settings = Translations$settings$en.internal(_root);
	late final Translations$logs$en logs = Translations$logs$en.internal(_root);
	late final Translations$login$en login = Translations$login$en.internal(_root);
	late final Translations$profile$en profile = Translations$profile$en.internal(_root);
	late final Translations$appInfo$en appInfo = Translations$appInfo$en.internal(_root);
	late final Translations$update$en update = Translations$update$en.internal(_root);
	late final Translations$editor$en editor = Translations$editor$en.internal(_root);
}

// Path: common
class Translations$common$en {
	Translations$common$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Done'
	String get done => 'Done';

	/// en: 'Continue'
	String get continueBtn => 'Continue';

	/// en: 'Cancel'
	String get cancel => 'Cancel';
}

// Path: home
class Translations$home$en {
	Translations$home$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final Translations$home$tabs$en tabs = Translations$home$tabs$en.internal(_root);
	late final Translations$home$titles$en titles = Translations$home$titles$en.internal(_root);
	late final Translations$home$tooltips$en tooltips = Translations$home$tooltips$en.internal(_root);
	late final Translations$home$create$en create = Translations$home$create$en.internal(_root);

	/// en: 'Welcome to Saber'
	String get welcome => 'Welcome to Saber';

	/// en: 'The file you selected is not supported. Please select an sbn, sbn2, sba, or pdf file.'
	String get invalidFormat => 'The file you selected is not supported. Please select an sbn, sbn2, sba, or pdf file.';

	/// en: 'No files found'
	String get noFiles => 'No files found';

	late final Translations$home$search$en search = Translations$home$search$en.internal(_root);

	/// en: 'No preview available'
	String get noPreviewAvailable => 'No preview available';

	/// en: 'Tap the + button to create a new note'
	String get createNewNote => 'Tap the + button to create a new note';

	/// en: 'Go back to the previous folder'
	String get backFolder => 'Go back to the previous folder';

	late final Translations$home$newFolder$en newFolder = Translations$home$newFolder$en.internal(_root);
	late final Translations$home$renameNote$en renameNote = Translations$home$renameNote$en.internal(_root);
	late final Translations$home$moveNote$en moveNote = Translations$home$moveNote$en.internal(_root);

	/// en: 'Delete note'
	String get deleteNote => 'Delete note';

	late final Translations$home$deleteNoteDialog$en deleteNoteDialog = Translations$home$deleteNoteDialog$en.internal(_root);
	late final Translations$home$renameFolder$en renameFolder = Translations$home$renameFolder$en.internal(_root);
	late final Translations$home$deleteFolder$en deleteFolder = Translations$home$deleteFolder$en.internal(_root);
	late final Translations$home$sort$en sort = Translations$home$sort$en.internal(_root);
	late final Translations$home$layout$en layout = Translations$home$layout$en.internal(_root);
}

// Path: sentry
class Translations$sentry$en {
	Translations$sentry$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final Translations$sentry$consent$en consent = Translations$sentry$consent$en.internal(_root);
}

// Path: settings
class Translations$settings$en {
	Translations$settings$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final Translations$settings$prefCategories$en prefCategories = Translations$settings$prefCategories$en.internal(_root);
	late final Translations$settings$prefLabels$en prefLabels = Translations$settings$prefLabels$en.internal(_root);
	late final Translations$settings$prefDescriptions$en prefDescriptions = Translations$settings$prefDescriptions$en.internal(_root);
	late final Translations$settings$themeModes$en themeModes = Translations$settings$themeModes$en.internal(_root);
	late final Translations$settings$layoutSizes$en layoutSizes = Translations$settings$layoutSizes$en.internal(_root);
	late final Translations$settings$accentColorPicker$en accentColorPicker = Translations$settings$accentColorPicker$en.internal(_root);

	/// en: 'Auto'
	String get systemLanguage => 'Auto';

	late final Translations$settings$doubleTapInputs$en doubleTapInputs = Translations$settings$doubleTapInputs$en.internal(_root);
	List<String> get axisDirections => [
		'Top',
		'Right',
		'Bottom',
		'Left',
	];
	late final Translations$settings$reset$en reset = Translations$settings$reset$en.internal(_root);

	/// en: 'Resync everything'
	String get resyncEverything => 'Resync everything';

	/// en: 'Open Saber folder'
	String get openDataDir => 'Open Saber folder';

	late final Translations$settings$customDataDir$en customDataDir = Translations$settings$customDataDir$en.internal(_root);

	/// en: 'Never'
	String get autosaveDisabled => 'Never';

	/// en: 'Never'
	String get syncPullDisabled => 'Never';

	/// en: 'Auto'
	String get screenDpiAuto => 'Auto';

	late final Translations$settings$screenDensity$en screenDensity = Translations$settings$screenDensity$en.internal(_root);

	/// en: 'Never'
	String get shapeRecognitionDisabled => 'Never';

	/// en: 'Off'
	String get holdToShapeDisabled => 'Off';
}

// Path: logs
class Translations$logs$en {
	Translations$logs$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Logs'
	String get logs => 'Logs';

	/// en: 'View logs'
	String get viewLogs => 'View logs';

	/// en: 'Logs contain information useful for debugging and development'
	String get debuggingInfo => 'Logs contain information useful for debugging and development';

	/// en: 'No logs here!'
	String get noLogs => 'No logs here!';

	/// en: 'Logs will appear here as you use the app'
	String get useTheApp => 'Logs will appear here as you use the app';
}

// Path: login
class Translations$login$en {
	Translations$login$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Login'
	String get title => 'Login';

	late final Translations$login$form$en form = Translations$login$form$en.internal(_root);

	/// en: 'Don't have an account yet? ${linkToSignup(Sign up now)}!'
	TextSpan signup({required InlineSpanBuilder linkToSignup}) => TextSpan(children: [
		const TextSpan(text: 'Don\'t have an account yet? '),
		linkToSignup('Sign up now'),
		const TextSpan(text: '!'),
	]);

	/// en: 'Not you? ${undoLogin(Choose another account)}.'
	TextSpan notYou({required InlineSpanBuilder undoLogin}) => TextSpan(children: [
		const TextSpan(text: 'Not you? '),
		undoLogin('Choose another account'),
		const TextSpan(text: '.'),
	]);

	late final Translations$login$status$en status = Translations$login$status$en.internal(_root);
	late final Translations$login$ncLoginStep$en ncLoginStep = Translations$login$ncLoginStep$en.internal(_root);
	late final Translations$login$encLoginStep$en encLoginStep = Translations$login$encLoginStep$en.internal(_root);
}

// Path: profile
class Translations$profile$en {
	Translations$profile$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'My profile'
	String get title => 'My profile';

	/// en: 'Log out'
	String get logout => 'Log out';

	/// en: 'You're using $used of $total ($percent%)'
	String quotaUsage({required Object used, required Object total, required Object percent}) => 'You\'re using ${used} of ${total} (${percent}%)';

	/// en: 'You're using $used'
	String quotaUsageUncapped({required Object used}) => 'You\'re using ${used}';

	/// en: 'Connected to'
	String get connectedTo => 'Connected to';

	late final Translations$profile$quickLinks$en quickLinks = Translations$profile$quickLinks$en.internal(_root);

	/// en: 'Frequently asked questions'
	String get faqTitle => 'Frequently asked questions';

	List<dynamic> get faq => [
		Translations$profile$faq$0$en.internal(_root),
		Translations$profile$faq$1$en.internal(_root),
		Translations$profile$faq$2$en.internal(_root),
		Translations$profile$faq$3$en.internal(_root),
	];
}

// Path: appInfo
class Translations$appInfo$en {
	Translations$appInfo$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Saber Copyright © 2022-$buildYear Adil Hanney This program comes with absolutely no warranty. This is free software, and you are welcome to redistribute it under certain conditions.'
	String licenseNotice({required Object buildYear}) => 'Saber  Copyright © 2022-${buildYear}  Adil Hanney\nThis program comes with absolutely no warranty. This is free software, and you are welcome to redistribute it under certain conditions.';

	/// en: 'DEBUG'
	String get debug => 'DEBUG';

	/// en: 'Tap here to sponsor me or buy more storage'
	String get sponsorButton => 'Tap here to sponsor me or buy more storage';

	/// en: 'Tap here to view more license information'
	String get licenseButton => 'Tap here to view more license information';

	/// en: 'Tap here to view the privacy policy'
	String get privacyPolicyButton => 'Tap here to view the privacy policy';
}

// Path: update
class Translations$update$en {
	Translations$update$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Update available'
	String get updateAvailable => 'Update available';

	/// en: 'A new version of the app is available:'
	String get updateAvailableDescription => 'A new version of the app is available:';

	/// en: 'Update'
	String get update => 'Update';

	/// en: 'The download isn't available yet for your platform. Please check back shortly.'
	String get downloadNotAvailableYet => 'The download isn\'t available yet for your platform. Please check back shortly.';
}

// Path: editor
class Translations$editor$en {
	Translations$editor$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final Translations$editor$toolbar$en toolbar = Translations$editor$toolbar$en.internal(_root);
	late final Translations$editor$pens$en pens = Translations$editor$pens$en.internal(_root);
	late final Translations$editor$pdfPages$en pdfPages = Translations$editor$pdfPages$en.internal(_root);
	late final Translations$editor$sideBySide$en sideBySide = Translations$editor$sideBySide$en.internal(_root);
	late final Translations$editor$zoomWindow$en zoomWindow = Translations$editor$zoomWindow$en.internal(_root);
	late final Translations$editor$rulerOptions$en rulerOptions = Translations$editor$rulerOptions$en.internal(_root);
	late final Translations$editor$penOptions$en penOptions = Translations$editor$penOptions$en.internal(_root);
	late final Translations$editor$eraserOptions$en eraserOptions = Translations$editor$eraserOptions$en.internal(_root);
	late final Translations$editor$selectOptions$en selectOptions = Translations$editor$selectOptions$en.internal(_root);
	late final Translations$editor$colors$en colors = Translations$editor$colors$en.internal(_root);
	late final Translations$editor$imageOptions$en imageOptions = Translations$editor$imageOptions$en.internal(_root);
	late final Translations$editor$pdfQuality$en pdfQuality = Translations$editor$pdfQuality$en.internal(_root);
	late final Translations$editor$unprinted$en unprinted = Translations$editor$unprinted$en.internal(_root);
	late final Translations$editor$selectionBar$en selectionBar = Translations$editor$selectionBar$en.internal(_root);
	late final Translations$editor$shapes$en shapes = Translations$editor$shapes$en.internal(_root);
	late final Translations$editor$menu$en menu = Translations$editor$menu$en.internal(_root);
	late final Translations$editor$photoPdfError$en photoPdfError = Translations$editor$photoPdfError$en.internal(_root);
	late final Translations$editor$readOnlyBanner$en readOnlyBanner = Translations$editor$readOnlyBanner$en.internal(_root);
	late final Translations$editor$versionTooNew$en versionTooNew = Translations$editor$versionTooNew$en.internal(_root);
	late final Translations$editor$quill$en quill = Translations$editor$quill$en.internal(_root);
	late final Translations$editor$hud$en hud = Translations$editor$hud$en.internal(_root);

	/// en: 'Pages'
	String get pages => 'Pages';

	/// en: 'Untitled'
	String get untitled => 'Untitled';

	/// en: 'Saving your changes… You can safely exit the editor when it's done'
	String get needsToSaveBeforeExiting => 'Saving your changes… You can safely exit the editor when it\'s done';
}

// Path: home.tabs
class Translations$home$tabs$en {
	Translations$home$tabs$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Home'
	String get home => 'Home';

	/// en: 'Browse'
	String get browse => 'Browse';

	/// en: 'Whiteboard'
	String get whiteboard => 'Whiteboard';

	/// en: 'Settings'
	String get settings => 'Settings';
}

// Path: home.titles
class Translations$home$titles$en {
	Translations$home$titles$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Recent notes'
	String get home => 'Recent notes';

	/// en: 'Browse'
	String get browse => 'Browse';

	/// en: 'Whiteboard'
	String get whiteboard => 'Whiteboard';

	/// en: 'Settings'
	String get settings => 'Settings';
}

// Path: home.tooltips
class Translations$home$tooltips$en {
	Translations$home$tooltips$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'New note'
	String get newNote => 'New note';

	/// en: 'Show update dialog'
	String get showUpdateDialog => 'Show update dialog';

	/// en: 'Export note'
	String get exportNote => 'Export note';
}

// Path: home.create
class Translations$home$create$en {
	Translations$home$create$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'New note'
	String get newNote => 'New note';

	/// en: 'Import note'
	String get importNote => 'Import note';
}

// Path: home.search
class Translations$home$search$en {
	Translations$home$search$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Search notes'
	String get tooltip => 'Search notes';

	/// en: 'Note or folder name'
	String get hint => 'Note or folder name';
}

// Path: home.newFolder
class Translations$home$newFolder$en {
	Translations$home$newFolder$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'New folder'
	String get newFolder => 'New folder';

	/// en: 'Folder name'
	String get folderName => 'Folder name';

	/// en: 'Create'
	String get create => 'Create';

	/// en: 'Folder name can't be empty'
	String get folderNameEmpty => 'Folder name can\'t be empty';

	/// en: 'Folder name can't contain a slash'
	String get folderNameContainsSlash => 'Folder name can\'t contain a slash';

	/// en: 'Folder already exists'
	String get folderNameExists => 'Folder already exists';
}

// Path: home.renameNote
class Translations$home$renameNote$en {
	Translations$home$renameNote$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Rename note'
	String get renameNote => 'Rename note';

	/// en: 'Note name'
	String get noteName => 'Note name';

	/// en: 'Rename'
	String get rename => 'Rename';

	/// en: 'Note name can't be empty'
	String get noteNameEmpty => 'Note name can\'t be empty';

	/// en: 'A note with this name already exists'
	String get noteNameExists => 'A note with this name already exists';

	/// en: 'Note name contains forbidden characters'
	String get noteNameForbiddenCharacters => 'Note name contains forbidden characters';

	/// en: 'Note name reserved'
	String get noteNameReserved => 'Note name reserved';
}

// Path: home.moveNote
class Translations$home$moveNote$en {
	Translations$home$moveNote$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Move note'
	String get moveNote => 'Move note';

	/// en: 'Move $n notes'
	String moveNotes({required Object n}) => 'Move ${n} notes';

	/// en: 'Move $f'
	String moveName({required Object f}) => 'Move ${f}';

	/// en: 'Move'
	String get move => 'Move';

	/// en: 'Note will be renamed to $newName'
	String renamedTo({required Object newName}) => 'Note will be renamed to ${newName}';

	/// en: 'The following notes will be renamed:'
	String get multipleRenamedTo => 'The following notes will be renamed:';

	/// en: '$n notes will be renamed to avoid conflicts'
	String numberRenamedTo({required Object n}) => '${n} notes will be renamed to avoid conflicts';
}

// Path: home.deleteNoteDialog
class Translations$home$deleteNoteDialog$en {
	Translations$home$deleteNoteDialog$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Delete $n notes'
	String deleteNotes({required Object n}) => 'Delete ${n} notes';

	/// en: 'Delete $f'
	String deleteName({required Object f}) => 'Delete ${f}';

	/// en: '(one) {Permanently delete the selected note?} (other) {Permanently delete the selected notes?}'
	String confirmDelete({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Permanently delete the selected note?',
		other: 'Permanently delete the selected notes?',
	);

	/// en: 'Delete'
	String get delete => 'Delete';
}

// Path: home.renameFolder
class Translations$home$renameFolder$en {
	Translations$home$renameFolder$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Rename folder'
	String get renameFolder => 'Rename folder';

	/// en: 'Folder name'
	String get folderName => 'Folder name';

	/// en: 'Rename'
	String get rename => 'Rename';

	/// en: 'Folder name can't be empty'
	String get folderNameEmpty => 'Folder name can\'t be empty';

	/// en: 'Folder name can't contain a slash'
	String get folderNameContainsSlash => 'Folder name can\'t contain a slash';

	/// en: 'A folder with this name already exists'
	String get folderNameExists => 'A folder with this name already exists';
}

// Path: home.deleteFolder
class Translations$home$deleteFolder$en {
	Translations$home$deleteFolder$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Delete folder'
	String get deleteFolder => 'Delete folder';

	/// en: 'Delete $f'
	String deleteName({required Object f}) => 'Delete ${f}';

	/// en: 'Delete'
	String get delete => 'Delete';

	/// en: 'Also delete all notes inside this folder'
	String get alsoDeleteContents => 'Also delete all notes inside this folder';
}

// Path: home.sort
class Translations$home$sort$en {
	Translations$home$sort$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Sort by'
	String get sortBy => 'Sort by';

	/// en: 'Name (A-Z)'
	String get nameAToZ => 'Name (A-Z)';

	/// en: 'Name (Z-A)'
	String get nameZToA => 'Name (Z-A)';

	/// en: 'Edited (Newest first)'
	String get lastModifiedNewToOld => 'Edited (Newest first)';

	/// en: 'Edited (Oldest first)'
	String get lastModifiedOldToNew => 'Edited (Oldest first)';
}

// Path: home.layout
class Translations$home$layout$en {
	Translations$home$layout$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Layout'
	String get layout => 'Layout';

	/// en: 'Masonry grid'
	String get masonryGrid => 'Masonry grid';

	/// en: 'Simple grid'
	String get simpleGrid => 'Simple grid';
}

// Path: sentry.consent
class Translations$sentry$consent$en {
	Translations$sentry$consent$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Help improve Saber?'
	String get title => 'Help improve Saber?';

	late final Translations$sentry$consent$description$en description = Translations$sentry$consent$description$en.internal(_root);
	late final Translations$sentry$consent$answers$en answers = Translations$sentry$consent$answers$en.internal(_root);
}

// Path: settings.prefCategories
class Translations$settings$prefCategories$en {
	Translations$settings$prefCategories$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'General'
	String get general => 'General';

	/// en: 'Writing'
	String get writing => 'Writing';

	/// en: 'Editor'
	String get editor => 'Editor';

	/// en: 'Performance'
	String get performance => 'Performance';

	/// en: 'Advanced'
	String get advanced => 'Advanced';
}

// Path: settings.prefLabels
class Translations$settings$prefLabels$en {
	Translations$settings$prefLabels$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Language'
	String get locale => 'Language';

	/// en: 'App theme'
	String get appTheme => 'App theme';

	/// en: 'Theme type'
	String get platform => 'Theme type';

	/// en: 'Layout type'
	String get layoutSize => 'Layout type';

	/// en: 'Custom accent color'
	String get customAccentColor => 'Custom accent color';

	/// en: 'Atkinson Hyperlegible font'
	String get hyperlegibleFont => 'Atkinson Hyperlegible font';

	/// en: 'Check for Saber updates'
	String get shouldCheckForUpdates => 'Check for Saber updates';

	/// en: 'Faster updates'
	String get shouldAlwaysAlertForUpdates => 'Faster updates';

	/// en: 'Allow insecure connections'
	String get allowInsecureConnections => 'Allow insecure connections';

	/// en: 'Toolbar position'
	String get editorToolbarAlignment => 'Toolbar position';

	/// en: 'Show the toolbar in fullscreen mode'
	String get editorToolbarShowInFullscreen => 'Show the toolbar in fullscreen mode';

	/// en: 'Invert notes in dark mode'
	String get editorAutoInvert => 'Invert notes in dark mode';

	/// en: 'Prefer greyscale colors'
	String get preferGreyscale => 'Prefer greyscale colors';

	/// en: 'Maximum image size'
	String get maxImageSize => 'Maximum image size';

	/// en: 'Auto-clear the whiteboard'
	String get autoClearWhiteboardOnExit => 'Auto-clear the whiteboard';

	/// en: 'Auto-disable the eraser'
	String get disableEraserAfterUse => 'Auto-disable the eraser';

	/// en: 'Scribble to erase'
	String get scribbleToErase => 'Scribble to erase';

	/// en: 'Double-tap to switch to the eraser'
	String get doubleTapToErase => 'Double-tap to switch to the eraser';

	/// en: 'Hide the finger drawing toggle'
	String get hideFingerDrawingToggle => 'Hide the finger drawing toggle';

	/// en: 'Auto-disable finger drawing'
	String get autoDisableFingerDrawingWhenStylusDetected => 'Auto-disable finger drawing';

	/// en: 'Prompt you to rename new notes'
	String get editorPromptRename => 'Prompt you to rename new notes';

	/// en: 'Don't save preset colors in recent colors'
	String get recentColorsDontSavePresets => 'Don\'t save preset colors in recent colors';

	/// en: 'How many recent colors to store'
	String get recentColorsLength => 'How many recent colors to store';

	/// en: 'Print page indicators'
	String get printPageIndicators => 'Print page indicators';

	/// en: 'PDF quality'
	String get pdfQuality => 'PDF quality';

	/// en: 'Auto-save'
	String get autosave => 'Auto-save';

	/// en: 'Sync on save'
	String get syncOnSave => 'Sync on save';

	/// en: 'Screen density'
	String get screenDpi => 'Screen density';

	/// en: 'Real size paper'
	String get realSizeWidthMm => 'Real size paper';

	/// en: 'Ruler snap distance'
	String get rulerSnapDistance => 'Ruler snap distance';

	/// en: 'Check for changes'
	String get syncPullInterval => 'Check for changes';

	/// en: 'Shape recognition delay'
	String get shapeRecognitionDelay => 'Shape recognition delay';

	/// en: 'Hold to shape'
	String get holdToShape => 'Hold to shape';

	/// en: 'Tidy shapes'
	String get tidyShapes => 'Tidy shapes';

	/// en: 'Auto straighten lines'
	String get autoStraightenLines => 'Auto straighten lines';

	/// en: 'Custom Saber folder'
	String get customDataDir => 'Custom Saber folder';

	/// en: 'Error reporting'
	String get sentry => 'Error reporting';
}

// Path: settings.prefDescriptions
class Translations$settings$prefDescriptions$en {
	Translations$settings$prefDescriptions$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Increases legibility for users with low vision'
	String get hyperlegibleFont => 'Increases legibility for users with low vision';

	/// en: '(Not recommended) Allow Saber to connect to servers with self-signed/untrusted certificates'
	String get allowInsecureConnections => '(Not recommended) Allow Saber to connect to servers with self-signed/untrusted certificates';

	/// en: 'For e-ink displays'
	String get preferGreyscale => 'For e-ink displays';

	/// en: 'Clears the whiteboard after you exit the app'
	String get autoClearWhiteboardOnExit => 'Clears the whiteboard after you exit the app';

	/// en: 'Automatically switches back to the pen after using the eraser'
	String get disableEraserAfterUse => 'Automatically switches back to the pen after using the eraser';

	/// en: 'Scribbling back and forth over strokes with a pen or pencil erases them'
	String get scribbleToErase => 'Scribbling back and forth over strokes with a pen or pencil erases them';

	/// en: 'Double-tapping the page switches to the eraser, and back'
	String get doubleTapToErase => 'Double-tapping the page switches to the eraser, and back';

	/// en: 'Larger images will be compressed'
	String get maxImageSize => 'Larger images will be compressed';

	late final Translations$settings$prefDescriptions$hideFingerDrawing$en hideFingerDrawing = Translations$settings$prefDescriptions$hideFingerDrawing$en.internal(_root);

	/// en: 'Turn off finger drawing when a stylus is detected'
	String get autoDisableFingerDrawingWhenStylusDetected => 'Turn off finger drawing when a stylus is detected';

	/// en: 'You can always rename notes later'
	String get editorPromptRename => 'You can always rename notes later';

	/// en: 'Show page indicators in exports'
	String get printPageIndicators => 'Show page indicators in exports';

	/// en: 'How sharp pencil and typed text are in PDF exports, and whether pictures are made smaller. PDF+ in the export bar sets it for one export'
	String get pdfQuality => 'How sharp pencil and typed text are in PDF exports, and whether pictures are made smaller. PDF+ in the export bar sets it for one export';

	/// en: 'Auto-save after a short delay, or never'
	String get autosave => 'Auto-save after a short delay, or never';

	/// en: 'When a note is saved, also check the server for changes from other devices'
	String get syncOnSave => 'When a note is saved, also check the server for changes from other devices';

	/// en: 'Pixels per inch used for 'real size' zoom. Auto uses the value reported by your device'
	String get screenDpi => 'Pixels per inch used for \'real size\' zoom. Auto uses the value reported by your device';

	/// en: 'The paper width 'real size' zoom shows a page at'
	String get realSizeWidthMm => 'The paper width \'real size\' zoom shows a page at';

	/// en: 'How close to the ruler a stroke has to start to be drawn along it'
	String get rulerSnapDistance => 'How close to the ruler a stroke has to start to be drawn along it';

	/// en: 'How often to check the server for changes while Saber is open (it always checks when opened)'
	String get syncPullInterval => 'How often to check the server for changes while Saber is open (it always checks when opened)';

	/// en: 'How often to update the shape preview'
	String get shapeRecognitionDelay => 'How often to update the shape preview';

	/// en: 'Hold any pen still at the end of a stroke to turn it into a shape. Keep the pen down to adjust the shape'
	String get holdToShape => 'Hold any pen still at the end of a stroke to turn it into a shape. Keep the pen down to adjust the shape';

	/// en: 'Recognised shapes snap to neat angles, nearly regular shapes and squares become exact, and roundish ellipses become circles'
	String get tidyShapes => 'Recognised shapes snap to neat angles, nearly regular shapes and squares become exact, and roundish ellipses become circles';

	/// en: 'Straightens long lines without having to use the shape pen'
	String get autoStraightenLines => 'Straightens long lines without having to use the shape pen';

	/// en: 'Tell me about updates as soon as they're available'
	String get shouldAlwaysAlertForUpdates => 'Tell me about updates as soon as they\'re available';

	late final Translations$settings$prefDescriptions$sentry$en sentry = Translations$settings$prefDescriptions$sentry$en.internal(_root);
}

// Path: settings.themeModes
class Translations$settings$themeModes$en {
	Translations$settings$themeModes$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'System'
	String get system => 'System';

	/// en: 'Light'
	String get light => 'Light';

	/// en: 'Dark'
	String get dark => 'Dark';
}

// Path: settings.layoutSizes
class Translations$settings$layoutSizes$en {
	Translations$settings$layoutSizes$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Auto'
	String get auto => 'Auto';

	/// en: 'Phone'
	String get phone => 'Phone';

	/// en: 'Tablet'
	String get tablet => 'Tablet';
}

// Path: settings.accentColorPicker
class Translations$settings$accentColorPicker$en {
	Translations$settings$accentColorPicker$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Pick a color'
	String get pickAColor => 'Pick a color';
}

// Path: settings.doubleTapInputs
class Translations$settings$doubleTapInputs$en {
	Translations$settings$doubleTapInputs$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Off'
	String get off => 'Off';

	/// en: 'Finger or mouse'
	String get finger => 'Finger or mouse';

	/// en: 'Pen'
	String get pen => 'Pen';

	/// en: 'Finger, mouse and pen'
	String get both => 'Finger, mouse and pen';
}

// Path: settings.reset
class Translations$settings$reset$en {
	Translations$settings$reset$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Reset this setting?'
	String get title => 'Reset this setting?';

	/// en: 'Reset'
	String get button => 'Reset';
}

// Path: settings.customDataDir
class Translations$settings$customDataDir$en {
	Translations$settings$customDataDir$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Cancel'
	String get cancel => 'Cancel';

	/// en: 'Select'
	String get select => 'Select';

	/// en: 'Selected folder must be empty'
	String get mustBeEmpty => 'Selected folder must be empty';

	/// en: 'Make sure syncing is complete before changing the folder'
	String get mustBeDoneSyncing => 'Make sure syncing is complete before changing the folder';

	/// en: 'This feature is currently only for developers. Using it will likely result in data loss.'
	String get unsupported => 'This feature is currently only for developers. Using it will likely result in data loss.';
}

// Path: settings.screenDensity
class Translations$settings$screenDensity$en {
	Translations$settings$screenDensity$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Measure…'
	String get measure => 'Measure…';

	/// en: 'Find your screen's density with a real ruler'
	String get measureDescription => 'Find your screen\'s density with a real ruler';

	/// en: 'Hold a real ruler against the one below. Move the slider until their marks match, or measure the line and type how long it is.'
	String get help => 'Hold a real ruler against the one below. Move the slider until their marks match, or measure the line and type how long it is.';

	/// en: 'Measured'
	String get measured => 'Measured';

	/// en: 'Density: $dpi pixels per inch'
	String result({required Object dpi}) => 'Density: ${dpi} pixels per inch';
}

// Path: login.form
class Translations$login$form$en {
	Translations$login$form$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'By logging in, you agree to the ${linkToPrivacyPolicy(Privacy Policy)}.'
	TextSpan agreeToPrivacyPolicy({required InlineSpanBuilder linkToPrivacyPolicy}) => TextSpan(children: [
		const TextSpan(text: 'By logging in, you agree to the '),
		linkToPrivacyPolicy('Privacy Policy'),
		const TextSpan(text: '.'),
	]);
}

// Path: login.status
class Translations$login$status$en {
	Translations$login$status$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Logged out'
	String get loggedOut => 'Logged out';

	/// en: 'Tap to log in with Nextcloud'
	String get tapToLogin => 'Tap to log in with Nextcloud';

	/// en: 'Hi, $u!'
	String hi({required Object u}) => 'Hi, ${u}!';

	/// en: 'Almost ready for syncing, tap to finish logging in'
	String get almostDone => 'Almost ready for syncing, tap to finish logging in';

	/// en: 'Logged in with Nextcloud'
	String get loggedIn => 'Logged in with Nextcloud';
}

// Path: login.ncLoginStep
class Translations$login$ncLoginStep$en {
	Translations$login$ncLoginStep$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Choose where you want to store your data:'
	String get whereToStoreData => 'Choose where you want to store your data:';

	/// en: 'Saber's Nextcloud server'
	String get saberNcServer => 'Saber\'s Nextcloud server';

	/// en: 'Other Nextcloud server'
	String get otherNcServer => 'Other Nextcloud server';

	/// en: 'Server URL'
	String get serverUrl => 'Server URL';

	/// en: 'Login with Saber'
	String get loginWithSaber => 'Login with Saber';

	/// en: 'Login with Nextcloud'
	String get loginWithNextcloud => 'Login with Nextcloud';

	late final Translations$login$ncLoginStep$loginFlow$en loginFlow = Translations$login$ncLoginStep$loginFlow$en.internal(_root);
}

// Path: login.encLoginStep
class Translations$login$encLoginStep$en {
	Translations$login$encLoginStep$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'To protect your data, please enter your encryption password:'
	String get enterEncPassword => 'To protect your data, please enter your encryption password:';

	/// en: 'New to Saber? Just enter a new encryption password.'
	String get newToSaber => 'New to Saber? Just enter a new encryption password.';

	/// en: 'Encryption password'
	String get encPassword => 'Encryption password';

	/// en: 'Frequently asked questions'
	String get encFaqTitle => 'Frequently asked questions';

	/// en: 'Decryption failed with the provided password. Please try entering it again.'
	String get wrongEncPassword => 'Decryption failed with the provided password. Please try entering it again.';

	/// en: 'Something went wrong connecting to the server. Please try again later.'
	String get connectionFailed => 'Something went wrong connecting to the server. Please try again later.';

	List<dynamic> get encFaq => [
		Translations$login$encLoginStep$encFaq$0$en.internal(_root),
		Translations$login$encLoginStep$encFaq$1$en.internal(_root),
		Translations$login$encLoginStep$encFaq$2$en.internal(_root),
	];
}

// Path: profile.quickLinks
class Translations$profile$quickLinks$en {
	Translations$profile$quickLinks$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Server homepage'
	String get serverHomepage => 'Server homepage';

	/// en: 'Delete account'
	String get deleteAccount => 'Delete account';
}

// Path: profile.faq.0
class Translations$profile$faq$0$en {
	Translations$profile$faq$0$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Will I lose my notes if I log out?'
	String get q => 'Will I lose my notes if I log out?';

	/// en: 'No. Your notes will remain both on your device and on the server. They won't be synced with the server until you log back in. Make sure syncing is complete before logging out so you don't lose any data (see the sync progress on the home screen).'
	String get a => 'No. Your notes will remain both on your device and on the server. They won\'t be synced with the server until you log back in. Make sure syncing is complete before logging out so you don\'t lose any data (see the sync progress on the home screen).';
}

// Path: profile.faq.1
class Translations$profile$faq$1$en {
	Translations$profile$faq$1$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'How do I change my Nextcloud password?'
	String get q => 'How do I change my Nextcloud password?';

	/// en: 'Go to your server website and log in. Then go to Settings > Security > Change password. You'll need to log out and log back in to Saber after changing your password.'
	String get a => 'Go to your server website and log in. Then go to Settings > Security > Change password. You\'ll need to log out and log back in to Saber after changing your password.';
}

// Path: profile.faq.2
class Translations$profile$faq$2$en {
	Translations$profile$faq$2$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'How do I change my encryption password?'
	String get q => 'How do I change my encryption password?';

	/// en: '0. Make sure syncing is complete (see the sync progress on the home screen). 1. Log out of Saber. 2. Go to your server website and delete your 'Saber' folder. This will delete all your notes from the server. 3. Log back in to Saber. You can choose a new encryption password when logging in. 4. Don't forget to log out and log back in to Saber on your other devices too.'
	String get a => '0. Make sure syncing is complete (see the sync progress on the home screen).\n1. Log out of Saber.\n2. Go to your server website and delete your \'Saber\' folder. This will delete all your notes from the server.\n3. Log back in to Saber. You can choose a new encryption password when logging in.\n4. Don\'t forget to log out and log back in to Saber on your other devices too.';
}

// Path: profile.faq.3
class Translations$profile$faq$3$en {
	Translations$profile$faq$3$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'How can I delete my account?'
	String get q => 'How can I delete my account?';

	/// en: 'Tap on the "Delete account" button above, and login if needed. If you are using the official Saber server, your account will be deleted after a 1 week grace period. You can contact me at adilhanney@disroot.org during this period to cancel the deletion. If you are using a third party server, there might not be an option to delete your account: you'll need to consult the server's privacy policy for more information.'
	String get a => 'Tap on the "${_root.profile.quickLinks.deleteAccount}" button above, and login if needed.\nIf you are using the official Saber server, your account will be deleted after a 1 week grace period. You can contact me at adilhanney@disroot.org during this period to cancel the deletion.\nIf you are using a third party server, there might not be an option to delete your account: you\'ll need to consult the server\'s privacy policy for more information.';
}

// Path: editor.toolbar
class Translations$editor$toolbar$en {
	Translations$editor$toolbar$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Toggle colors (Ctrl C)'
	String get toggleColors => 'Toggle colors (Ctrl C)';

	/// en: 'Select'
	String get select => 'Select';

	/// en: 'Toggle eraser (Ctrl E)'
	String get toggleEraser => 'Toggle eraser (Ctrl E)';

	/// en: 'Images'
	String get photo => 'Images';

	/// en: 'Text'
	String get text => 'Text';

	/// en: 'Toggle finger drawing (Ctrl F)'
	String get toggleFingerDrawing => 'Toggle finger drawing (Ctrl F)';

	/// en: 'Undo'
	String get undo => 'Undo';

	/// en: 'Redo'
	String get redo => 'Redo';

	/// en: 'Export (Ctrl Shift S)'
	String get export => 'Export (Ctrl Shift S)';

	/// en: 'Export as:'
	String get exportAs => 'Export as:';

	/// en: 'Toggle fullscreen (F11)'
	String get fullscreen => 'Toggle fullscreen (F11)';

	/// en: 'Ruler'
	String get ruler => 'Ruler';

	/// en: 'Insert'
	String get insert => 'Insert';

	/// en: 'Tools'
	String get tools => 'Tools';

	/// en: 'PDF'
	String get pdf => 'PDF';

	/// en: 'Shapes'
	String get shapes => 'Shapes';

	/// en: 'Fill (tap inside a shape)'
	String get fill => 'Fill (tap inside a shape)';
}

// Path: editor.pens
class Translations$editor$pens$en {
	Translations$editor$pens$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Fountain pen'
	String get fountainPen => 'Fountain pen';

	/// en: 'Ballpoint pen'
	String get ballpointPen => 'Ballpoint pen';

	/// en: 'Highlighter'
	String get highlighter => 'Highlighter';

	/// en: 'Tape'
	String get tape => 'Tape';

	/// en: 'Pencil'
	String get pencil => 'Pencil';

	/// en: 'Shape pen'
	String get shapePen => 'Shape pen';

	/// en: 'Laser pointer'
	String get laserPointer => 'Laser pointer';
}

// Path: editor.pdfPages
class Translations$editor$pdfPages$en {
	Translations$editor$pdfPages$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Choose pages to import'
	String get title => 'Choose pages to import';

	/// en: 'All'
	String get all => 'All';

	/// en: 'None'
	String get none => 'None';

	/// en: 'Pages'
	String get ranges => 'Pages';

	/// en: 'e.g. 1-3, 7'
	String get rangesExample => 'e.g. 1-3, 7';

	/// en: 'Pages from 1 to $n, e.g. 1-3, 7'
	String rangesInvalid({required Object n}) => 'Pages from 1 to ${n}, e.g. 1-3, 7';

	/// en: '(one) {Import $n page} (other) {Import $n pages}'
	String import({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Import ${n} page',
		other: 'Import ${n} pages',
	);
}

// Path: editor.sideBySide
class Translations$editor$sideBySide$en {
	Translations$editor$sideBySide$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Side by side'
	String get title => 'Side by side';

	/// en: 'Note'
	String get note => 'Note';

	/// en: 'PDF'
	String get pdf => 'PDF';

	/// en: 'Lock position'
	String get lockPosition => 'Lock position';

	/// en: 'Write in this note'
	String get write => 'Write in this note';

	/// en: 'Close'
	String get close => 'Close';

	/// en: 'This note is already open'
	String get alreadyOpen => 'This note is already open';
}

// Path: editor.zoomWindow
class Translations$editor$zoomWindow$en {
	Translations$editor$zoomWindow$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Zoom window'
	String get title => 'Zoom window';

	/// en: 'Move back'
	String get back => 'Move back';

	/// en: 'Move on'
	String get forward => 'Move on';

	/// en: 'Next line'
	String get newLine => 'Next line';

	/// en: 'Move on when writing reaches the shaded margin'
	String get autoAdvance => 'Move on when writing reaches the shaded margin';

	/// en: 'Close the zoom window'
	String get close => 'Close the zoom window';
}

// Path: editor.rulerOptions
class Translations$editor$rulerOptions$en {
	Translations$editor$rulerOptions$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final Translations$editor$rulerOptions$shapes$en shapes = Translations$editor$rulerOptions$shapes$en.internal(_root);

	/// en: 'Unit'
	String get unit => 'Unit';

	late final Translations$editor$rulerOptions$units$en units = Translations$editor$rulerOptions$units$en.internal(_root);
	late final Translations$editor$rulerOptions$labelUnits$en labelUnits = Translations$editor$rulerOptions$labelUnits$en.internal(_root);

	/// en: 'Angle unit'
	String get angleUnit => 'Angle unit';

	late final Translations$editor$rulerOptions$angleUnits$en angleUnits = Translations$editor$rulerOptions$angleUnits$en.internal(_root);

	/// en: 'Mark spacing'
	String get markSpacing => 'Mark spacing';

	/// en: 'mm'
	String get mm => 'mm';

	/// en: 'Opacity'
	String get opacity => 'Opacity';

	/// en: 'Pin to the page'
	String get pin => 'Pin to the page';

	/// en: 'Hide the ruler'
	String get hide => 'Hide the ruler';
}

// Path: editor.penOptions
class Translations$editor$penOptions$en {
	Translations$editor$penOptions$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Size'
	String get size => 'Size';

	/// en: 'Size follows the pressure'
	String get dynamicSize => 'Size follows the pressure';

	/// en: 'Same size throughout'
	String get consistentSize => 'Same size throughout';

	/// en: 'Opacity'
	String get opacity => 'Opacity';

	/// en: 'Gap'
	String get gap => 'Gap';

	late final Translations$editor$penOptions$lineStyles$en lineStyles = Translations$editor$penOptions$lineStyles$en.internal(_root);
}

// Path: editor.eraserOptions
class Translations$editor$eraserOptions$en {
	Translations$editor$eraserOptions$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Stroke eraser'
	String get strokeEraser => 'Stroke eraser';

	/// en: 'Area eraser'
	String get areaEraser => 'Area eraser';

	late final Translations$editor$eraserOptions$filters$en filters = Translations$editor$eraserOptions$filters$en.internal(_root);
}

// Path: editor.selectOptions
class Translations$editor$selectOptions$en {
	Translations$editor$selectOptions$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Lasso select'
	String get lassoSelect => 'Lasso select';

	/// en: 'Box select'
	String get boxSelect => 'Box select';
}

// Path: editor.colors
class Translations$editor$colors$en {
	Translations$editor$colors$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Color picker'
	String get colorPicker => 'Color picker';

	/// en: 'Take a color from the page'
	String get eyedropper => 'Take a color from the page';

	/// en: 'Custom $b $h'
	String customBrightnessHue({required Object b, required Object h}) => 'Custom ${b} ${h}';

	/// en: 'Custom $h'
	String customHue({required Object h}) => 'Custom ${h}';

	/// en: 'dark'
	String get dark => 'dark';

	/// en: 'light'
	String get light => 'light';

	/// en: 'Black'
	String get black => 'Black';

	/// en: 'Dark grey'
	String get darkGrey => 'Dark grey';

	/// en: 'Grey'
	String get grey => 'Grey';

	/// en: 'Light grey'
	String get lightGrey => 'Light grey';

	/// en: 'White'
	String get white => 'White';

	/// en: 'Red'
	String get red => 'Red';

	/// en: 'Green'
	String get green => 'Green';

	/// en: 'Cyan'
	String get cyan => 'Cyan';

	/// en: 'Blue'
	String get blue => 'Blue';

	/// en: 'Yellow'
	String get yellow => 'Yellow';

	/// en: 'Purple'
	String get purple => 'Purple';

	/// en: 'Pink'
	String get pink => 'Pink';

	/// en: 'Orange'
	String get orange => 'Orange';

	/// en: 'Pastel red'
	String get pastelRed => 'Pastel red';

	/// en: 'Pastel orange'
	String get pastelOrange => 'Pastel orange';

	/// en: 'Pastel yellow'
	String get pastelYellow => 'Pastel yellow';

	/// en: 'Pastel green'
	String get pastelGreen => 'Pastel green';

	/// en: 'Pastel cyan'
	String get pastelCyan => 'Pastel cyan';

	/// en: 'Pastel blue'
	String get pastelBlue => 'Pastel blue';

	/// en: 'Pastel purple'
	String get pastelPurple => 'Pastel purple';

	/// en: 'Pastel pink'
	String get pastelPink => 'Pastel pink';
}

// Path: editor.imageOptions
class Translations$editor$imageOptions$en {
	Translations$editor$imageOptions$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Image options'
	String get title => 'Image options';

	/// en: 'Invertible'
	String get invertible => 'Invertible';

	/// en: 'Opacity'
	String get opacity => 'Opacity';

	/// en: 'Pattern on top'
	String get patternAbove => 'Pattern on top';

	/// en: 'Download'
	String get download => 'Download';

	/// en: 'Crop'
	String get crop => 'Crop';

	/// en: 'Set as background'
	String get setAsBackground => 'Set as background';

	/// en: 'Remove as background'
	String get removeAsBackground => 'Remove as background';

	/// en: 'Delete'
	String get delete => 'Delete';
}

// Path: editor.pdfQuality
class Translations$editor$pdfQuality$en {
	Translations$editor$pdfQuality$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'PDF export'
	String get title => 'PDF export';

	/// en: 'Smallest'
	String get smallest => 'Smallest';

	/// en: 'Small'
	String get small => 'Small';

	/// en: 'Best'
	String get best => 'Best';

	/// en: 'Pencil and typed text'
	String get resolution => 'Pencil and typed text';

	/// en: '$dpi dpi'
	String dpi({required Object dpi}) => '${dpi} dpi';

	/// en: 'JPEG quality'
	String get jpegQuality => 'JPEG quality';

	/// en: 'Lossless'
	String get lossless => 'Lossless';

	/// en: 'Keep pictures as they are'
	String get keepPictures => 'Keep pictures as they are';

	/// en: 'Export'
	String get export => 'Export';
}

// Path: editor.unprinted
class Translations$editor$unprinted$en {
	Translations$editor$unprinted$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Some of it won't be printed'
	String get title => 'Some of it won\'t be printed';

	/// en: 'On pages $pages, something is in the shaded edge, where your printer won't print it.'
	String message({required Object pages}) => 'On pages ${pages}, something is in the shaded edge, where your printer won\'t print it.';

	/// en: 'Show me'
	String get showMe => 'Show me';

	/// en: 'Export anyway'
	String get exportAnyway => 'Export anyway';
}

// Path: editor.selectionBar
class Translations$editor$selectionBar$en {
	Translations$editor$selectionBar$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Delete'
	String get delete => 'Delete';

	/// en: 'Duplicate'
	String get duplicate => 'Duplicate';

	/// en: 'Copy, to paste into any note'
	String get copy => 'Copy, to paste into any note';

	/// en: 'Unselect'
	String get unselect => 'Unselect';

	/// en: 'Rotation'
	String get rotation => 'Rotation';

	/// en: 'Back to how it was'
	String get rotationReset => 'Back to how it was';

	/// en: 'Copied. Paste it into any note from the selection tool's bar, the menu (⋮) or with Ctrl+V.'
	String get copied => 'Copied. Paste it into any note from the selection tool\'s bar, the menu (⋮) or with Ctrl+V.';

	/// en: 'Cut. Paste it into any note from the selection tool's bar, the menu (⋮) or with Ctrl+V.'
	String get cutDone => 'Cut. Paste it into any note from the selection tool\'s bar, the menu (⋮) or with Ctrl+V.';

	/// en: 'Paste'
	String get paste => 'Paste';

	/// en: 'Thickness'
	String get thickness => 'Thickness';

	/// en: 'Divide into equal parts'
	String get divide => 'Divide into equal parts';

	/// en: 'Divide (select one line or box)'
	String get divideUnavailable => 'Divide (select one line or box)';

	/// en: 'Repeat'
	String get array => 'Repeat';

	/// en: 'Parts'
	String get parts => 'Parts';

	/// en: 'Columns'
	String get columns => 'Columns';

	/// en: 'Rows'
	String get rows => 'Rows';

	/// en: 'Divide by length in mm'
	String get byLength => 'Divide by length in mm';

	/// en: 'Divide into a number of parts'
	String get byParts => 'Divide into a number of parts';

	/// en: 'Every'
	String get every => 'Every';

	/// en: 'Column width'
	String get columnWidth => 'Column width';

	/// en: 'Row height'
	String get rowHeight => 'Row height';

	/// en: 'Across'
	String get across => 'Across';

	/// en: 'Down'
	String get down => 'Down';

	/// en: 'Right or left'
	String get directionAcross => 'Right or left';

	/// en: 'Down or up'
	String get directionDown => 'Down or up';

	/// en: 'Gap'
	String get gap => 'Gap';
}

// Path: editor.shapes
class Translations$editor$shapes$en {
	Translations$editor$shapes$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Corner'
	String get corner => 'Corner';

	/// en: 'Smooth'
	String get smooth => 'Smooth';

	/// en: 'Delete point'
	String get deletePoint => 'Delete point';

	/// en: 'Auto (draw roughly)'
	String get auto => 'Auto (draw roughly)';

	/// en: 'Line'
	String get line => 'Line';

	/// en: 'Arrow'
	String get arrow => 'Arrow';

	/// en: 'Double arrow'
	String get doubleArrow => 'Double arrow';

	/// en: 'Rectangle'
	String get rectangle => 'Rectangle';

	/// en: 'Ellipse'
	String get ellipse => 'Ellipse';

	/// en: 'Triangle'
	String get triangle => 'Triangle';

	/// en: 'Parallelogram'
	String get parallelogram => 'Parallelogram';

	/// en: 'Polygon'
	String get polygon => 'Polygon';

	/// en: 'Star'
	String get star => 'Star';

	/// en: 'Axes'
	String get axes => 'Axes';

	/// en: 'Corners'
	String get corners => 'Corners';

	late final Translations$editor$shapes$categories$en categories = Translations$editor$shapes$categories$en.internal(_root);
}

// Path: editor.menu
class Translations$editor$menu$en {
	Translations$editor$menu$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Clear page $page/$totalPages'
	String clearPage({required Object page, required Object totalPages}) => 'Clear page ${page}/${totalPages}';

	/// en: 'Clear all pages'
	String get clearAllPages => 'Clear all pages';

	/// en: 'Insert page below'
	String get insertPage => 'Insert page below';

	/// en: 'Duplicate page'
	String get duplicatePage => 'Duplicate page';

	/// en: 'Rotate page'
	String get rotatePage => 'Rotate page';

	/// en: 'Turn page'
	String get turnPage => 'Turn page';

	/// en: 'Stretch to landscape'
	String get stretchToLandscape => 'Stretch to landscape';

	/// en: 'Stretch to portrait'
	String get stretchToPortrait => 'Stretch to portrait';

	/// en: 'Delete page'
	String get deletePage => 'Delete page';

	/// en: 'Line height'
	String get lineHeight => 'Line height';

	/// en: 'Also controls the text size for typed notes'
	String get lineHeightDescription => 'Also controls the text size for typed notes';

	/// en: 'Line thickness'
	String get lineThickness => 'Line thickness';

	/// en: 'Background line thickness'
	String get lineThicknessDescription => 'Background line thickness';

	late final Translations$editor$menu$patternLayout$en patternLayout = Translations$editor$menu$patternLayout$en.internal(_root);

	/// en: 'Background image fit'
	String get backgroundImageFit => 'Background image fit';

	/// en: 'Background pattern'
	String get backgroundPattern => 'Background pattern';

	/// en: 'Import'
	String get import => 'Import';

	/// en: 'Watch for updates on the server'
	String get watchServer => 'Watch for updates on the server';

	/// en: 'Editing is disabled while watching the server'
	String get watchServerReadOnly => 'Editing is disabled while watching the server';

	late final Translations$editor$menu$boxFits$en boxFits = Translations$editor$menu$boxFits$en.internal(_root);

	/// en: 'Own pattern ($pattern): use the note's'
	String ownPattern({required Object pattern}) => 'Own pattern (${pattern}): use the note\'s';

	late final Translations$editor$menu$patternFor$en patternFor = Translations$editor$menu$patternFor$en.internal(_root);
	late final Translations$editor$menu$bgPatterns$en bgPatterns = Translations$editor$menu$bgPatterns$en.internal(_root);
}

// Path: editor.photoPdfError
class Translations$editor$photoPdfError$en {
	Translations$editor$photoPdfError$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Error'
	String get title => 'Error';

	/// en: 'PDF files cannot be added as image. Use "Import > PDF" for that.'
	String get message => 'PDF files cannot be added as image. Use "${_root.editor.menu.import} > PDF" for that.';
}

// Path: editor.readOnlyBanner
class Translations$editor$readOnlyBanner$en {
	Translations$editor$readOnlyBanner$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Read-only mode'
	String get title => 'Read-only mode';

	/// en: 'You are currently watching for updates on the server. Editing is disabled in this mode.'
	String get watchingServer => 'You are currently watching for updates on the server. Editing is disabled in this mode.';

	/// en: 'Failed to load note. It may be corrupted or still being downloaded.'
	String get corrupted => 'Failed to load note. It may be corrupted or still being downloaded.';
}

// Path: editor.versionTooNew
class Translations$editor$versionTooNew$en {
	Translations$editor$versionTooNew$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'This note was edited using a newer version of Saber'
	String get title => 'This note was edited using a newer version of Saber';

	/// en: 'Editing this note may result in some information being lost. Do you want to ignore this and edit it anyway?'
	String get subtitle => 'Editing this note may result in some information being lost. Do you want to ignore this and edit it anyway?';

	/// en: 'Allow editing'
	String get allowEditing => 'Allow editing';
}

// Path: editor.quill
class Translations$editor$quill$en {
	Translations$editor$quill$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Type something here…'
	String get typeSomething => 'Type something here…';
}

// Path: editor.hud
class Translations$editor$hud$en {
	Translations$editor$hud$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Unlock zoom'
	String get unlockZoom => 'Unlock zoom';

	/// en: 'Lock zoom'
	String get lockZoom => 'Lock zoom';

	/// en: 'Unlock position'
	String get unlockPosition => 'Unlock position';

	/// en: 'Lock position'
	String get lockPosition => 'Lock position';

	/// en: 'Enable single-finger panning'
	String get unlockSingleFingerPan => 'Enable single-finger panning';

	/// en: 'Disable single-finger panning'
	String get lockSingleFingerPan => 'Disable single-finger panning';

	/// en: 'Unlock panning to horizontal or vertical'
	String get unlockAxisAlignedPan => 'Unlock panning to horizontal or vertical';

	/// en: 'Lock panning to horizontal or vertical'
	String get lockAxisAlignedPan => 'Lock panning to horizontal or vertical';

	/// en: 'Hold: pan only horizontally or vertically'
	String get holdForAligned => 'Hold: pan only horizontally or vertically';

	/// en: 'Hold: pan in any direction'
	String get holdForAnyDirection => 'Hold: pan in any direction';

	/// en: 'Zoom to real size ($paper page width)'
	String realSize({required Object paper}) => 'Zoom to real size (${paper} page width)';
}

// Path: sentry.consent.description
class Translations$sentry$consent$description$en {
	Translations$sentry$consent$description$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Would you like to automatically report unexpected errors? This helps me identify and fix issues faster.'
	String get question => 'Would you like to automatically report unexpected errors? This helps me identify and fix issues faster.';

	/// en: 'The reports may contain information about the error and your device. I've made every effort to filter out personal data but some may remain.'
	String get scope => 'The reports may contain information about the error and your device. I\'ve made every effort to filter out personal data but some may remain.';

	/// en: 'If you grant consent, error reporting will be enabled after you restart the app.'
	String get currentlyOff => 'If you grant consent, error reporting will be enabled after you restart the app.';

	/// en: 'If you revoke consent, please restart the app to disable error reporting.'
	String get currentlyOn => 'If you revoke consent, please restart the app to disable error reporting.';

	/// en: 'Learn more in the ${link(privacy policy)}.'
	TextSpan learnMoreInPrivacyPolicy({required InlineSpanBuilder link}) => TextSpan(children: [
		const TextSpan(text: 'Learn more in the '),
		link('privacy policy'),
		const TextSpan(text: '.'),
	]);
}

// Path: sentry.consent.answers
class Translations$sentry$consent$answers$en {
	Translations$sentry$consent$answers$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Yes'
	String get yes => 'Yes';

	/// en: 'No'
	String get no => 'No';

	/// en: 'Ask me later'
	String get later => 'Ask me later';
}

// Path: settings.prefDescriptions.hideFingerDrawing
class Translations$settings$prefDescriptions$hideFingerDrawing$en {
	Translations$settings$prefDescriptions$hideFingerDrawing$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Prevents accidental toggling'
	String get shown => 'Prevents accidental toggling';

	/// en: 'Finger drawing is fixed as enabled'
	String get fixedOn => 'Finger drawing is fixed as enabled';

	/// en: 'Finger drawing is fixed as disabled'
	String get fixedOff => 'Finger drawing is fixed as disabled';
}

// Path: settings.prefDescriptions.sentry
class Translations$settings$prefDescriptions$sentry$en {
	Translations$settings$prefDescriptions$sentry$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Active'
	String get active => 'Active';

	/// en: 'Inactive'
	String get inactive => 'Inactive';

	/// en: 'Active until you restart the app'
	String get activeUntilRestart => 'Active until you restart the app';

	/// en: 'Inactive until you restart the app'
	String get inactiveUntilRestart => 'Inactive until you restart the app';
}

// Path: login.ncLoginStep.loginFlow
class Translations$login$ncLoginStep$loginFlow$en {
	Translations$login$ncLoginStep$loginFlow$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Please authorize Saber to access your Nextcloud account'
	String get pleaseAuthorize => 'Please authorize Saber to access your Nextcloud account';

	/// en: 'Please follow the prompts in the Nextcloud interface'
	String get followPrompts => 'Please follow the prompts in the Nextcloud interface';

	/// en: 'Login page didn't open? Click here'
	String get browserDidntOpen => 'Login page didn\'t open? Click here';
}

// Path: login.encLoginStep.encFaq.0
class Translations$login$encLoginStep$encFaq$0$en {
	Translations$login$encLoginStep$encFaq$0$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'What is an encryption password? Why use two passwords?'
	String get q => 'What is an encryption password? Why use two passwords?';

	/// en: 'The Nextcloud password is used to access the cloud. The encryption password "scrambles" your data before it ever reaches the cloud. Even if someone gains access to your Nextcloud account, your notes will remain safe and encrypted with a separate password. This provides you a second layer of security to protect your data. No-one can access your notes on the server without your encryption password, but this also means that if you forget your encryption password, you will lose access to your data.'
	String get a => 'The Nextcloud password is used to access the cloud. The encryption password "scrambles" your data before it ever reaches the cloud.\nEven if someone gains access to your Nextcloud account, your notes will remain safe and encrypted with a separate password. This provides you a second layer of security to protect your data.\nNo-one can access your notes on the server without your encryption password, but this also means that if you forget your encryption password, you will lose access to your data.';
}

// Path: login.encLoginStep.encFaq.1
class Translations$login$encLoginStep$encFaq$1$en {
	Translations$login$encLoginStep$encFaq$1$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'I haven't set an encryption password yet. Where do I get it?'
	String get q => 'I haven\'t set an encryption password yet. Where do I get it?';

	/// en: 'Choose a new encryption password and enter it above. Saber will generate your encryption keys from this password automatically.'
	String get a => 'Choose a new encryption password and enter it above.\nSaber will generate your encryption keys from this password automatically.';
}

// Path: login.encLoginStep.encFaq.2
class Translations$login$encLoginStep$encFaq$2$en {
	Translations$login$encLoginStep$encFaq$2$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Can I use the same password as my Nextcloud account?'
	String get q => 'Can I use the same password as my Nextcloud account?';

	/// en: 'Yes, but keep in mind that it would be easier for the server administrator or someone else to access your notes if they gain access to your Nextcloud account.'
	String get a => 'Yes, but keep in mind that it would be easier for the server administrator or someone else to access your notes if they gain access to your Nextcloud account.';
}

// Path: editor.rulerOptions.shapes
class Translations$editor$rulerOptions$shapes$en {
	Translations$editor$rulerOptions$shapes$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Ruler'
	String get ruler => 'Ruler';

	/// en: 'Try square'
	String get trySquare => 'Try square';

	/// en: 'Set square with protractor'
	String get setSquare => 'Set square with protractor';
}

// Path: editor.rulerOptions.units
class Translations$editor$rulerOptions$units$en {
	Translations$editor$rulerOptions$units$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'mm / cm'
	String get mm => 'mm / cm';

	/// en: 'inch'
	String get inch => 'inch';

	/// en: 'pt / pica'
	String get points => 'pt / pica';

	/// en: 'Custom'
	String get custom => 'Custom';
}

// Path: editor.rulerOptions.labelUnits
class Translations$editor$rulerOptions$labelUnits$en {
	Translations$editor$rulerOptions$labelUnits$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'cm'
	String get cm => 'cm';

	/// en: 'in'
	String get inch => 'in';

	/// en: 'pc'
	String get pica => 'pc';
}

// Path: editor.rulerOptions.angleUnits
class Translations$editor$rulerOptions$angleUnits$en {
	Translations$editor$rulerOptions$angleUnits$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Degrees (°)'
	String get degrees => 'Degrees (°)';

	/// en: 'Radians (rad)'
	String get radians => 'Radians (rad)';
}

// Path: editor.penOptions.lineStyles
class Translations$editor$penOptions$lineStyles$en {
	Translations$editor$penOptions$lineStyles$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Solid line'
	String get solid => 'Solid line';

	/// en: 'Dashed line'
	String get dashed => 'Dashed line';

	/// en: 'Dotted line'
	String get dotted => 'Dotted line';

	/// en: 'Dash-dot line'
	String get dashDot => 'Dash-dot line';
}

// Path: editor.eraserOptions.filters
class Translations$editor$eraserOptions$filters$en {
	Translations$editor$eraserOptions$filters$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Erase everything'
	String get everything => 'Erase everything';

	/// en: 'Erase only pens'
	String get pens => 'Erase only pens';

	/// en: 'Erase only highlighter and tape'
	String get markers => 'Erase only highlighter and tape';

	/// en: 'Erase only fills'
	String get fills => 'Erase only fills';
}

// Path: editor.shapes.categories
class Translations$editor$shapes$categories$en {
	Translations$editor$shapes$categories$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Lines'
	String get lines => 'Lines';

	/// en: 'Closed shapes'
	String get closed => 'Closed shapes';

	/// en: 'Graphs'
	String get graphs => 'Graphs';
}

// Path: editor.menu.patternLayout
class Translations$editor$menu$patternLayout$en {
	Translations$editor$menu$patternLayout$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Pattern layout'
	String get title => 'Pattern layout';

	/// en: 'Exact spacing, where the pattern starts and margins without it, in mm'
	String get description => 'Exact spacing, where the pattern starts and margins without it, in mm';

	/// en: 'Spacing'
	String get spacing => 'Spacing';

	/// en: 'First line from the top'
	String get fromTop => 'First line from the top';

	/// en: 'First column from the left'
	String get fromLeft => 'First column from the left';

	/// en: 'Left margin'
	String get marginLeft => 'Left margin';

	/// en: 'Right margin'
	String get marginRight => 'Right margin';

	/// en: 'Top margin'
	String get marginTop => 'Top margin';

	/// en: 'Bottom margin'
	String get marginBottom => 'Bottom margin';

	/// en: 'This note's print scale'
	String get printScale => 'This note\'s print scale';

	/// en: 'Log axes'
	String get logAxes => 'Log axes';

	/// en: 'Across'
	String get logX => 'Across';

	/// en: 'Up'
	String get logY => 'Up';

	/// en: 'Both'
	String get logBoth => 'Both';

	/// en: 'Decades per page'
	String get decades => 'Decades per page';

	/// en: 'Decades across'
	String get decadesAcross => 'Decades across';

	/// en: 'Decades up'
	String get decadesUp => 'Decades up';

	/// en: 'Count from the right'
	String get reverseX => 'Count from the right';

	/// en: 'Count from the top'
	String get reverseY => 'Count from the top';

	/// en: 'Thin lines'
	String get logFineLines => 'Thin lines';

	late final Translations$editor$menu$patternLayout$printableArea$en printableArea = Translations$editor$menu$patternLayout$printableArea$en.internal(_root);

	/// en: 'Set in this note before the printer setting, and used instead of it.'
	String get printScaleDescription => 'Set in this note before the printer setting, and used instead of it.';

	/// en: 'Use the printer setting instead'
	String get clearPrintScale => 'Use the printer setting instead';
}

// Path: editor.menu.boxFits
class Translations$editor$menu$boxFits$en {
	Translations$editor$menu$boxFits$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Stretch'
	String get fill => 'Stretch';

	/// en: 'Cover'
	String get cover => 'Cover';

	/// en: 'Contain'
	String get contain => 'Contain';
}

// Path: editor.menu.patternFor
class Translations$editor$menu$patternFor$en {
	Translations$editor$menu$patternFor$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'All pages'
	String get allPages => 'All pages';

	/// en: 'This page'
	String get thisPage => 'This page';
}

// Path: editor.menu.bgPatterns
class Translations$editor$menu$bgPatterns$en {
	Translations$editor$menu$bgPatterns$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Blank'
	String get none => 'Blank';

	/// en: 'College-ruled'
	String get college => 'College-ruled';

	/// en: 'College-ruled (Reverse)'
	String get collegeRtl => 'College-ruled (Reverse)';

	/// en: 'Lined'
	String get lined => 'Lined';

	/// en: 'Grid'
	String get grid => 'Grid';

	/// en: 'Dots'
	String get dots => 'Dots';

	/// en: 'Staffs'
	String get staffs => 'Staffs';

	/// en: 'Tablature'
	String get tablature => 'Tablature';

	/// en: 'Cornell'
	String get cornell => 'Cornell';

	/// en: 'Log paper'
	String get log => 'Log paper';

	/// en: 'Millimetre paper'
	String get millimetre => 'Millimetre paper';
}

// Path: editor.menu.patternLayout.printableArea
class Translations$editor$menu$patternLayout$printableArea$en {
	Translations$editor$menu$patternLayout$printableArea$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Printer…'
	String get open => 'Printer…';

	/// en: 'Printer'
	String get title => 'Printer';

	/// en: 'The paper and the margins your printer can't print on, in mm, so exported patterns print true to size. Your printer's settings or manual give them. On Linux, `ipptool -tv ipp://localhost/printers/NAME get-printer-attributes.test | grep media-col-default` shows them in hundredths of a mm.'
	String get description => 'The paper and the margins your printer can\'t print on, in mm, so exported patterns print true to size. Your printer\'s settings or manual give them. On Linux, `ipptool -tv ipp://localhost/printers/NAME get-printer-attributes.test | grep media-col-default` shows them in hundredths of a mm.';

	/// en: 'Paper width'
	String get paperWidth => 'Paper width';

	/// en: 'Paper height'
	String get paperHeight => 'Paper height';

	/// en: 'Left margin'
	String get marginLeft => 'Left margin';

	/// en: 'Right margin'
	String get marginRight => 'Right margin';

	/// en: 'Top margin'
	String get marginTop => 'Top margin';

	/// en: 'Bottom margin'
	String get marginBottom => 'Bottom margin';

	/// en: 'Shrinks to fit'
	String get shrink => 'Shrinks to fit';

	/// en: 'Cuts off'
	String get cut => 'Cuts off';

	/// en: 'What your printer does with the margins'
	String get modeDescription => 'What your printer does with the margins';

	/// en: 'Fit everything (writing prints a little small)'
	String get fitEverything => 'Fit everything (writing prints a little small)';

	/// en: 'Pages print at $scale of their size, so exports draw them that much bigger. The middle prints true to size; the shaded edges are left out.'
	String resultShrink({required Object scale}) => 'Pages print at ${scale} of their size, so exports draw them that much bigger. The middle prints true to size; the shaded edges are left out.';

	/// en: 'Pages print at $scale of their size, writing too; exported patterns are drawn that much bigger so they print true to size.'
	String resultFitEverything({required Object scale}) => 'Pages print at ${scale} of their size, writing too; exported patterns are drawn that much bigger so they print true to size.';

	/// en: 'Exported patterns stay inside the part that's printed; the shaded edges are left out.'
	String get resultCut => 'Exported patterns stay inside the part that\'s printed; the shaded edges are left out.';

	/// en: 'Shade what isn't printed on pages'
	String get showStrip => 'Shade what isn\'t printed on pages';

	/// en: 'The margins leave no room on the paper.'
	String get invalid => 'The margins leave no room on the paper.';

	/// en: 'Not set up'
	String get clear => 'Not set up';

	/// en: 'Use this'
	String get apply => 'Use this';

	/// en: 'Not set up: patterns are exported as they are'
	String get summaryNone => 'Not set up: patterns are exported as they are';

	/// en: 'Shrinks pages to $scale'
	String summaryShrink({required Object scale}) => 'Shrinks pages to ${scale}';

	/// en: 'Cuts off its margins'
	String get summaryCut => 'Cuts off its margins';
}
