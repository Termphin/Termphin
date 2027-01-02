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
		  ) {
		_meta.setFlatMapFunction(_flatMapFunction);
	}

	/// Metadata for the translations of <en>.
	final TranslationMetadata<AppLocale, Translations> _meta;
	@override TranslationMetadata<AppLocale, Translations> get $meta => _meta;

	/// Access flat map
	dynamic operator[](String key) => _meta.getTranslation(key);

	late final Translations _root = this; // ignore: unused_field

	Translations $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => Translations(meta: meta ?? this.$meta);

	// Translations
	late final Translations$nav$en nav = Translations$nav$en.internal(_root);
	late final Translations$errorReports$en errorReports = Translations$errorReports$en.internal(_root);
	late final Translations$avatar$en avatar = Translations$avatar$en.internal(_root);
	late final Translations$common$en common = Translations$common$en.internal(_root);
	late final Translations$lock$en lock = Translations$lock$en.internal(_root);
	late final Translations$profiles$en profiles = Translations$profiles$en.internal(_root);
	late final Translations$profileForm$en profileForm = Translations$profileForm$en.internal(_root);
	late final Translations$keys$en keys = Translations$keys$en.internal(_root);
	late final Translations$terminal$en terminal = Translations$terminal$en.internal(_root);
	late final Translations$sftp$en sftp = Translations$sftp$en.internal(_root);
	late final Translations$editor$en editor = Translations$editor$en.internal(_root);
	late final Translations$tail$en tail = Translations$tail$en.internal(_root);
	late final Translations$usage$en usage = Translations$usage$en.internal(_root);
	late final Translations$document$en document = Translations$document$en.internal(_root);
	late final Translations$settings$en settings = Translations$settings$en.internal(_root);
	late final Translations$exportScreen$en exportScreen = Translations$exportScreen$en.internal(_root);
	late final Translations$connection$en connection = Translations$connection$en.internal(_root);
	late final Translations$connectionLog$en connectionLog = Translations$connectionLog$en.internal(_root);
	late final Translations$groups$en groups = Translations$groups$en.internal(_root);
	late final Translations$tunnels$en tunnels = Translations$tunnels$en.internal(_root);
	late final Translations$notifications$en notifications = Translations$notifications$en.internal(_root);
	late final Translations$linkPreview$en linkPreview = Translations$linkPreview$en.internal(_root);
	late final Translations$session$en session = Translations$session$en.internal(_root);
	late final Translations$snippets$en snippets = Translations$snippets$en.internal(_root);
	late final Translations$toolbar$en toolbar = Translations$toolbar$en.internal(_root);
	late final Translations$actionDock$en actionDock = Translations$actionDock$en.internal(_root);
	late final Translations$share$en share = Translations$share$en.internal(_root);
	late final Translations$terminalSearch$en terminalSearch = Translations$terminalSearch$en.internal(_root);
	late final Translations$commandPalette$en commandPalette = Translations$commandPalette$en.internal(_root);
	late final Translations$background$en background = Translations$background$en.internal(_root);
	late final Translations$analyticsConsent$en analyticsConsent = Translations$analyticsConsent$en.internal(_root);
	late final Translations$onboarding$en onboarding = Translations$onboarding$en.internal(_root);
	late final Translations$serverGuide$en serverGuide = Translations$serverGuide$en.internal(_root);
	late final Translations$whatsNew$en whatsNew = Translations$whatsNew$en.internal(_root);
	late final Translations$hostKey$en hostKey = Translations$hostKey$en.internal(_root);
	late final Translations$keyboardInteractive$en keyboardInteractive = Translations$keyboardInteractive$en.internal(_root);
	late final Translations$manual$en manual = Translations$manual$en.internal(_root);
	late final Translations$tagMigration$en tagMigration = Translations$tagMigration$en.internal(_root);
	late final Translations$selection$en selection = Translations$selection$en.internal(_root);
	late final Translations$globalSearch$en globalSearch = Translations$globalSearch$en.internal(_root);
	late final Translations$commands$en commands = Translations$commands$en.internal(_root);
	late final Translations$window$en window = Translations$window$en.internal(_root);
	late final Translations$contextMenu$en contextMenu = Translations$contextMenu$en.internal(_root);
	late final Translations$frameStats$en frameStats = Translations$frameStats$en.internal(_root);
	late final Translations$account$en account = Translations$account$en.internal(_root);
	late final Translations$serversPanel$en serversPanel = Translations$serversPanel$en.internal(_root);
	late final Translations$agentFeatures$en agentFeatures = Translations$agentFeatures$en.internal(_root);
	late final Translations$proFeature$en proFeature = Translations$proFeature$en.internal(_root);
	late final Translations$proDemo$en proDemo = Translations$proDemo$en.internal(_root);
	late final Translations$proHub$en proHub = Translations$proHub$en.internal(_root);
	late final Translations$proWelcome$en proWelcome = Translations$proWelcome$en.internal(_root);
	late final Translations$legalUpdate$en legalUpdate = Translations$legalUpdate$en.internal(_root);
	late final Translations$updates$en updates = Translations$updates$en.internal(_root);
	late final Translations$certificates$en certificates = Translations$certificates$en.internal(_root);
	late final Translations$passwords$en passwords = Translations$passwords$en.internal(_root);
}

// Path: nav
class Translations$nav$en {
	Translations$nav$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Home'
	String get home => 'Home';

	/// en: 'Tunnels'
	String get tunnels => 'Tunnels';

	/// en: 'Snippets'
	String get snippets => 'Snippets';

	/// en: 'Keys'
	String get keys => 'Keys';

	/// en: 'Settings'
	String get settings => 'Settings';

	/// en: 'Collapse sidebar'
	String get collapseSidebar => 'Collapse sidebar';

	/// en: 'Expand sidebar'
	String get expandSidebar => 'Expand sidebar';

	/// en: 'Sessions'
	String get sessions => 'Sessions';
}

// Path: errorReports
class Translations$errorReports$en {
	Translations$errorReports$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'No errors recorded'
	String get empty => 'No errors recorded';

	/// en: 'When Termphin runs into an error, it shows up here so you can send it to us.'
	String get emptySubtitle => 'When Termphin runs into an error, it shows up here so you can send it to us.';

	/// en: 'Kept on this device only. Nothing is sent until you send it.'
	String get privacy => 'Kept on this device only. Nothing is sent until you send it.';

	/// en: 'Send by email'
	String get sendEmail => 'Send by email';

	/// en: 'Share'
	String get share => 'Share';

	/// en: 'Clear'
	String get clear => 'Clear';

	/// en: 'Clear error reports?'
	String get clearTitle => 'Clear error reports?';

	/// en: 'Every recorded error is removed from this device.'
	String get clearMessage => 'Every recorded error is removed from this device.';

	/// en: '{count} times'
	String repeated({required Object count}) => '${count} times';

	/// en: 'Termphin error report'
	String get emailSubject => 'Termphin error report';
}

// Path: avatar
class Translations$avatar$en {
	Translations$avatar$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	Map<String, String> get icons => {
		'desktop': 'Desktop',
		'hardDrives': 'Server',
		'cloud': 'Cloud',
		'database': 'Database',
		'globe': 'Globe',
		'house': 'House',
		'terminal': 'Terminal',
		'robot': 'Robot',
		'lightning': 'Lightning',
		'shieldCheck': 'Shield',
		'gameController': 'Game controller',
		'cpu': 'Processor',
	};
	Map<String, String> get colors => {
		'4DA3FF': 'Blue',
		'4ADE80': 'Green',
		'8B5CF6': 'Purple',
		'F59E0B': 'Orange',
		'F87171': 'Red',
		'06B6D4': 'Cyan',
		'F472B6': 'Pink',
	};
}

// Path: common
class Translations$common$en {
	Translations$common$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Increase {name}'
	String increase({required Object name}) => 'Increase ${name}';

	/// en: 'Decrease {name}'
	String decrease({required Object name}) => 'Decrease ${name}';

	/// en: 'More actions'
	String get moreActions => 'More actions';

	/// en: 'Move up'
	String get moveUp => 'Move up';

	/// en: 'Move down'
	String get moveDown => 'Move down';

	/// en: 'Remove'
	String get remove => 'Remove';

	/// en: 'Previous'
	String get previous => 'Previous';

	/// en: 'Next'
	String get next => 'Next';

	/// en: '×{count}'
	String repeatCount({required Object count}) => '×${count}';

	/// en: 'Apply'
	String get apply => 'Apply';

	/// en: 'Cancel'
	String get cancel => 'Cancel';

	/// en: 'Save'
	String get save => 'Save';

	/// en: 'Delete'
	String get delete => 'Delete';

	/// en: 'Rename'
	String get rename => 'Rename';

	/// en: 'Import'
	String get import => 'Import';

	/// en: 'Done'
	String get done => 'Done';

	/// en: 'Copy'
	String get copy => 'Copy';

	/// en: 'Discard'
	String get discard => 'Discard';

	/// en: 'Discard changes?'
	String get unsavedTitle => 'Discard changes?';

	/// en: 'What you changed here is not saved yet. Leave without saving it?'
	String get unsavedMessage => 'What you changed here is not saved yet. Leave without saving it?';

	/// en: 'Required'
	String get required => 'Required';

	/// en: 'Invalid'
	String get invalid => 'Invalid';

	/// en: 'optional'
	String get optional => 'optional';

	/// en: 'Reset'
	String get reset => 'Reset';

	/// en: 'Edit'
	String get edit => 'Edit';

	/// en: 'Try again'
	String get retry => 'Try again';

	/// en: 'Back'
	String get back => 'Back';

	/// en: 'Refresh'
	String get refresh => 'Refresh';

	/// en: 'Show password'
	String get showPassword => 'Show password';

	/// en: 'Hide password'
	String get hidePassword => 'Hide password';

	/// en: 'Close'
	String get close => 'Close';

	/// en: 'Disable'
	String get disable => 'Disable';

	/// en: 'Name'
	String get name => 'Name';

	/// en: 'Public key copied.'
	String get keyCopied => 'Public key copied.';

	/// en: 'Copied.'
	String get copied => 'Copied.';

	/// en: 'Paste'
	String get paste => 'Paste';

	/// en: 'Share'
	String get share => 'Share';

	/// en: 'Allow'
	String get allow => 'Allow';

	/// en: 'Allowed'
	String get allowed => 'Allowed';

	/// en: 'just now'
	String get justNow => 'just now';

	/// en: '{minutes}m ago'
	String minutesAgo({required Object minutes}) => '${minutes}m ago';

	/// en: '{hours}h ago'
	String hoursAgo({required Object hours}) => '${hours}h ago';

	/// en: '{days}d ago'
	String daysAgo({required Object days}) => '${days}d ago';

	/// en: 'Duplicate'
	String get duplicate => 'Duplicate';

	/// en: 'Select all'
	String get selectAll => 'Select all';

	/// en: 'Clear selection'
	String get clearSelection => 'Clear selection';

	/// en: 'Clear all'
	String get clearAll => 'Clear all';

	/// en: 'Clear search'
	String get clearSearch => 'Clear search';

	/// en: 'Undo'
	String get undo => 'Undo';
}

// Path: lock
class Translations$lock$en {
	Translations$lock$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Incorrect PIN'
	String get incorrectPin => 'Incorrect PIN';

	/// en: 'Set PIN'
	String get setPin => 'Set PIN';

	/// en: 'Confirm PIN'
	String get confirmPin => 'Confirm PIN';

	/// en: 'PINs don't match - try again'
	String get pinMismatch => 'PINs don\'t match - try again';

	/// en: 'Authenticate to open Termphin'
	String get authenticateReason => 'Authenticate to open Termphin';

	/// en: 'Enter your PIN'
	String get enterPin => 'Enter your PIN';

	/// en: 'Change how Termphin is locked'
	String get confirmChange => 'Change how Termphin is locked';

	/// en: 'Checking…'
	String get checking => 'Checking…';

	/// en: '(one) {Incorrect PIN. One more try before a short wait.} (other) {Incorrect PIN. {count} more tries before a short wait.}'
	String incorrectPinTriesLeft({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Incorrect PIN. One more try before a short wait.',
		other: 'Incorrect PIN. ${count} more tries before a short wait.',
	);

	/// en: 'Too many attempts. Try again in {time}.'
	String tooManyAttempts({required Object time}) => 'Too many attempts. Try again in ${time}.';

	/// en: '4 to 6 digits'
	String get pinLengthHint => '4 to 6 digits';

	/// en: '4 to 6 digits - type it, Enter to go on with fewer than 6'
	String get pinLengthHintDesktop => '4 to 6 digits - type it, Enter to go on with fewer than 6';

	/// en: 'Next'
	String get pinNext => 'Next';

	/// en: 'Type your PIN'
	String get typePinHint => 'Type your PIN';
}

// Path: profiles
class Translations$profiles$en {
	Translations$profiles$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Your machines'
	String get machinesHeading => 'Your machines';

	/// en: 'Delete machine?'
	String get deleteTitle => 'Delete machine?';

	/// en: 'Are you sure you want to delete "{name}"?'
	String deleteConfirm({required Object name}) => 'Are you sure you want to delete "${name}"?';

	/// en: 'Machine deleted.'
	String get deleted => 'Machine deleted.';

	/// en: 'Public key "{name}" copied.'
	String keyCopied({required Object name}) => 'Public key "${name}" copied.';

	/// en: 'Search machines…'
	String get searchHint => 'Search machines…';

	/// en: 'Recent'
	String get sortRecent => 'Recent';

	/// en: 'A-z'
	String get sortAZ => 'A-z';

	/// en: 'Z-a'
	String get sortZA => 'Z-a';

	/// en: 'No results for "{query}"'
	String noResults({required Object query}) => 'No results for "${query}"';

	/// en: 'Add machine'
	String get addMachineButton => 'Add machine';

	/// en: 'Add your first machine'
	String get addFirstMachine => 'Add your first machine';

	/// en: 'No machines yet'
	String get emptyMachinesTitle => 'No machines yet';

	/// en: 'Add a server you can SSH into to start your first session.'
	String get emptyMachinesSubtitle => 'Add a server you can SSH into to start your first session.';

	/// en: 'More actions'
	String get moreActions => 'More actions';

	/// en: 'Sort machines'
	String get sortMachines => 'Sort machines';

	/// en: 'Return to {name}'
	String returnToSession({required Object name}) => 'Return to ${name}';

	/// en: 'No server yet?'
	String get noServerYet => 'No server yet?';

	/// en: 'Have them on another device?'
	String get onAnotherDevice => 'Have them on another device?';

	/// en: 'user@host'
	String get quickAddHint => 'user@host';

	/// en: 'Add this machine'
	String get quickAddTooltip => 'Add this machine';

	/// en: 'Type it the way you would after ssh, like user@server.'
	String get quickAddInvalid => 'Type it the way you would after ssh, like user@server.';

	/// en: 'This computer'
	String get thisComputer => 'This computer';

	/// en: 'Hide this computer'
	String get hideThisComputer => 'Hide this computer';

	/// en: 'Connect without agent'
	String get connectWithoutAgent => 'Connect without agent';
}

// Path: profileForm
class Translations$profileForm$en {
	Translations$profileForm$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Change avatar'
	String get changeAvatar => 'Change avatar';

	/// en: 'New machine'
	String get newTitle => 'New machine';

	/// en: 'Edit machine'
	String get editTitle => 'Edit machine';

	/// en: 'Connection'
	String get connection => 'Connection';

	/// en: 'e.g. Production'
	String get nameHint => 'e.g. Production';

	/// en: 'Host'
	String get host => 'Host';

	/// en: '192.168.1.1'
	String get hostHint => '192.168.1.1';

	/// en: 'Port'
	String get port => 'Port';

	/// en: '22'
	String get portHint => '22';

	/// en: 'Username'
	String get username => 'Username';

	/// en: 'root'
	String get usernameHint => 'root';

	/// en: 'Authentication'
	String get authentication => 'Authentication';

	/// en: 'No authentication'
	String get noAuth => 'No authentication';

	/// en: 'Password'
	String get password => 'Password';

	/// en: 'SSH key'
	String get sshKey => 'SSH key';

	/// en: 'Passphrase'
	String get passphrase => 'Passphrase';

	/// en: 'Enter key manually'
	String get enterKeyManually => 'Enter key manually';

	/// en: 'Private key is required.'
	String get privateKeyRequired => 'Private key is required.';

	/// en: 'Could not save: {error}'
	String saveFailed({required Object error}) => 'Could not save: ${error}';

	/// en: 'Avatar'
	String get avatar => 'Avatar';

	/// en: 'More options'
	String get moreOptions => 'More options';

	/// en: 'Termphin agent, fallback hosts, jump host'
	String get moreOptionsHint => 'Termphin agent, fallback hosts, jump host';

	/// en: '(one) {{n} fallback host} (other) {{n} fallback hosts}'
	String moreFallbacks({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} fallback host',
		other: '${n} fallback hosts',
	);

	/// en: 'via {name}'
	String moreJumpHost({required Object name}) => 'via ${name}';

	/// en: 'via a jump host'
	String get moreJumpHostHidden => 'via a jump host';

	/// en: 'no agent'
	String get moreNoAgent => 'no agent';

	/// en: 'Fallback addresses'
	String get fallbackHosts => 'Fallback addresses';

	/// en: 'Tried in order if the host above doesn't answer, e.g. a Tailscale IP or a LAN address.'
	String get fallbackHostsHint => 'Tried in order if the host above doesn\'t answer, e.g. a Tailscale IP or a LAN address.';

	/// en: 'host or host:port'
	String get fallbackHostHint => 'host or host:port';

	/// en: 'Add address'
	String get addFallbackHost => 'Add address';

	/// en: 'No fallback addresses yet.'
	String get fallbackHostsEmpty => 'No fallback addresses yet.';

	/// en: 'Always try the main address first'
	String get mainHostFirst => 'Always try the main address first';

	/// en: 'Turn off to start with the address that worked last time.'
	String get mainHostFirstHint => 'Turn off to start with the address that worked last time.';

	/// en: 'Enter a host, optionally as host:port.'
	String get fallbackHostInvalid => 'Enter a host, optionally as host:port.';

	/// en: 'Jump host'
	String get jumpHost => 'Jump host';

	/// en: 'Connect through another machine first, the way OpenSSH's ProxyJump does. The session with this host stays end-to-end encrypted - the jump host moves the bytes, it cannot read them.'
	String get jumpHostHint => 'Connect through another machine first, the way OpenSSH\'s ProxyJump does. The session with this host stays end-to-end encrypted - the jump host moves the bytes, it cannot read them.';

	/// en: 'Connect directly'
	String get jumpHostNone => 'Connect directly';

	/// en: 'No other machine can be used here yet.'
	String get jumpHostNoCandidates => 'No other machine can be used here yet.';

	/// en: 'Filled in from the link. Check it before saving.'
	String get linkPrefilled => 'Filled in from the link. Check it before saving.';

	/// en: 'That link is not a valid ssh:// address.'
	String get linkInvalid => 'That link is not a valid ssh:// address.';

	/// en: 'Test connection'
	String get testConnection => 'Test connection';

	/// en: 'Connecting… press to stop'
	String get testingConnection => 'Connecting… press to stop';

	/// en: 'It works - the server let you in.'
	String get testSucceeded => 'It works - the server let you in.';

	/// en: 'The server lets anyone in with just the username. Rare - mostly test machines.'
	String get noAuthHint => 'The server lets anyone in with just the username. Rare - mostly test machines.';

	/// en: 'The account's password on the server. The simplest way to start; it is stored encrypted on this device.'
	String get passwordHint => 'The account\'s password on the server. The simplest way to start; it is stored encrypted on this device.';

	/// en: 'A key pair: the private half stays on this device, the public half goes into ~/.ssh/authorized_keys on the server. Safer than a password, and nothing to type.'
	String get sshKeyHint => 'A key pair: the private half stays on this device, the public half goes into ~/.ssh/authorized_keys on the server. Safer than a password, and nothing to type.';

	/// en: 'Create a new key'
	String get createKey => 'Create a new key';

	/// en: 'Choose how to sign in to this machine.'
	String get chooseAuth => 'Choose how to sign in to this machine.';

	/// en: 'Termphin agent'
	String get agentTitle => 'Termphin agent';

	/// en: 'Sessions'
	String get sessionsSection => 'Sessions';

	/// en: 'Keeps sessions alive across disconnects'
	String get agentOn => 'Keeps sessions alive across disconnects';

	/// en: 'Plain shell, nothing installed'
	String get agentOff => 'Plain shell, nothing installed';

	/// en: 'Turned off for every machine in Settings'
	String get agentOffEverywhere => 'Turned off for every machine in Settings';
}

// Path: keys
class Translations$keys$en {
	Translations$keys$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'SSH keys'
	String get title => 'SSH keys';

	/// en: 'No SSH keys yet'
	String get emptyTitle => 'No SSH keys yet';

	/// en: 'Use + to generate or import a key.'
	String get emptySubtitle => 'Use + to generate or import a key.';

	/// en: 'Delete key?'
	String get deleteTitle => 'Delete key?';

	/// en: 'Delete "{name}"? This cannot be undone.'
	String deleteConfirm({required Object name}) => 'Delete "${name}"? This cannot be undone.';

	/// en: 'Copy public key'
	String get copyPublicKey => 'Copy public key';

	/// en: 'Copy key to server'
	String get copyToServer => 'Copy key to server';

	/// en: 'Adds the public half of "{name}" to ~/.ssh/authorized_keys, so the machine lets this key in. The private key stays with you.'
	String copyToServerAbout({required Object name}) => 'Adds the public half of "${name}" to ~/.ssh/authorized_keys, so the machine lets this key in. The private key stays with you.';

	/// en: 'Machine'
	String get copyToServerMachine => 'Machine';

	/// en: 'Choose a machine'
	String get copyToServerPickMachine => 'Choose a machine';

	/// en: 'Sign in for this copy with'
	String get copyToServerSignIn => 'Sign in for this copy with';

	/// en: 'Saved login'
	String get copyToServerOwn => 'Saved login';

	/// en: 'Password'
	String get copyToServerPassword => 'Password';

	/// en: 'Another key'
	String get copyToServerOtherKey => 'Another key';

	/// en: 'The way this machine signs in now.'
	String get copyToServerOwnNote => 'The way this machine signs in now.';

	/// en: 'Used once, for this copy. Nothing about the machine changes.'
	String get copyToServerOnceNote => 'Used once, for this copy. Nothing about the machine changes.';

	/// en: 'Passphrase of "{name}"'
	String copyToServerUnlock({required Object name}) => 'Passphrase of "${name}"';

	/// en: 'Copy key'
	String get copyToServerAction => 'Copy key';

	/// en: 'Copying…'
	String get copyToServerCopying => 'Copying…';

	/// en: 'Add a machine first.'
	String get copyToServerNoMachines => 'Add a machine first.';

	/// en: 'Key copied.'
	String get copyToServerAdded => 'Key copied.';

	/// en: 'The key was already there.'
	String get copyToServerPresent => 'The key was already there.';

	/// en: 'Signing in with it works.'
	String get copyToServerWorks => 'Signing in with it works.';

	/// en: 'The machine still did not let it in: it may not accept keys, or want a second step.'
	String get copyToServerRefused => 'The machine still did not let it in: it may not accept keys, or want a second step.';

	/// en: 'Signing in with it could not be checked.'
	String get copyToServerUnknown => 'Signing in with it could not be checked.';

	/// en: 'Copying a key to a Windows machine is not supported yet. Copy the public key and add it there yourself.'
	String get copyToServerWindows => 'Copying a key to a Windows machine is not supported yet. Copy the public key and add it there yourself.';

	/// en: 'This key has no readable public half.'
	String get copyToServerInvalid => 'This key has no readable public half.';

	/// en: 'The machine did not save the key.'
	String get copyToServerFailed => 'The machine did not save the key.';

	/// en: 'Key created'
	String get keyCreatedTitle => 'Key created';

	/// en: 'Add this public key to your server's ~/.ssh/authorized_keys:'
	String get keyCreatedInstructions => 'Add this public key to your server\'s ~/.ssh/authorized_keys:';

	/// en: 'Key name'
	String get keyNameLabel => 'Key name';

	/// en: 'e.g. my-laptop'
	String get keyNameHint => 'e.g. my-laptop';

	/// en: 'Private key (PEM)'
	String get privateKeyLabel => 'Private key (PEM)';

	/// en: '-----BEGIN OPENSSH PRIVATE KEY----- ...'
	String get privateKeyHint => '-----BEGIN OPENSSH PRIVATE KEY-----\n...';

	/// en: 'Key passphrase'
	String get keyPassphraseLabel => 'Key passphrase';

	/// en: 'This key is encrypted'
	String get keyPassphraseHint => 'This key is encrypted';

	/// en: 'Used only to read the key. Termphin does not store it - enter it again on the machine that uses this key.'
	String get keyPassphraseNote => 'Used only to read the key. Termphin does not store it - enter it again on the machine that uses this key.';

	/// en: 'Choose key file'
	String get selectPrivateKeyFile => 'Choose key file';

	/// en: 'Selected: {name}'
	String selectedFile({required Object name}) => 'Selected: ${name}';

	/// en: 'The key file is too large.'
	String get keyFileTooLarge => 'The key file is too large.';

	/// en: 'The selected file is empty.'
	String get keyFileEmpty => 'The selected file is empty.';

	/// en: 'Could not read key file: {error}'
	String keyFileReadFailed({required Object error}) => 'Could not read key file: ${error}';

	/// en: 'Key "{name}" imported.'
	String importSuccess({required Object name}) => 'Key "${name}" imported.';

	/// en: 'On this computer'
	String get localTitle => 'On this computer';

	/// en: 'Found in ~/.ssh and not in Termphin yet'
	String get localSubtitle => 'Found in ~/.ssh and not in Termphin yet';

	/// en: 'Import'
	String get localImport => 'Import';

	/// en: 'Import all'
	String get localImportAll => 'Import all';

	/// en: 'Protected by a passphrase'
	String get localEncrypted => 'Protected by a passphrase';

	/// en: 'Passphrase for {name}'
	String localPassphraseTitle({required Object name}) => 'Passphrase for ${name}';

	/// en: '(one) {{n} key imported.} (other) {{n} keys imported.}'
	String localImportedCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} key imported.',
		other: '${n} keys imported.',
	);

	/// en: 'Add SSH key'
	String get addKey => 'Add SSH key';

	/// en: 'Key "{name}" deleted.'
	String deleted({required Object name}) => 'Key "${name}" deleted.';

	/// en: 'Import failed: {error}'
	String importFailed({required Object error}) => 'Import failed: ${error}';

	/// en: 'That passphrase does not open this key.'
	String get importWrongPassphrase => 'That passphrase does not open this key.';

	/// en: 'This key is encrypted. Enter its passphrase to import it.'
	String get importPassphraseRequired => 'This key is encrypted. Enter its passphrase to import it.';

	/// en: 'Failed to generate key: {error}'
	String generateFailed({required Object error}) => 'Failed to generate key: ${error}';

	/// en: 'New key'
	String get newKeyTitle => 'New key';

	/// en: 'Edit key'
	String get editKeyTitle => 'Edit key';

	/// en: 'Key type'
	String get keyTypeLabel => 'Key type';

	/// en: 'Ed25519'
	String get keyTypeEd25519 => 'Ed25519';

	/// en: 'RSA 2048'
	String get keyTypeRsa2048 => 'RSA 2048';

	/// en: 'RSA 4096'
	String get keyTypeRsa4096 => 'RSA 4096';

	/// en: 'Import existing key'
	String get keyTypeImport => 'Import existing key';

	/// en: 'Fast and modern. The right choice unless a server demands otherwise.'
	String get keyTypeEd25519Subtitle => 'Fast and modern. The right choice unless a server demands otherwise.';

	/// en: 'Widely compatible with older servers.'
	String get keyTypeRsa2048Subtitle => 'Widely compatible with older servers.';

	/// en: 'Stronger RSA, slower to generate.'
	String get keyTypeRsa4096Subtitle => 'Stronger RSA, slower to generate.';

	/// en: 'Paste a private key or pick a file.'
	String get keyTypeImportSubtitle => 'Paste a private key or pick a file.';

	/// en: 'Generating key…'
	String get generating => 'Generating key…';

	/// en: 'Key is in use'
	String get inUseTitle => 'Key is in use';

	/// en: '(one) {1 machine uses this key and will stop connecting:} (other) {{count} machines use this key and will stop connecting:}'
	String inUseBody({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 machine uses this key and will stop connecting:',
		other: '${count} machines use this key and will stop connecting:',
	);

	/// en: 'Delete anyway'
	String get deleteAnyway => 'Delete anyway';
}

// Path: terminal
class Translations$terminal$en {
	Translations$terminal$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final Translations$terminal$control$en control = Translations$terminal$control$en.internal(_root);

	/// en: 'Pick a machine to connect to'
	String get selectDevice => 'Pick a machine to connect to';

	/// en: 'Hide suggestion'
	String get suggestionDismiss => 'Hide suggestion';

	/// en: 'pick'
	String get suggestionPick => 'pick';

	/// en: 'insert'
	String get suggestionInsert => 'insert';

	/// en: 'close'
	String get suggestionClose => 'close';

	/// en: 'New session'
	String get newSession => 'New session';

	/// en: 'Drop to upload to this server'
	String get dropToUpload => 'Drop to upload to this server';

	/// en: 'Folders are not uploaded by dropping. Use the file browser for them.'
	String get dropFoldersSkipped => 'Folders are not uploaded by dropping. Use the file browser for them.';

	/// en: 'Terminal'
	String get switchToTerminal => 'Terminal';

	/// en: 'SFTP browser'
	String get switchToSftp => 'SFTP browser';

	/// en: 'Terminal'
	String get modeTerminal => 'Terminal';

	/// en: 'Files'
	String get modeFiles => 'Files';

	/// en: 'Disconnect'
	String get disconnect => 'Disconnect';

	/// en: 'Failed to connect.'
	String get connectFailed => 'Failed to connect.';

	/// en: 'Paste'
	String get paste => 'Paste';

	/// en: 'Open in browser'
	String get openInBrowser => 'Open in browser';

	/// en: 'Scroll to bottom'
	String get scrollToBottom => 'Scroll to bottom';

	/// en: 'Search machines…'
	String get searchDevices => 'Search machines…';

	/// en: 'No machines found'
	String get noDevices => 'No machines found';

	/// en: 'Remote host copied to clipboard.'
	String get remoteCopied => 'Remote host copied to clipboard.';

	/// en: 'Mouse mode: tap keyboard icon to type.'
	String get mouseModeActive => 'Mouse mode: tap keyboard icon to type.';

	/// en: 'Split screen with…'
	String get splitWith => 'Split screen with…';

	/// en: 'Split screen with'
	String get splitWithTitle => 'Split screen with';

	/// en: 'New connection'
	String get newConnection => 'New connection';

	/// en: 'Move out of split'
	String get unsplit => 'Move out of split';

	/// en: 'Resize split'
	String get splitDivider => 'Resize split';

	/// en: 'Layouts'
	String get splitLayouts => 'Layouts';

	/// en: 'Columns'
	String get splitPresetColumns => 'Columns';

	/// en: 'Rows'
	String get splitPresetRows => 'Rows';

	/// en: 'Grid'
	String get splitPresetGrid => 'Grid';

	/// en: 'Main and stack'
	String get splitPresetMainAndStack => 'Main and stack';

	/// en: 'Not enough room to split this pane.'
	String get splitTooSmall => 'Not enough room to split this pane.';

	/// en: 'A group can hold at most {count} panes.'
	String splitLimitReached({required Object count}) => 'A group can hold at most ${count} panes.';

	/// en: 'Plain shell, without the agent: it ends when the connection drops'
	String get plainShellTab => 'Plain shell, without the agent: it ends when the connection drops';

	/// en: 'Enter password'
	String get passwordFill => 'Enter password';

	/// en: 'Not now'
	String get passwordDismiss => 'Not now';

	/// en: 'Type which password?'
	String get passwordPickTitle => 'Type which password?';

	/// en: 'Login password of {name}'
	String passwordLogin({required Object name}) => 'Login password of ${name}';

	/// en: 'This machine'
	String get passwordLinked => 'This machine';

	/// en: 'Add a password'
	String get passwordAdd => 'Add a password';
}

// Path: sftp
class Translations$sftp$en {
	Translations$sftp$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Delete?'
	String get deleteTitle => 'Delete?';

	/// en: 'Are you sure you want to delete {filename}?'
	String deleteConfirm({required Object filename}) => 'Are you sure you want to delete ${filename}?';

	/// en: 'The folder {filename} and everything in it will be deleted. This cannot be undone.'
	String deleteFolderConfirm({required Object filename}) => 'The folder ${filename} and everything in it will be deleted. This cannot be undone.';

	/// en: 'Delete {count} items?'
	String deleteSelectedTitle({required Object count}) => 'Delete ${count} items?';

	/// en: 'Are you sure you want to delete {count} selected items?'
	String deleteSelectedConfirm({required Object count}) => 'Are you sure you want to delete ${count} selected items?';

	/// en: 'The {count} selected items will be deleted, folders with everything in them. This cannot be undone.'
	String deleteSelectedFoldersConfirm({required Object count}) => 'The ${count} selected items will be deleted, folders with everything in them. This cannot be undone.';

	/// en: 'Open in editor'
	String get openInEditor => 'Open in editor';

	/// en: 'Download'
	String get download => 'Download';

	/// en: '{filename} saved'
	String downloadComplete({required Object filename}) => '${filename} saved';

	/// en: '{done} of {total}'
	String transferBytes({required Object done, required Object total}) => '${done} of ${total}';

	/// en: '{rate}/s'
	String transferRate({required Object rate}) => '${rate}/s';

	/// en: '{current} of {total}'
	String transferItemCount({required Object current, required Object total}) => '${current} of ${total}';

	/// en: 'Scanning folder… {count} items'
	String transferScanning({required Object count}) => 'Scanning folder… ${count} items';

	/// en: 'Download cancelled'
	String get downloadCancelled => 'Download cancelled';

	/// en: 'Upload cancelled'
	String get uploadCancelled => 'Upload cancelled';

	/// en: 'Preview'
	String get preview => 'Preview';

	/// en: 'File too large to preview ({size}). Use Download instead.'
	String fileTooLarge({required Object size}) => 'File too large to preview (${size}).\nUse Download instead.';

	/// en: 'File too large to open in the editor ({size}). Use Download instead.'
	String fileTooLargeToEdit({required Object size}) => 'File too large to open in the editor (${size}).\nUse Download instead.';

	/// en: 'Could not decode image'
	String get imageDecodeError => 'Could not decode image';

	/// en: 'New folder'
	String get newFolder => 'New folder';

	/// en: 'New file'
	String get newFile => 'New file';

	/// en: 'New folder'
	String get newFolderTitle => 'New folder';

	/// en: 'New file'
	String get newFileTitle => 'New file';

	/// en: 'Folder name'
	String get folderNameHint => 'Folder name';

	/// en: 'File name'
	String get fileNameHint => 'File name';

	/// en: 'Create'
	String get create => 'Create';

	/// en: 'Create failed: {error}'
	String createFailed({required Object error}) => 'Create failed: ${error}';

	/// en: 'Replace file?'
	String get overwriteTitle => 'Replace file?';

	/// en: '{filename} already exists on the server. Replace it?'
	String overwriteConfirm({required Object filename}) => '${filename} already exists on the server. Replace it?';

	/// en: 'Replace'
	String get overwrite => 'Replace';

	/// en: 'Sort by'
	String get sortBy => 'Sort by';

	/// en: 'Name'
	String get sortName => 'Name';

	/// en: 'Size'
	String get sortSize => 'Size';

	/// en: 'Date modified'
	String get sortModified => 'Date modified';

	/// en: 'Reverse order'
	String get sortDirection => 'Reverse order';

	/// en: '{count} selected'
	String selectedCount({required Object count}) => '${count} selected';

	/// en: 'Select all'
	String get selectAll => 'Select all';

	/// en: 'Copy path'
	String get copyPath => 'Copy path';

	/// en: 'Path copied'
	String get pathCopied => 'Path copied';

	/// en: 'Cancel'
	String get cancel => 'Cancel';

	/// en: '{current} of {total}'
	String imageCounter({required Object current, required Object total}) => '${current} of ${total}';

	late final Translations$sftp$errors$en errors = Translations$sftp$errors$en.internal(_root);

	/// en: 'Checking file…'
	String get checkingFile => 'Checking file…';

	/// en: 'Open as text anyway'
	String get openAsText => 'Open as text anyway';

	/// en: 'Could not delete {count} items. {error}'
	String deleteFailedCount({required Object count, required Object error}) => 'Could not delete ${count} items. ${error}';

	/// en: 'Saved: {name}'
	String savedToDownloads({required Object name}) => 'Saved: ${name}';

	/// en: 'Saved {count} files to {folder}'
	String savedFilesToDownloads({required Object count, required Object folder}) => 'Saved ${count} files to ${folder}';

	/// en: 'Open'
	String get openDownload => 'Open';

	/// en: 'Share'
	String get shareDownload => 'Share';

	/// en: 'No app on this device can open it.'
	String get noAppToOpen => 'No app on this device can open it.';

	/// en: 'Could not share it.'
	String get couldNotShare => 'Could not share it.';

	/// en: 'Downloads'
	String get downloadsFolder => 'Downloads';

	/// en: 'Copy to…'
	String get copyTo => 'Copy to…';

	/// en: 'Move to…'
	String get moveTo => 'Move to…';

	/// en: 'Copy {count} items to'
	String copyItemsTo({required Object count}) => 'Copy ${count} items to';

	/// en: 'Move {count} items to'
	String moveItemsTo({required Object count}) => 'Move ${count} items to';

	/// en: 'Copy {name} to'
	String copyNameTo({required Object name}) => 'Copy ${name} to';

	/// en: 'Move {name} to'
	String moveNameTo({required Object name}) => 'Move ${name} to';

	/// en: 'Copy here'
	String get copyHere => 'Copy here';

	/// en: 'Move here'
	String get moveHere => 'Move here';

	/// en: 'Recent'
	String get recentFolders => 'Recent';

	/// en: 'Edit path'
	String get editPath => 'Edit path';

	/// en: 'Already there'
	String get conflictTitle => 'Already there';

	/// en: '{name} already exists in {folder}.'
	String conflictOne({required Object name, required Object folder}) => '${name} already exists in ${folder}.';

	/// en: '{count} of {total} items already exist in {folder}.'
	String conflictMany({required Object count, required Object total, required Object folder}) => '${count} of ${total} items already exist in ${folder}.';

	/// en: 'Skip'
	String get conflictSkip => 'Skip';

	/// en: 'What is already there stays as it is.'
	String get conflictSkipHint => 'What is already there stays as it is.';

	/// en: 'Replace'
	String get conflictReplace => 'Replace';

	/// en: 'What is already there is lost.'
	String get conflictReplaceHint => 'What is already there is lost.';

	/// en: 'Keep both'
	String get conflictKeepBoth => 'Keep both';

	/// en: 'The new one gets a number in its name.'
	String get conflictKeepBothHint => 'The new one gets a number in its name.';

	/// en: 'Copied {name}'
	String copiedName({required Object name}) => 'Copied ${name}';

	/// en: 'Moved {name}'
	String movedName({required Object name}) => 'Moved ${name}';

	/// en: 'Copied {count} items'
	String copiedCount({required Object count}) => 'Copied ${count} items';

	/// en: 'Moved {count} items'
	String movedCount({required Object count}) => 'Moved ${count} items';

	/// en: '{count} skipped'
	String skippedCount({required Object count}) => '${count} skipped';

	/// en: 'Nothing changed - every item was skipped'
	String get nothingTransferred => 'Nothing changed - every item was skipped';

	/// en: 'Could not copy {count} items. {error}'
	String copyFailedCount({required Object count, required Object error}) => 'Could not copy ${count} items. ${error}';

	/// en: 'Could not move {count} items. {error}'
	String moveFailedCount({required Object count, required Object error}) => 'Could not move ${count} items. ${error}';

	/// en: 'Drop to upload to {folder}'
	String dropToUpload({required Object folder}) => 'Drop to upload to ${folder}';

	/// en: 'Show hidden files'
	String get showHidden => 'Show hidden files';

	/// en: 'Parent folder'
	String get parentFolder => 'Parent folder';

	/// en: 'Back'
	String get back => 'Back';

	/// en: 'Open'
	String get openItem => 'Open';

	/// en: 'Home'
	String get homeFolder => 'Home';

	/// en: 'Locations'
	String get locations => 'Locations';

	late final Translations$sftp$queue$en queue = Translations$sftp$queue$en.internal(_root);

	/// en: '{count} items'
	String dragItems({required Object count}) => '${count} items';

	/// en: 'Drop to copy into {folder}'
	String dropToCopyInto({required Object folder}) => 'Drop to copy into ${folder}';

	/// en: 'More'
	String get moreActions => 'More';

	/// en: 'Search'
	String get search => 'Search';

	/// en: 'Name contains'
	String get searchHint => 'Name contains';

	/// en: 'Search in subfolders'
	String get searchSubfolders => 'Search in subfolders';

	/// en: 'Searching in {folder}…'
	String searchingIn({required Object folder}) => 'Searching in ${folder}…';

	/// en: 'Nothing here matches "{query}"'
	String searchNothingHere({required Object query}) => 'Nothing here matches "${query}"';

	/// en: 'Nothing in {folder} matches "{query}"'
	String searchNothing({required Object folder, required Object query}) => 'Nothing in ${folder} matches "${query}"';

	/// en: '{count} found'
	String searchCount({required Object count}) => '${count} found';

	/// en: 'Showing the first {count}'
	String searchMore({required Object count}) => 'Showing the first ${count}';

	/// en: 'Close search'
	String get closeSearch => 'Close search';

	/// en: 'Show in folder'
	String get showInFolder => 'Show in folder';

	/// en: 'This folder is empty'
	String get emptyFolder => 'This folder is empty';

	/// en: 'Add to favorites'
	String get addFavorite => 'Add to favorites';

	/// en: 'Remove from favorites'
	String get removeFavorite => 'Remove from favorites';

	/// en: 'Open terminal here'
	String get openTerminalHere => 'Open terminal here';

	/// en: 'A program is already running in this terminal, so the folder was not opened there.'
	String get terminalBusy => 'A program is already running in this terminal, so the folder was not opened there.';

	/// en: 'This folder has characters in its name that a terminal cannot take.'
	String get terminalFolderName => 'This folder has characters in its name that a terminal cannot take.';

	/// en: 'Details'
	String get details => 'Details';

	/// en: 'Extract'
	String get extractHere => 'Extract';

	/// en: 'Extracted to {folder}'
	String extractedTo({required Object folder}) => 'Extracted to ${folder}';

	/// en: 'Compress…'
	String get compress => 'Compress…';

	/// en: 'Compress'
	String get compressTitle => 'Compress';

	/// en: 'Archive name'
	String get compressName => 'Archive name';

	/// en: 'Keeps owners and permissions. Opens on Linux and Mac without extra tools.'
	String get compressHintTar => 'Keeps owners and permissions. Opens on Linux and Mac without extra tools.';

	/// en: 'Opens on every computer.'
	String get compressHintZip => 'Opens on every computer.';

	/// en: 'Created {name}'
	String compressedTo({required Object name}) => 'Created ${name}';

	/// en: 'Upload files'
	String get uploadFiles => 'Upload files';

	/// en: 'Upload folder'
	String get uploadFolder => 'Upload folder';

	/// en: 'Upload photos'
	String get uploadPhotos => 'Upload photos';

	/// en: 'Could not read this folder.'
	String get uploadFolderFailed => 'Could not read this folder.';

	/// en: 'Folders are merged. Files with the same name are replaced.'
	String get conflictMergeHint => 'Folders are merged. Files with the same name are replaced.';

	/// en: 'Show the end'
	String get showEnd => 'Show the end';

	/// en: 'The link {filename} will be deleted. What it points to stays.'
	String deleteLinkConfirm({required Object filename}) => 'The link ${filename} will be deleted. What it points to stays.';

	/// en: 'This machine'
	String get thisMachine => 'This machine';

	/// en: 'Copied to {name}'
	String copiedToMachine({required Object name}) => 'Copied to ${name}';

	/// en: 'Stop the transfers?'
	String get closeTransfersTitle => 'Stop the transfers?';

	/// en: 'A transfer is still running in this tab. Closing it stops the transfer.'
	String get closeTransfersOne => 'A transfer is still running in this tab. Closing it stops the transfer.';

	/// en: '{count} transfers are not finished in this tab. Closing it stops them.'
	String closeTransfersMany({required Object count}) => '${count} transfers are not finished in this tab. Closing it stops them.';

	/// en: 'Close and stop'
	String get closeTransfersConfirm => 'Close and stop';

	late final Translations$sftp$properties$en properties = Translations$sftp$properties$en.internal(_root);
}

// Path: editor
class Translations$editor$en {
	Translations$editor$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Unsaved changes'
	String get unsavedTitle => 'Unsaved changes';

	/// en: 'Discard changes?'
	String get discardConfirm => 'Discard changes?';

	/// en: 'File saved successfully'
	String get savedSuccess => 'File saved successfully';

	/// en: 'Error: {error}'
	String error({required Object error}) => 'Error: ${error}';

	/// en: 'File changed on server'
	String get modifiedRemotelyTitle => 'File changed on server';

	/// en: 'This file was modified on the server since it was opened. Saving now will overwrite those changes.'
	String get modifiedRemotelyBody => 'This file was modified on the server since it was opened. Saving now will overwrite those changes.';

	/// en: 'Save anyway'
	String get saveAnyway => 'Save anyway';

	/// en: 'This file is not UTF-8 text. It is read-only here, because saving would damage it.'
	String get notUtf8 => 'This file is not UTF-8 text. It is read-only here, because saving would damage it.';

	/// en: 'Find'
	String get find => 'Find';

	/// en: 'Find'
	String get findHint => 'Find';

	/// en: 'Replace'
	String get replace => 'Replace';

	/// en: 'Replace with'
	String get replaceHint => 'Replace with';

	/// en: 'All'
	String get replaceAll => 'All';

	/// en: '{current}/{total}'
	String matchCount({required Object current, required Object total}) => '${current}/${total}';

	/// en: 'None'
	String get noMatches => 'None';

	/// en: 'Match case'
	String get matchCase => 'Match case';

	/// en: 'Regular expression'
	String get regex => 'Regular expression';

	/// en: 'Previous match'
	String get previousMatch => 'Previous match';

	/// en: 'Next match'
	String get nextMatch => 'Next match';

	/// en: 'Close'
	String get closeFind => 'Close';

	/// en: 'More'
	String get more => 'More';

	/// en: 'Go to line'
	String get goToLine => 'Go to line';

	/// en: '1 - {last}'
	String goToLineHint({required Object last}) => '1 - ${last}';

	/// en: 'Go'
	String get go => 'Go';

	/// en: 'Wrap lines'
	String get wordWrap => 'Wrap lines';

	/// en: 'Show preview'
	String get showPreview => 'Show preview';

	/// en: 'Edit'
	String get showSource => 'Edit';

	late final Translations$editor$keys$en keys = Translations$editor$keys$en.internal(_root);
	late final Translations$editor$root$en root = Translations$editor$root$en.internal(_root);
}

// Path: tail
class Translations$tail$en {
	Translations$tail$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Last {shown} of {total}'
	String shown({required Object shown, required Object total}) => 'Last ${shown} of ${total}';

	/// en: '{total}, all of it'
	String whole({required Object total}) => '${total}, all of it';

	/// en: 'Load earlier'
	String get earlier => 'Load earlier';

	/// en: 'Follow new lines'
	String get follow => 'Follow new lines';

	/// en: 'Stop following'
	String get stopFollowing => 'Stop following';

	/// en: 'This file is empty'
	String get empty => 'This file is empty';
}

// Path: usage
class Translations$usage$en {
	Translations$usage$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Disk usage'
	String get title => 'Disk usage';

	/// en: '{size} free'
	String free({required Object size}) => '${size} free';

	/// en: '{used} of {total} used'
	String used({required Object used, required Object total}) => '${used} of ${total} used';

	/// en: 'This server does not say how full its disk is.'
	String get unknownDisk => 'This server does not say how full its disk is.';
}

// Path: document
class Translations$document$en {
	Translations$document$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'This file is {size}'
	String large({required Object size}) => 'This file is ${size}';

	/// en: 'It has to come over whole before it can be shown.'
	String get largeHint => 'It has to come over whole before it can be shown.';

	/// en: 'Load it'
	String get load => 'Load it';

	/// en: 'Loading'
	String get loading => 'Loading';

	/// en: 'Opened in another app'
	String get openedOutside => 'Opened in another app';

	/// en: 'Open again'
	String get openAgain => 'Open again';

	/// en: 'No app on this computer opens this file.'
	String get noApp => 'No app on this computer opens this file.';

	/// en: 'This PDF is locked with a password.'
	String get locked => 'This PDF is locked with a password.';

	/// en: 'This PDF cannot be read.'
	String get damaged => 'This PDF cannot be read.';

	/// en: 'This file cannot be played here. Download it and open it in another app.'
	String get cannotPlay => 'This file cannot be played here. Download it and open it in another app.';

	/// en: '{page} of {pages}'
	String page({required Object page, required Object pages}) => '${page} of ${pages}';
}

// Path: settings
class Translations$settings$en {
	Translations$settings$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Settings'
	String get title => 'Settings';

	/// en: 'Machines and sessions'
	String get groupMachines => 'Machines and sessions';

	/// en: 'App'
	String get groupApp => 'App';

	/// en: 'Support'
	String get groupSupport => 'Support';

	/// en: 'Theme'
	String get themeMode => 'Theme';

	/// en: 'System'
	String get themeModeSystem => 'System';

	/// en: 'Light'
	String get themeModeLight => 'Light';

	/// en: 'Dark'
	String get themeModeDark => 'Dark';

	/// en: 'Terminal'
	String get terminal => 'Terminal';

	/// en: 'Terminal appearance'
	String get terminalAppearance => 'Terminal appearance';

	/// en: 'Colors, font, cursor and scrollback'
	String get terminalNavSubtitle => 'Colors, font, cursor and scrollback';

	/// en: 'Style'
	String get terminalStyle => 'Style';

	/// en: 'Behavior'
	String get terminalBehavior => 'Behavior';

	/// en: 'Color scheme'
	String get colorScheme => 'Color scheme';

	/// en: 'Font'
	String get font => 'Font';

	/// en: 'Font size'
	String get fontSize => 'Font size';

	/// en: 'Line height'
	String get lineHeight => 'Line height';

	/// en: 'Side padding'
	String get sidePadding => 'Side padding';

	/// en: 'Cursor'
	String get cursor => 'Cursor';

	/// en: 'Block'
	String get cursorBlock => 'Block';

	/// en: 'Underline'
	String get cursorUnderline => 'Underline';

	/// en: 'Bar'
	String get cursorBar => 'Bar';

	/// en: 'Blink'
	String get cursorBlink => 'Blink';

	/// en: 'Predictive echo'
	String get predictiveEcho => 'Predictive echo';

	/// en: 'Show typing instantly on slow connections'
	String get predictiveEchoSubtitle => 'Show typing instantly on slow connections';

	/// en: 'Scrollback'
	String get scrollback => 'Scrollback';

	/// en: '{n} lines'
	String scrollbackLines({required Object n}) => '${n} lines';

	/// en: 'How far back a session keeps its output. Fewer lines are lighter on a slow device. Applies to sessions opened or reconnected from now on.'
	String get scrollbackSubtitle => 'How far back a session keeps its output. Fewer lines are lighter on a slow device. Applies to sessions opened or reconnected from now on.';

	/// en: 'Commands, agents and servers'
	String get notificationsRowSubtitle => 'Commands, agents and servers';

	late final Translations$settings$notificationsDemo$en notificationsDemo = Translations$settings$notificationsDemo$en.internal(_root);

	/// en: 'Commands and agents'
	String get commandNotifications => 'Commands and agents';

	/// en: 'When one finishes or needs you'
	String get commandNotificationsSubtitle => 'When one finishes or needs you';

	/// en: 'Notifications are turned off for Termphin, so none of these reach you.'
	String get notificationsBlocked => 'Notifications are turned off for Termphin, so none of these reach you.';

	/// en: 'Allow notifications'
	String get notificationsBlockedAction => 'Allow notifications';

	/// en: 'On iPhone, iOS pauses Termphin a moment after you switch away, so these notifications come only while it is open. To hear from your servers in the background, turn on “Notify me anywhere”.'
	String get iosNotificationsNote => 'On iPhone, iOS pauses Termphin a moment after you switch away, so these notifications come only while it is open. To hear from your servers in the background, turn on “Notify me anywhere”.';

	/// en: 'Quote the last line'
	String get noticeLines => 'Quote the last line';

	/// en: 'Shows what the command printed last'
	String get noticeLinesSubtitle => 'Shows what the command printed last';

	/// en: 'Search settings'
	String get searchHint => 'Search settings';

	/// en: 'Nothing in Settings matches “{query}”'
	String searchEmpty({required Object query}) => 'Nothing in Settings matches “${query}”';

	late final Translations$settings$searchKeywords$en searchKeywords = Translations$settings$searchKeywords$en.internal(_root);

	/// en: 'Look, key toolbar, dock and tabs'
	String get terminalRowSubtitle => 'Look, key toolbar, dock and tabs';

	/// en: 'Look, tabs, split screen and keyboard shortcuts'
	String get terminalRowSubtitleDesktop => 'Look, tabs, split screen and keyboard shortcuts';

	/// en: 'Files'
	String get filesRow => 'Files';

	/// en: 'Transfers'
	String get filesTransfers => 'Transfers';

	/// en: 'Browser and editor'
	String get filesBrowser => 'Browser and editor';

	/// en: 'Downloads and the text editor'
	String get filesRowSubtitle => 'Downloads and the text editor';

	/// en: 'Agent, background, permissions'
	String get connectionRowSubtitle => 'Agent, background, permissions';

	/// en: 'The Termphin agent and what it runs on your servers'
	String get connectionRowSubtitleDesktop => 'The Termphin agent and what it runs on your servers';

	/// en: 'Privacy & security'
	String get privacySecurity => 'Privacy & security';

	/// en: 'PIN lock, known hosts, analytics'
	String get privacySecurityRowSubtitle => 'PIN lock, known hosts, analytics';

	/// en: 'Help & feedback'
	String get helpFeedback => 'Help & feedback';

	/// en: 'Manual, feedback, bug reports'
	String get helpFeedbackRowSubtitle => 'Manual, feedback, bug reports';

	/// en: 'About Termphin'
	String get aboutTermphin => 'About Termphin';

	/// en: 'Release notes, licenses and legal'
	String get aboutRowSubtitle => 'Release notes, licenses and legal';

	/// en: 'While Termphin is open'
	String get openAppNotices => 'While Termphin is open';

	/// en: 'From sessions you are not looking at'
	String get openAppNoticesSubtitle => 'From sessions you are not looking at';

	/// en: 'In Termphin'
	String get openAppNoticeInApp => 'In Termphin';

	/// en: 'As system'
	String get openAppNoticeSystem => 'As system';

	/// en: 'Fast upload'
	String get fastUpload => 'Fast upload';

	/// en: 'Uploads land in the server's temporary directory'
	String get fastUploadNavSubtitleTmp => 'Uploads land in the server\'s temporary directory';

	/// en: 'Uploads land in the shell's current directory'
	String get fastUploadNavSubtitleCurrentDir => 'Uploads land in the shell\'s current directory';

	/// en: 'Asks where to put each upload'
	String get fastUploadNavSubtitleAsk => 'Asks where to put each upload';

	/// en: 'New'
	String get newBadge => 'New';

	/// en: 'Upload destination'
	String get uploadDestination => 'Upload destination';

	/// en: 'Temporary directory (scratch folder)'
	String get uploadDestinationTmp => 'Temporary directory (scratch folder)';

	/// en: 'Shell's current directory'
	String get uploadDestinationCurrentDir => 'Shell\'s current directory';

	/// en: 'Ask every time'
	String get uploadDestinationAsk => 'Ask every time';

	/// en: 'Where the shell is, with the agent'
	String get uploadDestinationCurrentDirHint => 'Where the shell is, with the agent';

	/// en: 'Pick a folder for every upload'
	String get uploadDestinationAskHint => 'Pick a folder for every upload';

	/// en: 'Timestamped names, nothing overwritten'
	String get uploadDestinationTmpHint => 'Timestamped names, nothing overwritten';

	/// en: 'Paste the path straight away'
	String get uploadAutoPaste => 'Paste the path straight away';

	/// en: 'Type the path at the cursor when done'
	String get uploadAutoPasteSubtitle => 'Type the path at the cursor when done';

	/// en: 'Connection'
	String get connection => 'Connection';

	/// en: 'Permissions'
	String get permissions => 'Permissions';

	/// en: 'Termphin agent'
	String get remoteAgentToggle => 'Termphin agent';

	/// en: 'Keeps sessions alive across disconnects'
	String get remoteAgentToggleSubtitle => 'Keeps sessions alive across disconnects';

	/// en: 'How the Termphin agent works'
	String get remoteAgentHowItWorks => 'How the Termphin agent works';

	/// en: 'Sessions in the background'
	String get backgroundSuspended => 'Sessions in the background';

	/// en: 'The agent keeps your shell running'
	String get backgroundSuspendedSubtitle => 'The agent keeps your shell running';

	/// en: 'Termphin agent'
	String get agentSheetTitle => 'Termphin agent';

	/// en: 'A small helper Termphin uploads to your servers over SSH, and runs locally for This computer on desktop. It keeps your shell running, notifies you when commands or AI agents need you, and shares live session status.'
	String get agentSheetIntro => 'A small helper Termphin uploads to your servers over SSH, and runs locally for This computer on desktop. It keeps your shell running, notifies you when commands or AI agents need you, and shares live session status.';

	/// en: 'Runs on Linux and macOS (x86_64 and arm64) and on Windows (x86_64).'
	String get agentSheetPointPlatforms => 'Runs on Linux and macOS (x86_64 and arm64) and on Windows (x86_64).';

	/// en: 'Keeps each session's shell alive across disconnects and between devices. After a short drop you get only what you missed; after a longer one, the screen as it is now.'
	String get agentSheetPointKeepsAlive => 'Keeps each session\'s shell alive across disconnects and between devices. After a short drop you get only what you missed; after a longer one, the screen as it is now.';

	/// en: 'Without it a session ends when the connection drops. You also do without opening it on another device, restoring sessions after a reboot, alerts from long commands and AI agents, live status, uploads to the current folder, copying the current path and the regular keyboard for AI agents. The terminal, files, port forwarding and snippets work the same.'
	String get agentSheetPointWithout => 'Without it a session ends when the connection drops. You also do without opening it on another device, restoring sessions after a reboot, alerts from long commands and AI agents, live status, uploads to the current folder, copying the current path and the regular keyboard for AI agents. The terminal, files, port forwarding and snippets work the same.';

	/// en: 'Opens no listening network port. Sessions run over a user-only socket or pipe reached through SSH. Outbound HTTPS (via curl) is used only if you enable Pro notifications or live status.'
	String get agentSheetPointNoNetwork => 'Opens no listening network port. Sessions run over a user-only socket or pipe reached through SSH. Outbound HTTPS (via curl) is used only if you enable Pro notifications or live status.';

	/// en: 'Runs as your user - no root and nothing installed system-wide. Adds a user crontab entry only when live status is on, and Claude Code / Codex hooks (~/.claude/settings.json, ~/.codex/config.toml) only when push notifications are on; turning them off removes both.'
	String get agentSheetPointNoRoot => 'Runs as your user - no root and nothing installed system-wide. Adds a user crontab entry only when live status is on, and Claude Code / Codex hooks (~/.claude/settings.json, ~/.codex/config.toml) only when push notifications are on; turning them off removes both.';

	/// en: 'The binary sits in ~/.local/lib/termphin (%LOCALAPPDATA%\\termphin\\bin on Windows), sessions and scrollback in ~/.cache/termphin/sessions (%LOCALAPPDATA%\\termphin\\sessions on Windows), and optional notification/presence configs in ~/.config/termphin. Ending a session deletes its folder.'
	String get agentSheetPointFiles => 'The binary sits in ~/.local/lib/termphin (%LOCALAPPDATA%\\termphin\\bin on Windows), sessions and scrollback in ~/.cache/termphin/sessions (%LOCALAPPDATA%\\termphin\\sessions on Windows), and optional notification/presence configs in ~/.config/termphin. Ending a session deletes its folder.';

	/// en: 'Keeps up to 10,000 rows of scrollback and recent output in memory for instant resume, saving snapshots to disk so history survives a reboot. With notifications on, it watches command completion and reads recent Claude Code or Codex transcripts locally; presence reports are AES-256-GCM encrypted with your key.'
	String get agentSheetPointMemory => 'Keeps up to 10,000 rows of scrollback and recent output in memory for instant resume, saving snapshots to disk so history survives a reboot. With notifications on, it watches command completion and reads recent Claude Code or Codex transcripts locally; presence reports are AES-256-GCM encrypted with your key.';

	/// en: 'Termphin checks the helper's SHA-256 checksum before uploading it, and checks the copy already on your server the same way. Idle sessions upgrade to new versions in place without restarting your shell.'
	String get agentSheetPointVerified => 'Termphin checks the helper\'s SHA-256 checksum before uploading it, and checks the copy already on your server the same way. Idle sessions upgrade to new versions in place without restarting your shell.';

	/// en: 'It's open source (MIT): about 13,000 lines of Rust using vt100 (screen state), aes-gcm (encrypted presence), and serde_json (status and hooks), plus OS bindings (libc / windows-sys), so you can inspect everything it does.'
	String get agentSheetOpenSource => 'It\'s open source (MIT): about 13,000 lines of Rust using vt100 (screen state), aes-gcm (encrypted presence), and serde_json (status and hooks), plus OS bindings (libc / windows-sys), so you can inspect everything it does.';

	/// en: 'View the source on GitHub'
	String get agentSheetRepoButton => 'View the source on GitHub';

	/// en: 'Could not open the link.'
	String get agentSheetLinkFailed => 'Could not open the link.';

	/// en: 'App lock'
	String get appLock => 'App lock';

	/// en: 'Passwords and servers'
	String get passwordsAndServers => 'Passwords and servers';

	/// en: 'PIN lock'
	String get pinLock => 'PIN lock';

	/// en: 'Asked on launch and when you return'
	String get pinLockSubtitle => 'Asked on launch and when you return';

	/// en: 'Asked on launch, when you bring a hidden window back, and after 5 minutes in other apps'
	String get pinLockSubtitleDesktop => 'Asked on launch, when you bring a hidden window back, and after 5 minutes in other apps';

	/// en: 'Ask again'
	String get lockAfter => 'Ask again';

	/// en: 'Right away'
	String get lockAfterImmediately => 'Right away';

	/// en: 'After 30 seconds'
	String get lockAfter30s => 'After 30 seconds';

	/// en: 'After 1 minute'
	String get lockAfter1m => 'After 1 minute';

	/// en: 'After 5 minutes'
	String get lockAfter5m => 'After 5 minutes';

	/// en: 'Biometric unlock'
	String get biometricUnlock => 'Biometric unlock';

	/// en: 'Use fingerprint or face as alternative'
	String get biometricSubtitle => 'Use fingerprint or face as alternative';

	/// en: 'Unlock with the computer's own sign-in, a fingerprint or face, instead of the PIN'
	String get biometricSubtitleDesktop => 'Unlock with the computer\'s own sign-in, a fingerprint or face, instead of the PIN';

	/// en: 'Not available on this device'
	String get biometricUnavailable => 'Not available on this device';

	/// en: 'Enable PIN lock first'
	String get enablePinFirst => 'Enable PIN lock first';

	/// en: 'Change PIN'
	String get changePin => 'Change PIN';

	/// en: 'Machines, SSH keys and settings'
	String get exportImportSubtitle => 'Machines, SSH keys and settings';

	/// en: 'Rename, recolor and reorder'
	String get groupsSubtitle => 'Rename, recolor and reorder';

	/// en: 'Share usage analytics'
	String get analyticsToggle => 'Share usage analytics';

	/// en: 'Anonymous usage and crash reports'
	String get analyticsToggleSubtitle => 'Anonymous usage and crash reports';

	/// en: 'On screen'
	String get terminalControls => 'On screen';

	/// en: 'Key toolbar'
	String get keyToolbar => 'Key toolbar';

	/// en: 'Esc, Tab, Ctrl and arrows'
	String get keyToolbarSubtitle => 'Esc, Tab, Ctrl and arrows';

	/// en: 'Toolbar layout'
	String get toolbarLayout => 'Toolbar layout';

	/// en: 'Action dock'
	String get actionDock => 'Action dock';

	/// en: 'Floating button with quick actions'
	String get actionDockSwitchSubtitle => 'Floating button with quick actions';

	/// en: 'Tabs at the bottom'
	String get tabsAtBottom => 'Tabs at the bottom';

	/// en: 'Within reach of your thumb'
	String get tabsAtBottomSubtitle => 'Within reach of your thumb';

	/// en: 'Autocomplete'
	String get commandSuggestions => 'Autocomplete';

	/// en: 'Commands and paths as you type'
	String get commandSuggestionsSubtitle => 'Commands and paths as you type';

	/// en: 'Regular keyboard for AI agents'
	String get agentKeyboard => 'Regular keyboard for AI agents';

	/// en: 'Suggestions, corrections, swiping'
	String get agentKeyboardSubtitle => 'Suggestions, corrections, swiping';

	/// en: 'Manual keyboard in TUIs'
	String get mouseKeyboardGuard => 'Manual keyboard in TUIs';

	/// en: 'Opens from the tab bar, not on taps'
	String get mouseKeyboardGuardSubtitle => 'Opens from the tab bar, not on taps';

	/// en: 'How it works'
	String get howItWorks => 'How it works';

	/// en: 'Dock actions'
	String get actionDockLayout => 'Dock actions';

	/// en: 'Drag to move, − to hide, + to restore'
	String get actionDockSubtitle => 'Drag to move, − to hide, + to restore';

	/// en: 'Dock'
	String get actionDockPreview => 'Dock';

	/// en: 'Hidden'
	String get actionDockHiddenLabel => 'Hidden';

	/// en: 'Every tile is hidden. Tap + below or drag one here.'
	String get actionDockAllHidden => 'Every tile is hidden. Tap + below or drag one here.';

	/// en: 'Nothing hidden - drag a tile here to hide it.'
	String get actionDockNoneHidden => 'Nothing hidden - drag a tile here to hide it.';

	/// en: 'Hide {name}'
	String actionDockHide({required Object name}) => 'Hide ${name}';

	/// en: 'Add {name} to the dock'
	String actionDockShow({required Object name}) => 'Add ${name} to the dock';

	/// en: 'Reset dock'
	String get actionDockReset => 'Reset dock';

	/// en: 'Reset the dock?'
	String get actionDockResetTitle => 'Reset the dock?';

	/// en: 'The default actions come back, in the default order.'
	String get actionDockResetMessage => 'The default actions come back, in the default order.';

	/// en: 'Dock reset'
	String get actionDockResetDone => 'Dock reset';

	/// en: 'Disable lock?'
	String get disableLockTitle => 'Disable lock?';

	/// en: 'PIN and biometric lock will be removed.'
	String get disableLockContent => 'PIN and biometric lock will be removed.';

	/// en: 'Layout {number}'
	String layoutLabel({required Object number}) => 'Layout ${number}';

	/// en: 'Columns'
	String get toolbarColumns => 'Columns';

	/// en: 'Rows'
	String get toolbarRows => 'Rows';

	/// en: 'Pages'
	String get toolbarPages => 'Pages';

	/// en: 'Button height'
	String get toolbarButtonHeight => 'Button height';

	/// en: 'New key'
	String get toolbarAddCustom => 'New key';

	/// en: 'Remove key'
	String get toolbarSlotRemove => 'Remove key';

	/// en: 'No free slot - remove a key first.'
	String get toolbarNoFreeSlot => 'No free slot - remove a key first.';

	/// en: 'Tap a slot, then a key to fill it'
	String get toolbarTapToPlace => 'Tap a slot, then a key to fill it';

	/// en: 'Tap a key below to fill this slot'
	String get toolbarSlotSelected => 'Tap a key below to fill this slot';

	/// en: 'Smaller grid'
	String get toolbarResizeTitle => 'Smaller grid';

	/// en: '{count} keys do not fit the new grid and will be taken off the toolbar.'
	String toolbarResizeMessage({required Object count}) => '${count} keys do not fit the new grid and will be taken off the toolbar.';

	/// en: 'Shrink anyway'
	String get toolbarResizeConfirm => 'Shrink anyway';

	/// en: 'Anonymize'
	String get anonymize => 'Anonymize';

	/// en: 'Hides hosts and usernames'
	String get anonymizeSubtitle => 'Hides hosts and usernames';

	/// en: 'Download folder'
	String get downloadFolder => 'Download folder';

	/// en: 'System Downloads folder'
	String get downloadFolderDefault => 'System Downloads folder';

	/// en: 'Use system Downloads'
	String get downloadFolderReset => 'Use system Downloads';

	/// en: 'That folder is no longer available. Pick it again or fall back to Downloads.'
	String get downloadFolderUnavailable => 'That folder is no longer available. Pick it again or fall back to Downloads.';

	/// en: 'Privacy'
	String get privacy => 'Privacy';

	/// en: 'Text editor'
	String get textEditor => 'Text editor';

	/// en: '{font}, {size} pt'
	String textEditorSubtitle({required Object font, required Object size}) => '${font}, ${size} pt';

	/// en: 'Style'
	String get editorStyle => 'Style';

	/// en: 'Pinch in the editor to resize text'
	String get editorPinchHint => 'Pinch in the editor to resize text';

	/// en: 'Line numbers'
	String get editorLineNumbers => 'Line numbers';

	/// en: 'Wrap long lines'
	String get editorWordWrap => 'Wrap long lines';

	/// en: 'Off, a long line scrolls sideways instead.'
	String get editorWordWrapSubtitle => 'Off, a long line scrolls sideways instead.';

	/// en: 'Unrestricted battery use'
	String get batteryUnrestricted => 'Unrestricted battery use';

	/// en: 'Keeps background sessions alive'
	String get batteryUnrestrictedSubtitle => 'Keeps background sessions alive';

	/// en: 'System permission'
	String get notificationsPermission => 'System permission';

	/// en: 'Sound, banners and the lock screen'
	String get notificationsPermissionSubtitle => 'Sound, banners and the lock screen';

	/// en: 'Local network access'
	String get localNetworkPermission => 'Local network access';

	/// en: 'To reach machines on your network'
	String get localNetworkPermissionSubtitle => 'To reach machines on your network';

	/// en: 'Feedback'
	String get feedback => 'Feedback';

	/// en: 'Join us on Reddit'
	String get reddit => 'Join us on Reddit';

	/// en: 'News and ideas on r/termphin'
	String get redditSubtitle => 'News and ideas on r/termphin';

	/// en: 'Send feedback'
	String get sendFeedback => 'Send feedback';

	/// en: 'Ideas and requests, by email'
	String get sendFeedbackSubtitle => 'Ideas and requests, by email';

	/// en: 'Report a bug'
	String get reportBug => 'Report a bug';

	/// en: 'Something broke? Email us'
	String get reportBugSubtitle => 'Something broke? Email us';

	/// en: 'Issue tracker'
	String get issueTracker => 'Issue tracker';

	/// en: 'Open source'
	String get openSource => 'Open source';

	/// en: 'Star on GitHub'
	String get starOnGitHub => 'Star on GitHub';

	/// en: 'Helps others find Termphin'
	String get starOnGitHubSubtitle => 'Helps others find Termphin';

	/// en: 'Contribute'
	String get contribute => 'Contribute';

	/// en: 'License'
	String get sourceLicense => 'License';

	/// en: 'GPL-3.0'
	String get sourceLicenseName => 'GPL-3.0';

	/// en: 'Legal'
	String get legal => 'Legal';

	/// en: 'Manual'
	String get manual => 'Manual';

	/// en: 'How to use Termphin'
	String get manualSubtitle => 'How to use Termphin';

	/// en: 'Error reports'
	String get errorReports => 'Error reports';

	/// en: 'To send with a bug report'
	String get errorReportsSubtitle => 'To send with a bug report';

	/// en: 'Could not open your mail app.'
	String get feedbackEmailFailed => 'Could not open your mail app.';

	/// en: 'Release notes'
	String get releaseNotes => 'Release notes';

	/// en: 'Rate Termphin'
	String get rateApp => 'Rate Termphin';

	/// en: 'Could not open Google Play.'
	String get rateAppFailed => 'Could not open Google Play.';

	/// en: 'Could not open the App Store.'
	String get rateAppFailedIos => 'Could not open the App Store.';

	/// en: 'Could not open the Microsoft Store.'
	String get rateAppFailedWindows => 'Could not open the Microsoft Store.';

	/// en: 'Files app (On My iPhone / Termphin)'
	String get downloadFolderIos => 'Files app (On My iPhone / Termphin)';

	/// en: 'Open source licenses'
	String get licenses => 'Open source licenses';

	/// en: 'Privacy policy'
	String get privacyPolicy => 'Privacy policy';

	/// en: 'Terms of service'
	String get terms => 'Terms of service';

	/// en: 'Could not open your browser.'
	String get legalLinkFailed => 'Could not open your browser.';

	/// en: 'Known hosts'
	String get knownHosts => 'Known hosts';

	/// en: 'Ask before using a saved password'
	String get passwordConfirm => 'Ask before using a saved password';

	/// en: 'PIN or fingerprint, for 5 minutes'
	String get passwordConfirmSubtitle => 'PIN or fingerprint, for 5 minutes';

	/// en: 'Host keys this device trusts'
	String get knownHostsSubtitle => 'Host keys this device trusts';

	/// en: 'No host keys pinned'
	String get knownHostsEmpty => 'No host keys pinned';

	/// en: 'A server's key is pinned here the first time you accept it while connecting.'
	String get knownHostsEmptyBody => 'A server\'s key is pinned here the first time you accept it while connecting.';

	/// en: 'Pinned {date}'
	String knownHostsAddedAt({required Object date}) => 'Pinned ${date}';

	/// en: 'Forget'
	String get knownHostsForget => 'Forget';

	/// en: 'Forget this host key?'
	String get knownHostsForgetTitle => 'Forget this host key?';

	/// en: 'The next connection to {host} will ask you to accept its key again.'
	String knownHostsForgetBody({required Object host}) => 'The next connection to ${host} will ask you to accept its key again.';

	/// en: 'Host key forgotten.'
	String get knownHostsForgotten => 'Host key forgotten.';

	/// en: 'Toolbar layouts'
	String get toolbarProfiles => 'Toolbar layouts';

	/// en: 'Default'
	String get toolbarProfileDefault => 'Default';

	/// en: 'In use'
	String get toolbarProfileActive => 'In use';

	/// en: 'New layout'
	String get toolbarProfileNew => 'New layout';

	/// en: 'Layout {number}'
	String toolbarProfileNewName({required Object number}) => 'Layout ${number}';

	/// en: 'Rename layout'
	String get toolbarProfileRenameTitle => 'Rename layout';

	/// en: 'Layout name'
	String get toolbarProfileNameLabel => 'Layout name';

	/// en: 'Delete this layout?'
	String get toolbarProfileDeleteTitle => 'Delete this layout?';

	/// en: '“{name}” and the keys arranged in it are gone.'
	String toolbarProfileDeleteConfirm({required Object name}) => '“${name}” and the keys arranged in it are gone.';

	/// en: 'This is the only layout left - the toolbar needs one.'
	String get toolbarProfileDeleteLast => 'This is the only layout left - the toolbar needs one.';

	/// en: '(one) {{n} page} (other) {{n} pages}'
	String toolbarPageCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} page',
		other: '${n} pages',
	);

	/// en: '{count} keys · {columns}x{rows}, {pages}'
	String toolbarProfileSummary({required Object count, required Object columns, required Object rows, required Object pages}) => '${count} keys · ${columns}x${rows}, ${pages}';

	/// en: 'Grid size'
	String get toolbarGridSize => 'Grid size';

	/// en: 'Reset layout'
	String get toolbarReset => 'Reset layout';

	/// en: 'Reset this layout?'
	String get toolbarResetTitle => 'Reset this layout?';

	/// en: 'Every slot goes back to the default arrangement.'
	String get toolbarResetMessage => 'Every slot goes back to the default arrangement.';

	/// en: 'Layout reset'
	String get toolbarResetDone => 'Layout reset';

	/// en: '“{name}” removed'
	String toolbarKeyRemoved({required Object name}) => '“${name}” removed';

	/// en: 'Tap another slot to move it'
	String get toolbarKeyHeld => 'Tap another slot to move it';

	/// en: 'Tab width'
	String get editorTabWidth => 'Tab width';

	/// en: 'Show hidden files'
	String get sftpShowHidden => 'Show hidden files';

	/// en: 'Names like .ssh and .bashrc'
	String get sftpShowHiddenSubtitle => 'Names like .ssh and .bashrc';

	/// en: 'Follow the terminal'
	String get sftpFollowTerminal => 'Follow the terminal';

	/// en: 'Opens in the shell's current folder'
	String get sftpFollowTerminalSubtitle => 'Opens in the shell\'s current folder';

	/// en: 'Typing'
	String get terminalTyping => 'Typing';

	/// en: 'Window'
	String get terminalWindow => 'Window';

	/// en: 'No system keyring'
	String get noKeyringTitle => 'No system keyring';

	/// en: 'Saved passwords and keys are encrypted with a key kept in a file only your user can read. Start a Secret Service keyring, such as GNOME Keyring or KeePassXC, and Termphin moves the key into it on the next launch.'
	String get noKeyringSubtitle => 'Saved passwords and keys are encrypted with a key kept in a file only your user can read. Start a Secret Service keyring, such as GNOME Keyring or KeePassXC, and Termphin moves the key into it on the next launch.';

	/// en: 'Keep running in the tray'
	String get closeToTray => 'Keep running in the tray';

	/// en: 'Closing the window leaves your sessions connected'
	String get closeToTraySubtitle => 'Closing the window leaves your sessions connected';

	/// en: 'This desktop has no tray to keep Termphin in'
	String get closeToTrayUnavailable => 'This desktop has no tray to keep Termphin in';

	/// en: 'Show This computer'
	String get showThisComputer => 'Show This computer';

	/// en: 'Pin local terminal sessions at the top of your machines list'
	String get showThisComputerSubtitle => 'Pin local terminal sessions at the top of your machines list';

	/// en: 'Notifications'
	String get notificationsSection => 'Notifications';

	/// en: 'With Termphin closed'
	String get notificationsClosed => 'With Termphin closed';

	/// en: 'Notify me anywhere'
	String get notifyWhenClosed => 'Notify me anywhere';

	/// en: 'See Pro'
	String get seePro => 'See Pro';

	/// en: 'Even with Termphin closed, through Termphin’s relay'
	String get notifyWhenClosedSubtitle => 'Even with Termphin closed, through Termphin’s relay';

	/// en: 'Even with Termphin closed. On iPhone, the only way to hear from your servers in the background'
	String get notifyWhenClosedSubtitleIos => 'Even with Termphin closed. On iPhone, the only way to hear from your servers in the background';

	/// en: 'Notifications on your phone'
	String get notifyOnPhone => 'Notifications on your phone';

	/// en: 'Servers you use here notify your phone, even with Termphin closed. Turn it on in Termphin on your phone.'
	String get notifyOnPhoneSubtitle => 'Servers you use here notify your phone, even with Termphin closed. Turn it on in Termphin on your phone.';

	/// en: 'Notifications are turned off for Termphin in the system settings.'
	String get notifyDenied => 'Notifications are turned off for Termphin in the system settings.';

	/// en: 'That did not work. Try again.'
	String get notifyFailed => 'That did not work. Try again.';

	/// en: 'Paused because Pro has ended. Your servers keep their keys; renew Pro and notifications come back.'
	String get notifyPaused => 'Paused because Pro has ended. Your servers keep their keys; renew Pro and notifications come back.';
}

// Path: exportScreen
class Translations$exportScreen$en {
	Translations$exportScreen$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Export & import'
	String get title => 'Export & import';

	/// en: 'Choose what to include in the backup file.'
	String get exportInstructions => 'Choose what to include in the backup file.';

	/// en: 'Save backup'
	String get saveDialogTitle => 'Save backup';

	/// en: 'Machines'
	String get includeSshProfiles => 'Machines';

	/// en: 'Host, port, username, auth method'
	String get includeSshProfilesSubtitle => 'Host, port, username, auth method';

	/// en: 'Include passwords'
	String get includePasswords => 'Include passwords';

	/// en: 'Machines' login passwords and your saved passwords'
	String get includePasswordsSubtitle => 'Machines\' login passwords and your saved passwords';

	/// en: 'Include inline private keys'
	String get includeInlineKeys => 'Include inline private keys';

	/// en: 'Private keys pasted directly into machines'
	String get includeInlineKeysSubtitle => 'Private keys pasted directly into machines';

	/// en: 'SSH keys'
	String get includeSshKeys => 'SSH keys';

	/// en: 'All keys from the key manager (incl. private)'
	String get includeSshKeysSubtitle => 'All keys from the key manager (incl. private)';

	/// en: 'Snippets'
	String get includeSnippets => 'Snippets';

	/// en: 'Saved commands, their tags and defaults'
	String get includeSnippetsSubtitle => 'Saved commands, their tags and defaults';

	/// en: 'Known hosts'
	String get includeKnownHosts => 'Known hosts';

	/// en: 'Pinned server host keys'
	String get includeKnownHostsSubtitle => 'Pinned server host keys';

	/// en: 'Terminal settings'
	String get includeTerminalSettings => 'Terminal settings';

	/// en: 'Color scheme, font size, cursor style'
	String get includeTerminalSettingsSubtitle => 'Color scheme, font size, cursor style';

	/// en: 'App preferences'
	String get includeAppPreferences => 'App preferences';

	/// en: 'Toolbar, action dock, theme and view options'
	String get includeAppPreferencesSubtitle => 'Toolbar, action dock, theme and view options';

	/// en: 'The backup will contain passwords and private keys. Protect it with a passphrase, or keep the file secure and delete it after use.'
	String get sensitiveWarning => 'The backup will contain passwords and private keys. Protect it with a passphrase, or keep the file secure and delete it after use.';

	/// en: 'Protect with a passphrase'
	String get encryptTitle => 'Protect with a passphrase';

	/// en: 'Encrypts the file. Without the passphrase it cannot be restored - there is no recovery.'
	String get encryptSubtitle => 'Encrypts the file. Without the passphrase it cannot be restored - there is no recovery.';

	/// en: 'Passphrase'
	String get passphraseLabel => 'Passphrase';

	/// en: 'Repeat passphrase'
	String get passphraseConfirmLabel => 'Repeat passphrase';

	/// en: 'At least 8 characters.'
	String get passphraseTooShort => 'At least 8 characters.';

	/// en: 'The two passphrases do not match.'
	String get passphraseMismatch => 'The two passphrases do not match.';

	/// en: 'Export backup'
	String get exportButton => 'Export backup';

	/// en: 'Exporting…'
	String get exporting => 'Exporting…';

	/// en: 'Backup saved'
	String get exportSuccess => 'Backup saved';

	/// en: 'Pick at least one section to export.'
	String get exportNothingSelected => 'Pick at least one section to export.';

	/// en: 'Export secrets unprotected?'
	String get confirmPlaintextTitle => 'Export secrets unprotected?';

	/// en: 'This file will hold passwords and private keys in plain text. Anything that can read the file can use them.'
	String get confirmPlaintextBody => 'This file will hold passwords and private keys in plain text. Anything that can read the file can use them.';

	/// en: 'Export anyway'
	String get confirmPlaintextContinue => 'Export anyway';

	/// en: 'Last backup {date}'
	String lastBackup({required Object date}) => 'Last backup ${date}';

	/// en: 'No backup taken from this device yet.'
	String get lastBackupNever => 'No backup taken from this device yet.';

	/// en: 'About to write: {summary}'
	String estimatedContents({required Object summary}) => 'About to write: ${summary}';

	/// en: 'Restore from a backup file. You choose what comes across and what happens to entries already on this device.'
	String get importInstructions => 'Restore from a backup file. You choose what comes across and what happens to entries already on this device.';

	/// en: 'Select backup file'
	String get selectFile => 'Select backup file';

	/// en: 'Reading file…'
	String get reading => 'Reading file…';

	/// en: 'Importing…'
	String get importing => 'Importing…';

	/// en: 'Exported {date}'
	String exportedAt({required Object date}) => 'Exported ${date}';

	/// en: 'What to import'
	String get whatToImport => 'What to import';

	/// en: 'Machines'
	String get sectionProfiles => 'Machines';

	/// en: 'SSH keys'
	String get sectionSshKeys => 'SSH keys';

	/// en: 'Snippets'
	String get sectionSnippets => 'Snippets';

	/// en: 'Known hosts'
	String get sectionKnownHosts => 'Known hosts';

	/// en: 'Choose individually'
	String get showItems => 'Choose individually';

	/// en: 'Hide entries'
	String get hideItems => 'Hide entries';

	/// en: 'All'
	String get selectAll => 'All';

	/// en: 'None'
	String get selectNone => 'None';

	/// en: 'Already here'
	String get alreadyHere => 'Already here';

	/// en: 'Entries already on this device'
	String get conflictsTitle => 'Entries already on this device';

	/// en: 'Keep mine'
	String get conflictsSkip => 'Keep mine';

	/// en: 'Leave the local entry alone and skip the one in the file.'
	String get conflictsSkipSubtitle => 'Leave the local entry alone and skip the one in the file.';

	/// en: 'Overwrite'
	String get conflictsReplace => 'Overwrite';

	/// en: 'Replace the local entry with the one in the file.'
	String get conflictsReplaceSubtitle => 'Replace the local entry with the one in the file.';

	/// en: '(one) {{n} entry in this file is already on the device.} (other) {{n} entries in this file are already on the device.}'
	String conflictSummary({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} entry in this file is already on the device.',
		other: '${n} entries in this file are already on the device.',
	);

	/// en: 'This backup carries passwords and private keys. They will be stored on this device.'
	String get importSecretsWarning => 'This backup carries passwords and private keys. They will be stored on this device.';

	/// en: '(one) {{n} machine} (other) {{n} machines}'
	String profileCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} machine',
		other: '${n} machines',
	);

	/// en: '(one) {{n} SSH key} (other) {{n} SSH keys}'
	String keyCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} SSH key',
		other: '${n} SSH keys',
	);

	/// en: '(one) {{n} snippet} (other) {{n} snippets}'
	String snippetCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} snippet',
		other: '${n} snippets',
	);

	/// en: '(one) {{n} known host} (other) {{n} known hosts}'
	String knownHostCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} known host',
		other: '${n} known hosts',
	);

	/// en: 'This backup is encrypted'
	String get passphrasePromptTitle => 'This backup is encrypted';

	/// en: 'Enter the passphrase it was exported with.'
	String get passphrasePromptBody => 'Enter the passphrase it was exported with.';

	/// en: 'Wrong passphrase.'
	String get passphraseWrong => 'Wrong passphrase.';

	/// en: 'Unlock'
	String get unlock => 'Unlock';

	/// en: 'That file is not a Termphin backup.'
	String get invalidFile => 'That file is not a Termphin backup.';

	/// en: 'This backup was written by a newer version of Termphin. Update the app and try again.'
	String get unsupportedVersion => 'This backup was written by a newer version of Termphin. Update the app and try again.';

	/// en: 'This backup holds nothing to import.'
	String get emptyBackup => 'This backup holds nothing to import.';

	/// en: 'Imported {added}, replaced {replaced}, skipped {skipped}'
	String importSuccess({required Object added, required Object replaced, required Object skipped}) => 'Imported ${added}, replaced ${replaced}, skipped ${skipped}';

	/// en: 'Nothing changed - everything in the file was already here.'
	String get importNothingChanged => 'Nothing changed - everything in the file was already here.';

	/// en: 'Machines left without their SSH key: {names}'
	String importMissingKeys({required Object names}) => 'Machines left without their SSH key: ${names}';

	/// en: 'Machines left without their jump host: {names}'
	String importMissingJumpHosts({required Object names}) => 'Machines left without their jump host: ${names}';

	/// en: 'Export'
	String get exportSection => 'Export';

	/// en: 'Import'
	String get importSection => 'Import';

	/// en: 'Write a backup file of your machines, keys and settings.'
	String get hubExportSubtitle => 'Write a backup file of your machines, keys and settings.';

	/// en: 'Restore from a backup file you exported earlier.'
	String get hubImportSubtitle => 'Restore from a backup file you exported earlier.';

	/// en: 'Keep your devices in sync'
	String get syncTitle => 'Keep your devices in sync';

	/// en: 'Automatic and end-to-end encrypted, no files to move.'
	String get syncSubtitle => 'Automatic and end-to-end encrypted, no files to move.';

	/// en: 'Choose another file'
	String get chooseAnotherFile => 'Choose another file';

	/// en: 'Pick a backup file to see what is in it.'
	String get noFileChosen => 'Pick a backup file to see what is in it.';

	/// en: 'Export failed: {error}'
	String exportFailed({required Object error}) => 'Export failed: ${error}';

	/// en: 'Import failed: {error}'
	String importFailed({required Object error}) => 'Import failed: ${error}';
}

// Path: connection
class Translations$connection$en {
	Translations$connection$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Connecting…'
	String get connecting => 'Connecting…';

	/// en: 'Allow local network'
	String get allowLocalNetwork => 'Allow local network';

	/// en: 'Open settings'
	String get openLocalNetworkSettings => 'Open settings';

	/// en: 'Disconnected'
	String get disconnected => 'Disconnected';

	/// en: 'Reconnecting, attempt {attempt}…'
	String reconnecting({required Object attempt}) => 'Reconnecting, attempt ${attempt}…';

	/// en: 'Retrying in {seconds}s…'
	String reconnectingIn({required Object seconds}) => 'Retrying in ${seconds}s…';

	/// en: 'Waiting for a network…'
	String get waitingForNetwork => 'Waiting for a network…';

	/// en: 'Restoring history…'
	String get restoringHistory => 'Restoring history…';

	/// en: 'No connection log yet'
	String get logEmpty => 'No connection log yet';

	/// en: 'Connection log'
	String get viewLog => 'Connection log';

	late final Translations$connection$quality$en quality = Translations$connection$quality$en.internal(_root);
	late final Translations$connection$errors$en errors = Translations$connection$errors$en.internal(_root);
}

// Path: connectionLog
class Translations$connectionLog$en {
	Translations$connectionLog$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Trying {host}:{port}'
	String trying({required Object host, required Object port}) => 'Trying ${host}:${port}';

	/// en: 'Connecting through {name}'
	String connectingThrough({required Object name}) => 'Connecting through ${name}';

	/// en: 'Reached {name}'
	String reached({required Object name}) => 'Reached ${name}';

	/// en: 'Connecting to {host}:{port}'
	String connectingTo({required Object host, required Object port}) => 'Connecting to ${host}:${port}';

	/// en: 'Authentication successful'
	String get authSuccessful => 'Authentication successful';

	/// en: 'Checking Termphin agent'
	String get checkingAgent => 'Checking Termphin agent';

	/// en: 'Termphin agent unavailable: {error}'
	String agentUnavailable({required Object error}) => 'Termphin agent unavailable: ${error}';

	/// en: 'Opening terminal session'
	String get openingSession => 'Opening terminal session';

	/// en: 'Terminal session ready'
	String get sessionReady => 'Terminal session ready';

	/// en: 'Connection lost'
	String get connectionLost => 'Connection lost';

	/// en: 'Password for {target}'
	String passwordFor({required Object target}) => 'Password for ${target}';
}

// Path: groups
class Translations$groups$en {
	Translations$groups$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Groups'
	String get title => 'Groups';

	/// en: 'General'
	String get general => 'General';

	/// en: 'New group'
	String get newGroup => 'New group';

	/// en: 'Edit group'
	String get editGroup => 'Edit group';

	/// en: 'Group name'
	String get groupName => 'Group name';

	/// en: 'e.g. Production'
	String get groupNameHint => 'e.g. Production';

	/// en: 'Group'
	String get groupTitle => 'Group';

	/// en: 'All'
	String get allGroups => 'All';

	/// en: 'Color'
	String get colorLabel => 'Color';

	/// en: 'Manage groups'
	String get manageGroups => 'Manage groups';

	/// en: 'Default'
	String get defaultBadge => 'Default';

	/// en: 'General is the fallback group. It cannot be renamed.'
	String get defaultNameLocked => 'General is the fallback group. It cannot be renamed.';

	/// en: 'Delete group?'
	String get deleteTitle => 'Delete group?';

	/// en: 'Are you sure you want to delete "{name}"? Machines, keys, tunnels, and snippets in this group will be moved to General.'
	String deleteConfirm({required Object name}) => 'Are you sure you want to delete "${name}"? Machines, keys, tunnels, and snippets in this group will be moved to General.';

	/// en: '(one) {{count} machine} (other) {{count} machines}'
	String countMachines({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} machine',
		other: '${count} machines',
	);

	/// en: '(one) {{count} key} (other) {{count} keys}'
	String countKeys({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} key',
		other: '${count} keys',
	);

	/// en: '(one) {{count} tunnel} (other) {{count} tunnels}'
	String countTunnels({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} tunnel',
		other: '${count} tunnels',
	);

	/// en: '(one) {{count} snippet} (other) {{count} snippets}'
	String countSnippets({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} snippet',
		other: '${count} snippets',
	);

	/// en: 'Empty'
	String get groupEmpty => 'Empty';

	/// en: 'A group with this name already exists.'
	String get alreadyExists => 'A group with this name already exists.';

	/// en: 'No color'
	String get noColor => 'No color';

	/// en: 'Other groups'
	String get otherGroups => 'Other groups';

	/// en: 'Hold a group and drag it to change the order.'
	String get reorderHint => 'Hold a group and drag it to change the order.';
}

// Path: tunnels
class Translations$tunnels$en {
	Translations$tunnels$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Tunnels'
	String get title => 'Tunnels';

	/// en: 'New tunnel'
	String get newTitle => 'New tunnel';

	/// en: 'Edit tunnel'
	String get editTitle => 'Edit tunnel';

	/// en: 'Manage tunnels'
	String get manage => 'Manage tunnels';

	/// en: 'Add tunnel'
	String get add => 'Add tunnel';

	/// en: 'No tunnels yet'
	String get emptyTitle => 'No tunnels yet';

	/// en: 'Open a dashboard or a database that runs on your server, without opening a terminal.'
	String get emptySubtitle => 'Open a dashboard or a database that runs on your server, without opening a terminal.';

	/// en: 'No tunnels on this machine yet'
	String get machineEmpty => 'No tunnels on this machine yet';

	/// en: 'server:{port} → {target}'
	String serverRoute({required Object port, required Object target}) => 'server:${port} → ${target}';

	/// en: 'Open'
	String get open => 'Open';

	/// en: '(one) {{count} tunnel on} (other) {{count} tunnels on}'
	String on({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} tunnel on',
		other: '${count} tunnels on',
	);

	/// en: 'Connecting…'
	String get starting => 'Connecting…';

	/// en: 'Reconnecting…'
	String get reconnecting => 'Reconnecting…';

	/// en: 'Try again'
	String get tryAgain => 'Try again';

	/// en: 'Sign in'
	String get signIn => 'Sign in';

	/// en: 'The machine asks you to sign in again.'
	String get needsSignIn => 'The machine asks you to sign in again.';

	/// en: 'Its machine was deleted.'
	String get machineGone => 'Its machine was deleted.';

	/// en: 'Choose a machine'
	String get chooseMachine => 'Choose a machine';

	/// en: 'Use a port from 1 to 65535.'
	String get portInvalid => 'Use a port from 1 to 65535.';

	/// en: 'Port {port} is already used by the tunnel {name}.'
	String portTaken({required Object port, required Object name}) => 'Port ${port} is already used by the tunnel ${name}.';

	/// en: 'Port {port} is already used by another tunnel.'
	String portTakenByAnother({required Object port}) => 'Port ${port} is already used by another tunnel.';

	/// en: 'Port {port} is already used by another program on this device.'
	String portInUse({required Object port}) => 'Port ${port} is already used by another program on this device.';

	/// en: 'This device does not let Termphin open port {port}. Use one above 1023.'
	String portNotAllowed({required Object port}) => 'This device does not let Termphin open port ${port}. Use one above 1023.';

	/// en: 'The server did not open port {port}. It may be in use, or the server does not allow it.'
	String serverRefused({required Object port}) => 'The server did not open port ${port}. It may be in use, or the server does not allow it.';

	/// en: 'The server does not allow this tunnel.'
	String get notAllowed => 'The server does not allow this tunnel.';

	/// en: 'Nothing answers at {target} on the server.'
	String nothingAnswers({required Object target}) => 'Nothing answers at ${target} on the server.';

	/// en: 'Nothing answers at {target} on this device.'
	String nothingAnswersHere({required Object target}) => 'Nothing answers at ${target} on this device.';

	/// en: 'Machine'
	String get machine => 'Machine';

	/// en: 'Add a machine first.'
	String get noMachines => 'Add a machine first.';

	/// en: 'Direction'
	String get direction => 'Direction';

	/// en: 'From the server to here'
	String get fromServer => 'From the server to here';

	/// en: 'Use something that runs on the server'
	String get fromServerHint => 'Use something that runs on the server';

	/// en: 'From here to the server'
	String get toServer => 'From here to the server';

	/// en: 'Let the server reach something on this device'
	String get toServerHint => 'Let the server reach something on this device';

	/// en: 'Service on the server'
	String get serviceOnServer => 'Service on the server';

	/// en: 'Service on this device'
	String get serviceHere => 'Service on this device';

	/// en: 'Port on this device'
	String get portHere => 'Port on this device';

	/// en: 'Port on the server'
	String get portOnServer => 'Port on the server';

	/// en: 'Options'
	String get options => 'Options';

	/// en: 'Web page'
	String get webPage => 'Web page';

	/// en: 'Opens inside Termphin'
	String get webPageHintApp => 'Opens inside Termphin';

	/// en: 'Opens in your browser'
	String get webPageHintBrowser => 'Opens in your browser';

	/// en: 'HTTPS'
	String get https => 'HTTPS';

	/// en: 'For pages that ask for it, such as Proxmox'
	String get httpsHint => 'For pages that ask for it, such as Proxmox';

	/// en: 'Start with the machine'
	String get startWithMachine => 'Start with the machine';

	/// en: 'Turns on when you connect to {machine}'
	String startWithMachineHint({required Object machine}) => 'Turns on when you connect to ${machine}';

	/// en: 'Turns on when you connect to it'
	String get startWithMachineHintAny => 'Turns on when you connect to it';

	/// en: 'Temporary'
	String get temporary => 'Temporary';

	/// en: 'Until the session closes'
	String get untilClosed => 'Until the session closes';

	/// en: 'Keep after the session'
	String get keep => 'Keep after the session';

	/// en: 'Saved with your other tunnels'
	String get keepHint => 'Saved with your other tunnels';

	/// en: '{name} saved in Tunnels.'
	String kept({required Object name}) => '${name} saved in Tunnels.';

	/// en: 'Turn on'
	String get turnOn => 'Turn on';

	/// en: 'iOS pauses Termphin soon after you leave it, and the tunnel with it. A web page can be opened inside Termphin instead.'
	String get suspendNote => 'iOS pauses Termphin soon after you leave it, and the tunnel with it. A web page can be opened inside Termphin instead.';

	/// en: 'Delete tunnel?'
	String get deleteTitle => 'Delete tunnel?';

	/// en: 'Are you sure you want to delete "{name}"?'
	String deleteConfirm({required Object name}) => 'Are you sure you want to delete "${name}"?';

	/// en: '{name} deleted.'
	String deleted({required Object name}) => '${name} deleted.';

	/// en: '{address} on {machine}'
	String pageAddress({required Object address, required Object machine}) => '${address} on ${machine}';

	/// en: 'Reload'
	String get reload => 'Reload';

	/// en: 'Open in browser'
	String get openInBrowser => 'Open in browser';

	/// en: 'The page did not load'
	String get pageFailed => 'The page did not load';

	/// en: 'Nothing answered at {address}.'
	String pageFailedBody({required Object address}) => 'Nothing answered at ${address}.';

	/// en: 'The tunnel is off.'
	String get pageOffBody => 'The tunnel is off.';

	/// en: 'Open this page?'
	String get certificateTitle => 'Open this page?';

	/// en: 'This device does not know the certificate of {address}. That is normal for a service that made its own, such as Proxmox. Open it only if you trust the service.'
	String certificateBody({required Object address}) => 'This device does not know the certificate of ${address}. That is normal for a service that made its own, such as Proxmox. Open it only if you trust the service.';

	/// en: 'Open page'
	String get certificateOpen => 'Open page';

	/// en: 'Sign in to {address}'
	String pageSignIn({required Object address}) => 'Sign in to ${address}';

	/// en: 'Username'
	String get pageUser => 'Username';

	/// en: 'Password'
	String get pagePassword => 'Password';
}

// Path: notifications
class Translations$notifications$en {
	Translations$notifications$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Open'
	String get openSession => 'Open';

	/// en: 'Download finished'
	String get transferDoneTitle => 'Download finished';

	/// en: '{name} saved'
	String transferDoneOne({required Object name}) => '${name} saved';

	/// en: '{count} files saved to {folder}'
	String transferDoneMany({required Object count, required Object folder}) => '${count} files saved to ${folder}';

	/// en: 'Download failed'
	String get transferFailedTitle => 'Download failed';

	/// en: '{name} did not finish.'
	String transferFailedBody({required Object name}) => '${name} did not finish.';

	/// en: 'Session disconnected'
	String get sessionDroppedTitle => 'Session disconnected';

	/// en: '{name} lost its connection.'
	String sessionDroppedBody({required Object name}) => '${name} lost its connection.';

	/// en: 'Session alerts'
	String get sessionChannelName => 'Session alerts';

	/// en: 'When a session loses its connection and cannot get it back.'
	String get sessionChannelDescription => 'When a session loses its connection and cannot get it back.';

	/// en: 'From the terminal'
	String get terminalChannelName => 'From the terminal';

	/// en: 'What programs in your sessions ask to announce, such as a finished build or an agent waiting for you.'
	String get terminalChannelDescription => 'What programs in your sessions ask to announce, such as a finished build or an agent waiting for you.';

	/// en: 'Download progress'
	String get downloadProgressChannelName => 'Download progress';

	/// en: 'Shown while a file is being downloaded.'
	String get downloadProgressChannelDescription => 'Shown while a file is being downloaded.';

	/// en: 'Download complete'
	String get downloadCompleteChannelName => 'Download complete';

	/// en: 'Shown when a download has finished.'
	String get downloadCompleteChannelDescription => 'Shown when a download has finished.';

	/// en: 'Saved'
	String get downloadSaved => 'Saved';

	/// en: 'Downloading…'
	String get transferDownloading => 'Downloading…';

	/// en: 'Downloading · {percent}%'
	String transferDownloadingPercent({required Object percent}) => 'Downloading · ${percent}%';

	/// en: 'Downloading ({current}/{total})…'
	String transferDownloadingItem({required Object current, required Object total}) => 'Downloading (${current}/${total})…';

	/// en: 'Downloading ({current}/{total}) · {percent}%'
	String transferDownloadingItemPercent({required Object current, required Object total, required Object percent}) => 'Downloading (${current}/${total}) · ${percent}%';

	/// en: 'Uploading…'
	String get transferUploading => 'Uploading…';

	/// en: 'Uploading · {percent}%'
	String transferUploadingPercent({required Object percent}) => 'Uploading · ${percent}%';

	/// en: 'Uploading ({current}/{total})…'
	String transferUploadingItem({required Object current, required Object total}) => 'Uploading (${current}/${total})…';

	/// en: 'Uploading ({current}/{total}) · {percent}%'
	String transferUploadingItemPercent({required Object current, required Object total, required Object percent}) => 'Uploading (${current}/${total}) · ${percent}%';

	/// en: 'Upload finished'
	String get uploadDoneTitle => 'Upload finished';

	/// en: '{name} uploaded'
	String uploadDoneOne({required Object name}) => '${name} uploaded';

	/// en: '{count} files uploaded to {folder}'
	String uploadDoneMany({required Object count, required Object folder}) => '${count} files uploaded to ${folder}';

	/// en: 'Upload failed'
	String get uploadFailedTitle => 'Upload failed';

	/// en: 'Uploaded'
	String get uploadSaved => 'Uploaded';
}

// Path: linkPreview
class Translations$linkPreview$en {
	Translations$linkPreview$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Loading preview…'
	String get loading => 'Loading preview…';

	/// en: 'Copy link'
	String get copyLink => 'Copy link';

	/// en: 'No preview available'
	String get noPreview => 'No preview available';
}

// Path: session
class Translations$session$en {
	Translations$session$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Online'
	String get serverOnline => 'Online';

	/// en: 'Checking live status…'
	String get checkingStatus => 'Checking live status…';

	/// en: 'Open on {devices}'
	String openOnDevices({required Object devices}) => 'Open on ${devices}';

	/// en: 'Open elsewhere'
	String get openElsewhere => 'Open elsewhere';

	/// en: '{name} ended. Now showing {next}.'
	String endedNowShowing({required Object name, required Object next}) => '${name} ended. Now showing ${next}.';

	/// en: 'Phone'
	String get deviceKindPhone => 'Phone';

	/// en: 'Tablet'
	String get deviceKindTablet => 'Tablet';

	/// en: 'Computer'
	String get deviceKindDesktop => 'Computer';

	/// en: '+{count}'
	String moreDevices({required Object count}) => '+${count}';

	/// en: 'Working'
	String get activityWorking => 'Working';

	/// en: 'Waiting for you'
	String get activityWaiting => 'Waiting for you';

	/// en: 'Running'
	String get activityRunning => 'Running';

	/// en: '{command} · {state}'
	String activityLine({required Object command, required Object state}) => '${command} · ${state}';

	/// en: '{name} needs your permission'
	String programNeedsPermission({required Object name}) => '${name} needs your permission';

	/// en: '{name} has a question'
	String programHasQuestion({required Object name}) => '${name} has a question';

	/// en: '{name} needs you to sign in'
	String programNeedsSignIn({required Object name}) => '${name} needs you to sign in';

	/// en: '{name} needs you'
	String programNeedsYou({required Object name}) => '${name} needs you';

	/// en: '{name} is working'
	String programWorking({required Object name}) => '${name} is working';

	/// en: '{name} is done'
	String programDone({required Object name}) => '${name} is done';

	/// en: '{name} stopped with an error'
	String programFailed({required Object name}) => '${name} stopped with an error';

	/// en: '(one) {{name} is waiting on a task} (other) {{name} is waiting on {n} tasks}'
	String programWaitsFor({required num n, required Object name}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${name} is waiting on a task',
		other: '${name} is waiting on ${n} tasks',
	);

	/// en: '(one) {{name} left a task running} (other) {{name} left {n} tasks running}'
	String programLeftRunning({required num n, required Object name}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${name} left a task running',
		other: '${name} left ${n} tasks running',
	);

	/// en: 'The program'
	String get programFallback => 'The program';

	/// en: 'Restores when opened'
	String get restoresWhenOpened => 'Restores when opened';

	/// en: 'Restore all ({count})'
	String restoreAll({required Object count}) => 'Restore all (${count})';

	/// en: '(one) {Restored {n} session. It keeps running on the server until you open it.} (other) {Restored {n} sessions. They keep running on the server until you open them.}'
	String restoredSessions({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Restored ${n} session. It keeps running on the server until you open it.',
		other: 'Restored ${n} sessions. They keep running on the server until you open them.',
	);

	/// en: 'Nothing left to restore - the sessions are already running.'
	String get nothingToRestore => 'Nothing left to restore - the sessions are already running.';

	/// en: 'Couldn't restore the sessions on {host}: {error}'
	String restoreFailed({required Object host, required Object error}) => 'Couldn\'t restore the sessions on ${host}: ${error}';

	/// en: 'The Termphin helper on {host} can't restore sessions yet. Open them one by one, or update Termphin.'
	String restoreNeedsNewerHelper({required Object host}) => 'The Termphin helper on ${host} can\'t restore sessions yet. Open them one by one, or update Termphin.';

	/// en: 'Session'
	String get untitled => 'Session';

	/// en: 'The remote shell was restarted - reattached in the same directory, previous shell state is gone.'
	String get rebootRestored => 'The remote shell was restarted - reattached in the same directory, previous shell state is gone.';

	/// en: 'Session detached'
	String get offlineTitle => 'Session detached';

	/// en: 'The session is still running on the server. Re-attach to pick up where you left off.'
	String get offlineBody => 'The session is still running on the server. Re-attach to pick up where you left off.';

	/// en: 'Re-attach'
	String get attach => 'Re-attach';

	/// en: 'This session is running locally on another computer. Add that computer as an SSH machine to connect from here.'
	String get localUnavailableHere => 'This session is running locally on another computer. Add that computer as an SSH machine to connect from here.';

	/// en: 'Detach (keep running)'
	String get detach => 'Detach (keep running)';

	/// en: 'Session'
	String get menuSection => 'Session';

	/// en: '{ms} ms'
	String latency({required Object ms}) => '${ms} ms';

	/// en: 'End session'
	String get endSession => 'End session';

	/// en: 'End session?'
	String get endSessionTitle => 'End session?';

	/// en: 'This kills the persistent session on {host}. Anything running in it stops.'
	String endSessionConfirm({required Object host}) => 'This kills the persistent session on ${host}. Anything running in it stops.';

	/// en: 'Couldn't end the session on {host}: {error}'
	String endSessionFailed({required Object host, required Object error}) => 'Couldn\'t end the session on ${host}: ${error}';

	/// en: 'No detached sessions on this server.'
	String get noServerSessions => 'No detached sessions on this server.';

	/// en: 'Could not list sessions: {error}'
	String serverSessionsFailed({required Object error}) => 'Could not list sessions: ${error}';

	/// en: 'Load sessions'
	String get loadSessions => 'Load sessions';

	/// en: '(one) {Loaded {n} session.} (other) {Loaded {n} sessions.}'
	String loadedSessions({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Loaded ${n} session.',
		other: 'Loaded ${n} sessions.',
	);

	/// en: 'Load sessions for every machine'
	String get loadGroupSessions => 'Load sessions for every machine';

	/// en: '(one) {Loaded {sessions} from {n} machine.} (other) {Loaded {sessions} from {n} machines.}'
	String loadedFromMachines({required num n, required Object sessions}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Loaded ${sessions} from ${n} machine.',
		other: 'Loaded ${sessions} from ${n} machines.',
	);

	/// en: '(one) {{n} session} (other) {{n} sessions}'
	String sessionCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} session',
		other: '${n} sessions',
	);

	/// en: 'No detached sessions on these servers.'
	String get noGroupServerSessions => 'No detached sessions on these servers.';

	/// en: 'Stop'
	String get stopLoading => 'Stop';

	/// en: '(one) {Stopped. Loaded {n} session.} (other) {Stopped. Loaded {n} sessions.}'
	String loadStopped({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Stopped. Loaded ${n} session.',
		other: 'Stopped. Loaded ${n} sessions.',
	);

	/// en: '(one) {Could not reach {n} machine.} (other) {Could not reach {n} machines.}'
	String groupSessionsFailed({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Could not reach ${n} machine.',
		other: 'Could not reach ${n} machines.',
	);

	/// en: 'Kill session?'
	String get killSessionTitle => 'Kill session?';

	/// en: 'Session {name} and everything running in it will be terminated.'
	String killSessionConfirm({required Object name}) => 'Session ${name} and everything running in it will be terminated.';

	/// en: 'Kill'
	String get kill => 'Kill';

	/// en: 'Session {name} killed.'
	String killed({required Object name}) => 'Session ${name} killed.';

	/// en: 'Update Termphin agent'
	String get agentUpdateTooltip => 'Update Termphin agent';

	/// en: 'Updating Termphin agent…'
	String get agentUpdating => 'Updating Termphin agent…';

	/// en: 'Termphin agent updated to {version}.'
	String agentUpdated({required Object version}) => 'Termphin agent updated to ${version}.';

	/// en: 'Could not update Termphin agent: {error}'
	String agentUpdateFailed({required Object error}) => 'Could not update Termphin agent: ${error}';

	/// en: 'Detached'
	String get detached => 'Detached';

	/// en: 'Ready to restore · {target}'
	String restoreDock({required Object target}) => 'Ready to restore · ${target}';

	/// en: 'Rename session'
	String get rename => 'Rename session';

	/// en: 'Rename session'
	String get renameTitle => 'Rename session';

	/// en: 'Session name'
	String get renameLabel => 'Session name';

	/// en: 'Name cannot be empty'
	String get renameNameEmpty => 'Name cannot be empty';

	/// en: 'Use only letters, numbers, '-' and '_''
	String get renameNameInvalid => 'Use only letters, numbers, \'-\' and \'_\'';

	/// en: 'Rename failed: {error}'
	String renameFailed({required Object error}) => 'Rename failed: ${error}';

	/// en: 'Session renamed to {name}.'
	String renamed({required Object name}) => 'Session renamed to ${name}.';

	/// en: 'Couldn't reach the session'
	String get unreachableTitle => 'Couldn\'t reach the session';

	/// en: '{error} If the server was reset or lost power, the session is probably gone for good. Forget it on this device?'
	String unreachableBody({required Object error}) => '${error}\n\nIf the server was reset or lost power, the session is probably gone for good. Forget it on this device?';

	/// en: 'Forget'
	String get forget => 'Forget';

	/// en: 'Loading sessions from the server…'
	String get loadingServerSessions => 'Loading sessions from the server…';

	/// en: 'Checked just now'
	String get checkedJustNow => 'Checked just now';

	/// en: 'Checked {minutes}m ago'
	String checkedMinutesAgo({required Object minutes}) => 'Checked ${minutes}m ago';

	/// en: 'Checked {hours}h ago'
	String checkedHoursAgo({required Object hours}) => 'Checked ${hours}h ago';

	/// en: 'Checked {days}d ago'
	String checkedDaysAgo({required Object days}) => 'Checked ${days}d ago';
}

// Path: snippets
class Translations$snippets$en {
	Translations$snippets$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Snippets'
	String get title => 'Snippets';

	/// en: 'New snippet'
	String get newTitle => 'New snippet';

	/// en: 'Edit snippet'
	String get editTitle => 'Edit snippet';

	/// en: 'Name'
	String get nameHint => 'Name';

	/// en: 'Command'
	String get commandHint => 'Command';

	/// en: 'Wrap a word in double curly braces to ask for it each time.'
	String get placeholderHint => 'Wrap a word in double curly braces to ask for it each time.';

	/// en: 'Arguments'
	String get argumentsTitle => 'Arguments';

	/// en: 'A default fills the field in for you when the snippet runs. Leave one blank to be asked from scratch.'
	String get argumentsHint => 'A default fills the field in for you when the snippet runs. Leave one blank to be asked from scratch.';

	/// en: 'Delete snippet?'
	String get deleteTitle => 'Delete snippet?';

	/// en: 'Are you sure you want to delete "{name}"?'
	String deleteConfirm({required Object name}) => 'Are you sure you want to delete "${name}"?';

	/// en: 'No snippets yet'
	String get emptyTitle => 'No snippets yet';

	/// en: 'Use + to save a command or script.'
	String get emptySubtitle => 'Use + to save a command or script.';

	/// en: 'Copy command'
	String get copyCommand => 'Copy command';

	/// en: 'Command copied.'
	String get commandCopied => 'Command copied.';

	/// en: 'Run'
	String get run => 'Run';

	/// en: 'Run snippet'
	String get runTitle => 'Run snippet';

	/// en: 'Choose machines'
	String get pickMachines => 'Choose machines';

	/// en: 'Add a machine first to run snippets on it.'
	String get pickMachinesEmpty => 'Add a machine first to run snippets on it.';

	/// en: '(one) {Run on {n} machine} (other) {Run on {n} machines}'
	String runNow({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Run on ${n} machine',
		other: 'Run on ${n} machines',
	);

	/// en: 'Runs'
	String get runsTitle => 'Runs';

	/// en: 'No runs yet'
	String get runsEmpty => 'No runs yet';

	/// en: 'Run a snippet on one or more machines to see its progress here.'
	String get runsEmptySubtitle => 'Run a snippet on one or more machines to see its progress here.';

	/// en: 'Waiting'
	String get runPending => 'Waiting';

	/// en: 'Connecting'
	String get runConnecting => 'Connecting';

	/// en: 'Running'
	String get runRunning => 'Running';

	/// en: 'Done'
	String get runSucceeded => 'Done';

	/// en: 'Exit {code}'
	String runFailed({required Object code}) => 'Exit ${code}';

	/// en: 'Failed to start'
	String get runError => 'Failed to start';

	/// en: '{done} of {total} finished'
	String runSummary({required Object done, required Object total}) => '${done} of ${total} finished';

	/// en: 'Clear'
	String get runForget => 'Clear';

	/// en: 'Could not send the snippet: {error}'
	String runStageFailed({required Object error}) => 'Could not send the snippet: ${error}';

	/// en: '{name} copy'
	String duplicateSuffix({required Object name}) => '${name} copy';

	/// en: 'Copied to “{name}”.'
	String duplicated({required Object name}) => 'Copied to “${name}”.';

	/// en: 'Deleted “{name}”.'
	String deleted({required Object name}) => 'Deleted “${name}”.';

	/// en: 'More actions'
	String get moreActions => 'More actions';

	/// en: 'What your snippets did, and what each machine said back.'
	String get runsSubtitle => 'What your snippets did, and what each machine said back.';

	/// en: 'Clear run history?'
	String get runsClearAllTitle => 'Clear run history?';

	/// en: 'Every run listed here is forgotten. Nothing running is stopped.'
	String get runsClearAllConfirm => 'Every run listed here is forgotten. Nothing running is stopped.';

	/// en: 'Clear this run?'
	String get runForgetTitle => 'Clear this run?';

	/// en: '“{name}” and everything it printed is forgotten.'
	String runForgetConfirm({required Object name}) => '“${name}” and everything it printed is forgotten.';

	/// en: 'Run again'
	String get runAgain => 'Run again';

	/// en: 'Copy output'
	String get copyOutput => 'Copy output';

	/// en: 'Output copied.'
	String get outputCopied => 'Output copied.';

	/// en: 'Nothing printed yet.'
	String get runNoOutput => 'Nothing printed yet.';

	/// en: '{count} of {total} selected'
	String pickMachinesSelected({required Object count, required Object total}) => '${count} of ${total} selected';

	/// en: 'Command'
	String get commandSection => 'Command';

	/// en: 'Filled in once, for every machine in this run.'
	String get runArgumentsHint => 'Filled in once, for every machine in this run.';
}

// Path: toolbar
class Translations$toolbar$en {
	Translations$toolbar$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Search keys…'
	String get searchHint => 'Search keys…';

	/// en: 'No keys match'
	String get noResults => 'No keys match';

	/// en: 'Navigation'
	String get categoryNavigation => 'Navigation';

	/// en: 'Editing'
	String get categoryEditing => 'Editing';

	/// en: 'Modifiers'
	String get categoryModifiers => 'Modifiers';

	/// en: 'Function keys'
	String get categoryFunction => 'Function keys';

	/// en: 'Symbols'
	String get categorySymbols => 'Symbols';

	/// en: 'Custom'
	String get categoryCustom => 'Custom';

	/// en: 'Text to send'
	String get customTextHint => 'Text to send';

	/// en: 'Go to page {number}'
	String goToPage({required Object number}) => 'Go to page ${number}';

	/// en: 'Quick actions'
	String get quickActions => 'Quick actions';

	/// en: 'Sessions'
	String get quickTabSessions => 'Sessions';

	/// en: 'Toolbar'
	String get quickTabToolbar => 'Toolbar';

	/// en: 'Appearance'
	String get quickTabAppearance => 'Appearance';

	/// en: 'All terminal settings'
	String get allTerminalSettings => 'All terminal settings';

	/// en: 'Add toolbar layout'
	String get importTitle => 'Add toolbar layout';

	/// en: 'Shared layout'
	String get importUnnamed => 'Shared layout';

	/// en: '(one) {1 key types text} (other) {{n} keys type text}'
	String importTextKeys({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 key types text',
		other: '${n} keys type text',
	);

	/// en: '(one) {1 presses Enter} (other) {{n} press Enter}'
	String importPressEnter({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 presses Enter',
		other: '${n} press Enter',
	);

	/// en: 'A key marked Enter runs its command the moment it is tapped.'
	String get importEnterNote => 'A key marked Enter runs its command the moment it is tapped.';

	/// en: 'Enter'
	String get importEnter => 'Enter';

	/// en: 'Left out {count} keys this version does not have.'
	String importDropped({required Object count}) => 'Left out ${count} keys this version does not have.';

	/// en: 'Add'
	String get importAdd => 'Add';

	/// en: 'Add and use'
	String get importAddAndUse => 'Add and use';

	/// en: 'Layout added'
	String get importAdded => 'Layout added';

	/// en: 'This toolbar link could not be read.'
	String get importInvalid => 'This toolbar link could not be read.';

	/// en: 'Manage layouts'
	String get manageLayouts => 'Manage layouts';

	/// en: 'No keys yet'
	String get emptyLayout => 'No keys yet';

	/// en: 'Escape'
	String get escape => 'Escape';

	/// en: 'Tab'
	String get tab => 'Tab';

	/// en: 'Back tab'
	String get backTab => 'Back tab';

	/// en: 'Home'
	String get home => 'Home';

	/// en: 'End'
	String get end => 'End';

	/// en: 'Control'
	String get control => 'Control';

	/// en: 'Alt'
	String get alt => 'Alt';

	/// en: 'Shift'
	String get shift => 'Shift';

	/// en: 'Enter'
	String get enter => 'Enter';

	/// en: 'Delete'
	String get delete => 'Delete';

	/// en: 'Backspace'
	String get backspace => 'Backspace';

	/// en: 'Page up'
	String get pageUp => 'Page up';

	/// en: 'Page down'
	String get pageDown => 'Page down';

	/// en: 'Insert'
	String get insert => 'Insert';

	/// en: 'Space'
	String get space => 'Space';

	/// en: 'Arrow left'
	String get arrowLeft => 'Arrow left';

	/// en: 'Arrow up'
	String get arrowUp => 'Arrow up';

	/// en: 'Arrow down'
	String get arrowDown => 'Arrow down';

	/// en: 'Arrow right'
	String get arrowRight => 'Arrow right';

	/// en: 'Show keyboard'
	String get showKeyboard => 'Show keyboard';

	/// en: 'Hide keyboard'
	String get hideKeyboard => 'Hide keyboard';

	/// en: 'F{number}'
	String functionKey({required Object number}) => 'F${number}';

	/// en: 'Control {key}'
	String ctrlCombo({required Object key}) => 'Control ${key}';

	/// en: 'Symbol {char}'
	String symbol({required Object char}) => 'Symbol ${char}';

	/// en: 'Send text {text}'
	String sendText({required Object text}) => 'Send text ${text}';

	/// en: 'Run snippet'
	String get runSnippet => 'Run snippet';

	/// en: 'Snippet no longer exists.'
	String get snippetMissing => 'Snippet no longer exists.';

	/// en: 'New key'
	String get newCustomKey => 'New key';

	/// en: 'Edit key'
	String get editCustomKey => 'Edit key';

	/// en: 'Sent to the terminal exactly as typed here.'
	String get customTextHelp => 'Sent to the terminal exactly as typed here.';

	/// en: 'Press Enter after'
	String get customAppendEnter => 'Press Enter after';

	/// en: 'Runs the text instead of only typing it'
	String get customAppendEnterSubtitle => 'Runs the text instead of only typing it';

	/// en: 'Key combo'
	String get comboMode => 'Key combo';

	/// en: 'Text'
	String get textMode => 'Text';

	/// en: 'Tap the box and press a key - whatever the keyboard sends becomes the key.'
	String get comboHint => 'Tap the box and press a key - whatever the keyboard sends becomes the key.';

	/// en: 'press a key'
	String get comboAwaitingKey => 'press a key';

	/// en: 'Keys the keyboard cannot send'
	String get comboSpecialKeys => 'Keys the keyboard cannot send';
}

// Path: actionDock
class Translations$actionDock$en {
	Translations$actionDock$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Fast upload'
	String get uploadFile => 'Fast upload';

	/// en: 'Upload {name} to'
	String uploadNameTo({required Object name}) => 'Upload ${name} to';

	/// en: 'Upload {count} files to'
	String uploadItemsTo({required Object count}) => 'Upload ${count} files to';

	/// en: 'Upload here'
	String get uploadHere => 'Upload here';

	/// en: 'Copy path'
	String get copyPath => 'Copy path';

	/// en: 'Copying the current path needs a Termphin agent session - this connection doesn't have one.'
	String get copyPathRequiresAgent => 'Copying the current path needs a Termphin agent session - this connection doesn\'t have one.';

	/// en: 'Couldn't find the current directory.'
	String get copyPathUnknown => 'Couldn\'t find the current directory.';

	/// en: 'Uploaded to {path}'
	String uploaded({required Object path}) => 'Uploaded to ${path}';

	/// en: 'Uploaded {count} files to {path}'
	String uploadedMany({required Object count, required Object path}) => 'Uploaded ${count} files to ${path}';

	/// en: 'Paste path'
	String get pasteUploadedPath => 'Paste path';

	/// en: 'Paste'
	String get paste => 'Paste';

	/// en: 'Search'
	String get search => 'Search';

	/// en: 'Copy all'
	String get copyAll => 'Copy all';

	/// en: 'Terminal output copied'
	String get copiedAll => 'Terminal output copied';

	/// en: 'Couldn't copy the output - it may be too large for the clipboard. Try saving it to a file.'
	String get copyAllFailed => 'Couldn\'t copy the output - it may be too large for the clipboard. Try saving it to a file.';

	/// en: 'Save output'
	String get saveOutput => 'Save output';

	/// en: 'Save terminal output'
	String get saveOutputDialogTitle => 'Save terminal output';

	/// en: 'Terminal output saved'
	String get outputSaved => 'Terminal output saved';

	/// en: 'Couldn't save the output: {error}'
	String saveOutputFailed({required Object error}) => 'Couldn\'t save the output: ${error}';

	/// en: 'The terminal is empty.'
	String get nothingToCopy => 'The terminal is empty.';

	/// en: 'Split'
	String get split => 'Split';

	/// en: 'Zoom pane'
	String get zoom => 'Zoom pane';
}

// Path: share
class Translations$share$en {
	Translations$share$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Upload to'
	String get uploadTo => 'Upload to';

	/// en: 'Upload {count} files to'
	String uploadManyTo({required Object count}) => 'Upload ${count} files to';

	/// en: 'Search machines'
	String get searchHint => 'Search machines';

	/// en: 'Couldn't read the shared files.'
	String get noFiles => 'Couldn\'t read the shared files.';

	/// en: 'Only files can be sent to a server. Share a file instead.'
	String get textOnly => 'Only files can be sent to a server. Share a file instead.';

	/// en: 'Connecting to {name}'
	String connecting({required Object name}) => 'Connecting to ${name}';

	/// en: 'Couldn't connect'
	String get connectFailed => 'Couldn\'t connect';

	/// en: 'Uploading'
	String get uploading => 'Uploading';

	/// en: 'File {index} of {count}'
	String fileOf({required Object index, required Object count}) => 'File ${index} of ${count}';

	/// en: 'Uploaded'
	String get done => 'Uploaded';
}

// Path: terminalSearch
class Translations$terminalSearch$en {
	Translations$terminalSearch$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Search the output'
	String get hint => 'Search the output';

	/// en: '{current}/{total}'
	String matchCount({required Object current, required Object total}) => '${current}/${total}';

	/// en: 'None'
	String get noMatches => 'None';

	/// en: 'Match case'
	String get matchCase => 'Match case';

	/// en: 'Older match'
	String get older => 'Older match';

	/// en: 'Newer match'
	String get newer => 'Newer match';

	/// en: 'Close search'
	String get close => 'Close search';
}

// Path: commandPalette
class Translations$commandPalette$en {
	Translations$commandPalette$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Search snippets…'
	String get searchHintSnippets => 'Search snippets…';

	/// en: 'Nothing here yet'
	String get empty => 'Nothing here yet';

	/// en: 'No matches'
	String get noResults => 'No matches';

	/// en: 'Enter to run'
	String get enterToRun => 'Enter to run';

	/// en: 'Insert snippet'
	String get insertSnippetTitle => 'Insert snippet';
}

// Path: background
class Translations$background$en {
	Translations$background$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Active sessions'
	String get channelName => 'Active sessions';

	/// en: 'Shown while Termphin keeps SSH sessions and tunnels connected in the background.'
	String get channelDescription => 'Shown while Termphin keeps SSH sessions and tunnels connected in the background.';

	/// en: '1 session connected'
	String get notificationTitleOne => '1 session connected';

	/// en: '{count} sessions connected'
	String notificationTitleOther({required Object count}) => '${count} sessions connected';

	/// en: '1 tunnel on'
	String get tunnelsTitleOne => '1 tunnel on';

	/// en: '{count} tunnels on'
	String tunnelsTitleOther({required Object count}) => '${count} tunnels on';

	/// en: 'Tap to return'
	String get notificationText => 'Tap to return';
}

// Path: analyticsConsent
class Translations$analyticsConsent$en {
	Translations$analyticsConsent$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'By continuing you accept the terms of service and the privacy policy.'
	String get legalNotice => 'By continuing you accept the terms of service and the privacy policy.';

	/// en: 'Privacy policy'
	String get privacyLink => 'Privacy policy';

	/// en: 'Terms of service'
	String get termsLink => 'Terms of service';

	/// en: 'Help improve Termphin?'
	String get askTitle => 'Help improve Termphin?';

	/// en: 'Share anonymous stats on which features get used, and crash reports. Never what you type, see or connect to.'
	String get askBody => 'Share anonymous stats on which features get used, and crash reports. Never what you type, see or connect to.';

	/// en: 'Sure'
	String get askYes => 'Sure';

	/// en: 'No thanks'
	String get askNo => 'No thanks';
}

// Path: onboarding
class Translations$onboarding$en {
	Translations$onboarding$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Welcome to Termphin'
	String get welcomeTitle => 'Welcome to Termphin';

	/// en: 'An SSH client whose sessions survive a dropped connection. Lock the phone, lose signal, come back - your shell is still there.'
	String get welcomeBody => 'An SSH client whose sessions survive a dropped connection. Lock the phone, lose signal, come back - your shell is still there.';

	/// en: 'An SSH client whose sessions survive a dropped connection. Close the lid, change networks, come back - your shell is still there.'
	String get welcomeBodyDesktop => 'An SSH client whose sessions survive a dropped connection. Close the lid, change networks, come back - your shell is still there.';

	/// en: 'Welcome'
	String get stepWelcome => 'Welcome';

	/// en: 'Your server'
	String get stepServer => 'Your server';

	/// en: 'How it works'
	String get stepAgent => 'How it works';

	/// en: 'Your shell stays on the server'
	String get agentTitle => 'Your shell stays on the server';

	/// en: 'When you first connect, Termphin adds a small helper to your server: the Termphin agent. It keeps your sessions running.'
	String get agentBody => 'When you first connect, Termphin adds a small helper to your server: the Termphin agent. It keeps your sessions running.';

	/// en: 'When you first connect, Termphin adds a small helper to your server: the Termphin agent. It keeps your sessions running, the ones on this computer too.'
	String get agentBodyDesktop => 'When you first connect, Termphin adds a small helper to your server: the Termphin agent. It keeps your sessions running, the ones on this computer too.';

	/// en: 'Use the Termphin agent'
	String get agentSwitch => 'Use the Termphin agent';

	/// en: 'You can change this later in Settings'
	String get agentSwitchOn => 'You can change this later in Settings';

	/// en: 'Nothing is installed on your servers'
	String get agentSwitchOff => 'Nothing is installed on your servers';

	/// en: 'Only with the agent'
	String get agentOnly => 'Only with the agent';

	/// en: 'Sessions that survive a lost connection'
	String get agentOnlySurvive => 'Sessions that survive a lost connection';

	/// en: 'The same session on your other devices'
	String get agentOnlyDevices => 'The same session on your other devices';

	/// en: 'Alerts from long commands and AI agents'
	String get agentOnlyAlerts => 'Alerts from long commands and AI agents';

	/// en: 'Uploads to the folder you are in'
	String get agentOnlyFolder => 'Uploads to the folder you are in';

	/// en: 'Live status of your machines'
	String get agentOnlyLive => 'Live status of your machines';

	/// en: 'Pro'
	String get pro => 'Pro';

	/// en: 'A program under 1 MB in your home folder. No root, no open ports, open source.'
	String get agentFacts => 'A program under 1 MB in your home folder. No root, no open ports, open source.';

	/// en: 'Without it you still have the terminal, files, port forwarding and snippets.'
	String get agentWithout => 'Without it you still have the terminal, files, port forwarding and snippets.';

	/// en: 'Step {step} of {total}'
	String stepOf({required Object step, required Object total}) => 'Step ${step} of ${total}';

	/// en: 'to continue'
	String get keyContinue => 'to continue';

	/// en: 'to finish'
	String get keyFinish => 'to finish';

	/// en: 'Add one now'
	String get targetLabel => 'Add one now';

	/// en: 'Optional. The machine form opens filled in with it.'
	String get targetHelper => 'Optional. The machine form opens filled in with it.';

	/// en: 'Found in ~/.ssh/config'
	String get sshConfigTitle => 'Found in ~/.ssh/config';

	/// en: 'The ticked ones are added with the keys they sign in with.'
	String get sshConfigSubtitle => 'The ticked ones are added with the keys they sign in with.';

	/// en: 'no key found, add it by hand'
	String get sshConfigNoKey => 'no key found, add it by hand';

	/// en: 'its key has a passphrase, add it by hand'
	String get sshConfigEncrypted => 'its key has a passphrase, add it by hand';

	/// en: 'its key file cannot be read'
	String get sshConfigUnreadable => 'its key file cannot be read';

	/// en: 'already added'
	String get sshConfigAlready => 'already added';

	/// en: 'its jump host has to be added by hand first'
	String get sshConfigJumpHost => 'its jump host has to be added by hand first';

	/// en: 'Get started'
	String get getStarted => 'Get started';

	/// en: 'Do you have a server?'
	String get serverTitle => 'Do you have a server?';

	/// en: 'Termphin connects over SSH to machines you run.'
	String get serverBody => 'Termphin connects over SSH to machines you run.';

	/// en: 'Yes, I have one'
	String get serverYes => 'Yes, I have one';

	/// en: 'A VPS, a Raspberry Pi, a machine at work - anything you can SSH into.'
	String get serverYesSubtitle => 'A VPS, a Raspberry Pi, a machine at work - anything you can SSH into.';

	/// en: 'Not yet'
	String get serverNotYet => 'Not yet';

	/// en: 'See where to get one.'
	String get serverNotYetSubtitle => 'See where to get one.';

	/// en: 'A few things to set up'
	String get permissionsTitle => 'A few things to set up';

	/// en: 'All optional, and all changeable later in Settings.'
	String get permissionsBody => 'All optional, and all changeable later in Settings.';

	/// en: 'Unrestricted battery use'
	String get backgroundTitle => 'Unrestricted battery use';

	/// en: 'Lets the system keep Termphin running so SSH sessions survive when you switch apps or lock the screen.'
	String get backgroundSubtitle => 'Lets the system keep Termphin running so SSH sessions survive when you switch apps or lock the screen.';

	/// en: 'Notifications'
	String get notificationsTitle => 'Notifications';

	/// en: 'Shows what sessions are running and how downloads are getting on.'
	String get notificationsSubtitle => 'Shows what sessions are running and how downloads are getting on.';

	/// en: 'Local network access'
	String get localNetworkTitle => 'Local network access';

	/// en: 'Lets you reach machines on the network you're connected to. Skip it if yours are all elsewhere.'
	String get localNetworkSubtitle => 'Lets you reach machines on the network you\'re connected to. Skip it if yours are all elsewhere.';

	/// en: 'Continue'
	String get continueAction => 'Continue';

	/// en: 'Finish'
	String get finish => 'Finish';

	/// en: 'Back'
	String get back => 'Back';

	/// en: 'Already use Termphin? Sign in'
	String get signInLink => 'Already use Termphin? Sign in';

	/// en: 'Unlock your machines'
	String get unlockTitle => 'Unlock your machines';

	/// en: 'Your account syncs your machines, keys and snippets. Enter your sync passphrase to bring them to this device.'
	String get unlockBody => 'Your account syncs your machines, keys and snippets. Enter your sync passphrase to bring them to this device.';

	/// en: 'Unlock'
	String get unlockAction => 'Unlock';

	/// en: 'Not now'
	String get notNow => 'Not now';
}

// Path: serverGuide
class Translations$serverGuide$en {
	Translations$serverGuide$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Where to get a server'
	String get title => 'Where to get a server';

	/// en: 'Your own computer'
	String get computerTitle => 'Your own computer';

	/// en: 'Turn on SSH: Remote Login on a Mac, OpenSSH Server on Windows or Linux. Then add its address here.'
	String get computerBody => 'Turn on SSH: Remote Login on a Mac, OpenSSH Server on Windows or Linux. Then add its address here.';

	/// en: 'A cloud server'
	String get cloudTitle => 'A cloud server';

	/// en: 'Any Linux VPS works. The provider gives you an address, a username and a password or key.'
	String get cloudBody => 'Any Linux VPS works. The provider gives you an address, a username and a password or key.';
}

// Path: whatsNew
class Translations$whatsNew$en {
	Translations$whatsNew$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Got it'
	String get gotIt => 'Got it';

	/// en: 'Now available'
	String get nowAvailable => 'Now available';

	/// en: 'Next'
	String get next => 'Next';
}

// Path: hostKey
class Translations$hostKey$en {
	Translations$hostKey$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Unknown host'
	String get newTitle => 'Unknown host';

	/// en: 'Host key changed'
	String get changedTitle => 'Host key changed';

	/// en: 'Termphin has not connected to this address before. Check that the fingerprint matches the server before you connect. Connecting once does not save this host, so Termphin asks again after the tab is closed.'
	String get newBody => 'Termphin has not connected to this address before. Check that the fingerprint matches the server before you connect. Connecting once does not save this host, so Termphin asks again after the tab is closed.';

	/// en: 'The key this address presented is not the one Termphin pinned. A rebuilt server or a rotated key looks like this - so does someone sitting between you and it.'
	String get changedBody => 'The key this address presented is not the one Termphin pinned. A rebuilt server or a rotated key looks like this - so does someone sitting between you and it.';

	/// en: 'Only accept this if you know the server's key changed.'
	String get changedWarning => 'Only accept this if you know the server\'s key changed.';

	/// en: '{host}:{port}'
	String endpoint({required Object host, required Object port}) => '${host}:${port}';

	/// en: 'Fingerprint'
	String get fingerprintLabel => 'Fingerprint';

	/// en: 'Previously pinned'
	String get pinnedLabel => 'Previously pinned';

	/// en: 'On the server, ssh-keygen -lf its host key file prints the same fingerprint.'
	String get verifyHint => 'On the server, ssh-keygen -lf its host key file prints the same fingerprint.';

	/// en: 'Accept and remember'
	String get accept => 'Accept and remember';

	/// en: 'Connect once'
	String get acceptOnce => 'Connect once';

	/// en: 'Accept new key'
	String get acceptChanged => 'Accept new key';

	/// en: 'Do not connect'
	String get reject => 'Do not connect';
}

// Path: keyboardInteractive
class Translations$keyboardInteractive$en {
	Translations$keyboardInteractive$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'The server is asking'
	String get title => 'The server is asking';

	/// en: 'Response'
	String get fallbackPrompt => 'Response';

	/// en: 'Send'
	String get submit => 'Send';
}

// Path: manual
class Translations$manual$en {
	Translations$manual$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Manual'
	String get title => 'Manual';

	/// en: 'Could not load the manual.'
	String get loadFailed => 'Could not load the manual.';

	/// en: 'Check your connection and try again.'
	String get loadFailedBody => 'Check your connection and try again.';

	/// en: 'Try again'
	String get retry => 'Try again';

	/// en: 'Open in browser'
	String get openInBrowser => 'Open in browser';

	/// en: 'Could not open the link.'
	String get openFailed => 'Could not open the link.';

	/// en: 'How to fix this'
	String get howToFix => 'How to fix this';

	/// en: 'Troubleshooting guide'
	String get troubleshooting => 'Troubleshooting guide';

	/// en: 'Read more in the manual'
	String get readMore => 'Read more in the manual';

	/// en: 'What is this?'
	String get whatIsThis => 'What is this?';
}

// Path: tagMigration
class Translations$tagMigration$en {
	Translations$tagMigration$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Convert tags to groups'
	String get title => 'Convert tags to groups';

	/// en: 'Tags have been replaced by groups. Each machine and snippet now belongs to a single group. Choose which tags to convert into groups.'
	String get explanation => 'Tags have been replaced by groups. Each machine and snippet now belongs to a single group. Choose which tags to convert into groups.';

	/// en: 'Records with several tags will join the first of their tags kept in this list.'
	String get multipleTagsNotice => 'Records with several tags will join the first of their tags kept in this list.';

	/// en: '(one) {{n} record} (other) {{n} records}'
	String usageCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} record',
		other: '${n} records',
	);

	/// en: 'Create groups'
	String get createGroups => 'Create groups';

	/// en: 'Start fresh'
	String get startFresh => 'Start fresh';

	/// en: 'Discard tags?'
	String get skipDialogTitle => 'Discard tags?';

	/// en: 'Your tags will be discarded and cannot be restored. All machines and snippets will be moved to General.'
	String get skipDialogMessage => 'Your tags will be discarded and cannot be restored. All machines and snippets will be moved to General.';

	/// en: 'Discard tags'
	String get skipDialogConfirm => 'Discard tags';
}

// Path: selection
class Translations$selection$en {
	Translations$selection$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: '(one) {{count} selected} (other) {{count} selected}'
	String countSelected({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} selected',
		other: '${count} selected',
	);

	/// en: 'Move to group'
	String get moveToGroup => 'Move to group';

	/// en: 'Clear selection'
	String get clear => 'Clear selection';

	/// en: 'Select all'
	String get selectAll => 'Select all';

	/// en: '(one) {Delete {count} item?} (other) {Delete {count} items?}'
	String deleteTitle({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Delete ${count} item?',
		other: 'Delete ${count} items?',
	);

	/// en: 'This cannot be undone.'
	String get deleteConfirm => 'This cannot be undone.';

	/// en: 'Delete anyway'
	String get deleteAnyway => 'Delete anyway';

	/// en: '(one) {Moved {count} to {group}} (other) {Moved {count} to {group}}'
	String moved({required num n, required Object count, required Object group}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Moved ${count} to ${group}',
		other: 'Moved ${count} to ${group}',
	);

	/// en: '(one) {Deleted {count} item} (other) {Deleted {count} items}'
	String deleted({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Deleted ${count} item',
		other: 'Deleted ${count} items',
	);

	/// en: '(one) {1 machine connects through one you are deleting and will stop connecting:} (other) {{count} machines connect through one you are deleting and will stop connecting:}'
	String machinesInUseBody({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 machine connects through one you are deleting and will stop connecting:',
		other: '${count} machines connect through one you are deleting and will stop connecting:',
	);

	/// en: '(one) {1 machine uses a key you are deleting and will stop connecting:} (other) {{count} machines use a key you are deleting and will stop connecting:}'
	String keysInUseBody({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 machine uses a key you are deleting and will stop connecting:',
		other: '${count} machines use a key you are deleting and will stop connecting:',
	);

	/// en: 'Still in use'
	String get inUseTitle => 'Still in use';

	/// en: 'More'
	String get more => 'More';
}

// Path: globalSearch
class Translations$globalSearch$en {
	Translations$globalSearch$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Search everything'
	String get hint => 'Search everything';

	/// en: 'Back'
	String get back => 'Back';

	/// en: 'Clear'
	String get clear => 'Clear';

	/// en: 'Machines'
	String get machines => 'Machines';

	/// en: 'Sessions'
	String get sessions => 'Sessions';

	/// en: 'Groups'
	String get groups => 'Groups';

	/// en: 'Tunnels'
	String get tunnels => 'Tunnels';

	/// en: 'Snippets'
	String get snippets => 'Snippets';

	/// en: 'Keys'
	String get keys => 'Keys';

	/// en: 'Recent machines'
	String get recentMachines => 'Recent machines';

	/// en: 'Open sessions'
	String get openSessions => 'Open sessions';

	/// en: 'Find machines by name, address or username, and sessions, groups, tunnels, snippets and keys by name.'
	String get emptyHint => 'Find machines by name, address or username, and sessions, groups, tunnels, snippets and keys by name.';

	/// en: 'Nothing matches "{query}"'
	String noResults({required Object query}) => 'Nothing matches "${query}"';

	/// en: 'In {group}'
	String inGroup({required Object group}) => 'In ${group}';

	/// en: 'Search everything again'
	String get leaveGroup => 'Search everything again';

	/// en: '(one) {{n} machine} (other) {{n} machines}'
	String machineCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} machine',
		other: '${n} machines',
	);

	/// en: '(one) {{n} tunnel} (other) {{n} tunnels}'
	String tunnelCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} tunnel',
		other: '${n} tunnels',
	);

	/// en: '(one) {{n} snippet} (other) {{n} snippets}'
	String snippetCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} snippet',
		other: '${n} snippets',
	);

	/// en: '(one) {{n} key} (other) {{n} keys}'
	String keyCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} key',
		other: '${n} keys',
	);

	/// en: 'Empty'
	String get emptyGroup => 'Empty';

	/// en: 'Quick connect'
	String get quickConnect => 'Quick connect';

	/// en: 'Connect to {target}'
	String quickConnectTo({required Object target}) => 'Connect to ${target}';

	/// en: 'Not saved, no agent'
	String get quickConnectHint => 'Not saved, no agent';

	/// en: 'Save as a machine'
	String get quickConnectSave => 'Save as a machine';

	/// en: 'Opens the form with this filled in'
	String get quickConnectSaveHint => 'Opens the form with this filled in';
}

// Path: commands
class Translations$commands$en {
	Translations$commands$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Search everything'
	String get globalSearch => 'Search everything';

	/// en: 'New machine'
	String get newMachine => 'New machine';

	/// en: 'New session'
	String get newSession => 'New session';

	/// en: 'Close tab'
	String get closeTab => 'Close tab';

	/// en: 'Next tab'
	String get nextTab => 'Next tab';

	/// en: 'Previous tab'
	String get previousTab => 'Previous tab';

	/// en: 'Go to tab 1–9'
	String get selectTab => 'Go to tab 1–9';

	/// en: 'Find in terminal'
	String get findInTerminal => 'Find in terminal';

	/// en: 'Fast upload'
	String get uploadFile => 'Fast upload';

	/// en: 'Type a saved password'
	String get typePassword => 'Type a saved password';

	/// en: 'Larger text'
	String get zoomIn => 'Larger text';

	/// en: 'Smaller text'
	String get zoomOut => 'Smaller text';

	/// en: 'Default text size'
	String get zoomReset => 'Default text size';

	/// en: 'Settings'
	String get openSettings => 'Settings';

	/// en: 'Show or hide the sidebar'
	String get toggleSidebar => 'Show or hide the sidebar';

	/// en: 'Keyboard shortcuts'
	String get showShortcuts => 'Keyboard shortcuts';

	/// en: 'Manual'
	String get openManual => 'Manual';

	/// en: 'Keyboard shortcuts'
	String get shortcutsTitle => 'Keyboard shortcuts';

	/// en: 'General'
	String get shortcutsGeneral => 'General';

	/// en: 'Terminal'
	String get shortcutsTerminal => 'Terminal';

	/// en: 'Files'
	String get shortcutsFiles => 'Files';

	/// en: 'End session'
	String get endSession => 'End session';

	/// en: 'Switch between terminal and files'
	String get toggleFiles => 'Switch between terminal and files';

	/// en: 'Copy the selection'
	String get shortcutsCopy => 'Copy the selection';

	/// en: 'Paste'
	String get shortcutsPaste => 'Paste';

	/// en: 'Select all'
	String get shortcutsSelectAll => 'Select all';

	/// en: 'Quit Termphin'
	String get quit => 'Quit Termphin';

	/// en: 'Split right'
	String get splitRight => 'Split right';

	/// en: 'Split down'
	String get splitDown => 'Split down';

	/// en: 'Pane to the left'
	String get focusPaneLeft => 'Pane to the left';

	/// en: 'Pane to the right'
	String get focusPaneRight => 'Pane to the right';

	/// en: 'Pane above'
	String get focusPaneUp => 'Pane above';

	/// en: 'Pane below'
	String get focusPaneDown => 'Pane below';

	/// en: 'Move the divider left'
	String get resizePaneLeft => 'Move the divider left';

	/// en: 'Move the divider right'
	String get resizePaneRight => 'Move the divider right';

	/// en: 'Move the divider up'
	String get resizePaneUp => 'Move the divider up';

	/// en: 'Move the divider down'
	String get resizePaneDown => 'Move the divider down';

	/// en: 'Zoom the pane'
	String get zoomPane => 'Zoom the pane';

	/// en: 'Split panes'
	String get shortcutsPanes => 'Split panes';
}

// Path: window
class Translations$window$en {
	Translations$window$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Minimize'
	String get minimize => 'Minimize';

	/// en: 'Maximize'
	String get maximize => 'Maximize';

	/// en: 'Restore'
	String get restore => 'Restore';

	/// en: 'Close'
	String get close => 'Close';

	/// en: 'Termphin'
	String get menuApp => 'Termphin';

	/// en: 'View'
	String get menuView => 'View';

	/// en: 'Help'
	String get menuHelp => 'Help';

	/// en: 'Session'
	String get menuSession => 'Session';

	/// en: 'Files'
	String get menuFiles => 'Files';

	/// en: 'Machines'
	String get menuMachines => 'Machines';

	/// en: 'Tunnels'
	String get menuTunnels => 'Tunnels';

	/// en: 'Snippets'
	String get menuSnippets => 'Snippets';

	/// en: 'Keys'
	String get menuKeys => 'Keys';

	/// en: 'Settings'
	String get menuSettings => 'Settings';

	/// en: 'What's new'
	String get releaseNotes => 'What\'s new';

	/// en: 'Check for updates…'
	String get checkForUpdates => 'Check for updates…';

	/// en: 'Report an issue'
	String get reportIssue => 'Report an issue';

	/// en: 'Search'
	String get search => 'Search';

	/// en: 'Show Termphin'
	String get trayShow => 'Show Termphin';

	/// en: 'No connected sessions'
	String get trayNoSessions => 'No connected sessions';

	/// en: 'New session'
	String get trayNewSession => 'New session';

	/// en: '(zero) {Termphin} (one) {Termphin - {n} session connected} (other) {Termphin - {n} sessions connected}'
	String trayTooltip({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		zero: 'Termphin',
		one: 'Termphin - ${n} session connected',
		other: 'Termphin - ${n} sessions connected',
	);

	/// en: 'Keep Termphin running?'
	String get closeAskTitle => 'Keep Termphin running?';

	/// en: 'With the window closed, Termphin can stay in the tray and keep your sessions connected. You can change this in Settings.'
	String get closeAskBody => 'With the window closed, Termphin can stay in the tray and keep your sessions connected. You can change this in Settings.';

	/// en: 'Keep running'
	String get closeAskKeep => 'Keep running';

	/// en: 'Quit'
	String get closeAskQuit => 'Quit';

	/// en: 'Quit Termphin?'
	String get quitConfirmTitle => 'Quit Termphin?';

	/// en: '(one) {{n} connected session will be closed. A session kept on the server stays there to resume.} (other) {{n} connected sessions will be closed. Sessions kept on the server stay there to resume.}'
	String quitConfirmBody({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} connected session will be closed. A session kept on the server stays there to resume.',
		other: '${n} connected sessions will be closed. Sessions kept on the server stay there to resume.',
	);

	/// en: 'Quit'
	String get quitConfirm => 'Quit';
}

// Path: contextMenu
class Translations$contextMenu$en {
	Translations$contextMenu$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Copy'
	String get copy => 'Copy';

	/// en: 'Paste'
	String get paste => 'Paste';

	/// en: 'Select all'
	String get selectAll => 'Select all';

	/// en: 'Find…'
	String get find => 'Find…';

	/// en: 'Clear selection'
	String get clearSelection => 'Clear selection';

	/// en: 'Connect'
	String get connect => 'Connect';

	/// en: 'Edit'
	String get edit => 'Edit';

	/// en: 'Delete'
	String get delete => 'Delete';

	/// en: 'Select'
	String get select => 'Select';

	/// en: 'Duplicate'
	String get duplicate => 'Duplicate';

	/// en: 'Show in folder'
	String get showInFolder => 'Show in folder';
}

// Path: frameStats
class Translations$frameStats$en {
	Translations$frameStats$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: '{frames} frames · ui {ui} ms · raster {raster} ms · {slow} slow'
	String summary({required Object frames, required Object ui, required Object raster, required Object slow}) => '${frames} frames · ui ${ui} ms · raster ${raster} ms · ${slow} slow';

	/// en: 'glyph atlas · tap for text'
	String get glyphAtlas => 'glyph atlas · tap for text';

	/// en: 'text · tap for glyph atlas'
	String get paragraphs => 'text · tap for glyph atlas';
}

// Path: account
class Translations$account$en {
	Translations$account$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final Translations$account$live$en live = Translations$account$live$en.internal(_root);

	/// en: 'Account'
	String get section => 'Account';

	/// en: 'Sign in'
	String get signIn => 'Sign in';

	/// en: 'For Pro: notifications from your AI agents and servers, and sync'
	String get signInSubtitle => 'For Pro: notifications from your AI agents and servers, and sync';

	/// en: 'Account'
	String get title => 'Account';

	/// en: 'An account is only needed for Pro. Everything else works without one.'
	String get intro => 'An account is only needed for Pro. Everything else works without one.';

	/// en: 'Sign in with the account from your other device. With sync on, your machines show up here. Sync is part of Pro.'
	String get introOtherDevice => 'Sign in with the account from your other device. With sync on, your machines show up here. Sync is part of Pro.';

	/// en: 'Continue with Google'
	String get continueWithGoogle => 'Continue with Google';

	/// en: 'Continue with Apple'
	String get continueWithApple => 'Continue with Apple';

	/// en: 'Continue with GitHub'
	String get continueWithGitHub => 'Continue with GitHub';

	/// en: 'By signing in or creating an account you agree to the terms of service and the privacy policy.'
	String get agreeNotice => 'By signing in or creating an account you agree to the terms of service and the privacy policy.';

	late final Translations$account$browser$en browser = Translations$account$browser$en.internal(_root);

	/// en: 'Or with an email address'
	String get orEmail => 'Or with an email address';

	/// en: 'Email'
	String get email => 'Email';

	/// en: 'Password'
	String get password => 'Password';

	/// en: 'Sign in'
	String get signInWithEmail => 'Sign in';

	/// en: 'Create account'
	String get createAccount => 'Create account';

	/// en: 'Forgot password?'
	String get forgotPassword => 'Forgot password?';

	/// en: 'Signed in with {provider}'
	String signedInWith({required Object provider}) => 'Signed in with ${provider}';

	/// en: 'Termphin Pro'
	String get planPro => 'Termphin Pro';

	/// en: 'Free plan'
	String get planFree => 'Free plan';

	/// en: 'Google'
	String get providerGoogle => 'Google';

	/// en: 'Apple'
	String get providerApple => 'Apple';

	/// en: 'GitHub'
	String get providerGitHub => 'GitHub';

	/// en: 'email and password'
	String get providerPassword => 'email and password';

	/// en: 'Sign out'
	String get signOut => 'Sign out';

	/// en: 'Manage on the web'
	String get manageOnWeb => 'Manage on the web';

	/// en: 'Your account, Pro, sync and servers, from any browser'
	String get manageOnWebSubtitle => 'Your account, Pro, sync and servers, from any browser';

	/// en: 'Delete account'
	String get deleteAccount => 'Delete account';

	/// en: 'Delete your account?'
	String get deleteTitle => 'Delete your account?';

	/// en: 'Your account and everything stored with it are deleted for good. Machines and keys on this device stay.'
	String get deleteMessage => 'Your account and everything stored with it are deleted for good. Machines and keys on this device stay.';

	/// en: 'Pro keeps renewing'
	String get deleteRenewsTitle => 'Pro keeps renewing';

	/// en: 'Deleting your account does not cancel a Pro subscription bought in the store. The store keeps charging for it until you cancel it in your subscriptions. One bought on the web is cancelled with the account.'
	String get deleteRenewsMessage => 'Deleting your account does not cancel a Pro subscription bought in the store. The store keeps charging for it until you cancel it in your subscriptions. One bought on the web is cancelled with the account.';

	/// en: 'Delete anyway'
	String get deleteAnyway => 'Delete anyway';

	/// en: 'Delete account'
	String get deleteConfirm => 'Delete account';

	/// en: 'Enter your password to delete the account'
	String get passwordToDelete => 'Enter your password to delete the account';

	/// en: 'Account deleted'
	String get deleted => 'Account deleted';

	/// en: 'Signed out'
	String get signedOut => 'Signed out';

	/// en: 'Confirm your email'
	String get verifyTitle => 'Confirm your email';

	/// en: 'We sent a link to {email}. Open it to confirm the address; Pro needs a confirmed one.'
	String verifyBody({required Object email}) => 'We sent a link to ${email}. Open it to confirm the address; Pro needs a confirmed one.';

	/// en: 'Send again'
	String get verifyResend => 'Send again';

	/// en: 'Sent again to {email}.'
	String verifySent({required Object email}) => 'Sent again to ${email}.';

	/// en: 'I have confirmed it'
	String get verifyCheck => 'I have confirmed it';

	/// en: 'Not confirmed yet. Open the link in the email first.'
	String get verifyNotYet => 'Not confirmed yet. Open the link in the email first.';

	/// en: 'Email confirmed'
	String get verifyDone => 'Email confirmed';

	/// en: 'Accounts are not available in this build.'
	String get unavailable => 'Accounts are not available in this build.';

	late final Translations$account$pro$en pro = Translations$account$pro$en.internal(_root);
	late final Translations$account$sync$en sync = Translations$account$sync$en.internal(_root);
	late final Translations$account$failure$en failure = Translations$account$failure$en.internal(_root);
	late final Translations$account$reset$en reset = Translations$account$reset$en.internal(_root);
}

// Path: serversPanel
class Translations$serversPanel$en {
	Translations$serversPanel$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'This device'
	String get thisDevice => 'This device';

	/// en: 'iPhone'
	String get iphone => 'iPhone';

	/// en: 'iPad'
	String get ipad => 'iPad';

	/// en: 'Android phone'
	String get androidPhone => 'Android phone';

	/// en: 'Android tablet'
	String get androidTablet => 'Android tablet';

	/// en: 'Could not save that. Try again.'
	String get failed => 'Could not save that. Try again.';

	/// en: 'Notifications on your phones and tablets'
	String get phonesTitle => 'Notifications on your phones and tablets';

	/// en: 'Choose below which of them get notifications. A machine sends them once you turn them on with the bell next to it.'
	String get phonesSubtitle => 'Choose below which of them get notifications. A machine sends them once you turn them on with the bell next to it.';

	/// en: 'Phones and tablets'
	String get linkTitle => 'Phones and tablets';

	/// en: 'Which of your devices get notifications'
	String get linkSubtitle => 'Which of your devices get notifications';

	/// en: 'Phones and tablets'
	String get devicesTitle => 'Phones and tablets';

	/// en: 'Notifications and live status'
	String get buttonTooltip => 'Notifications and live status';

	/// en: 'Hide on all machines'
	String get hideBell => 'Hide on all machines';

	/// en: 'Notifications'
	String get notifications => 'Notifications';

	/// en: 'Live status'
	String get live => 'Live status';

	/// en: 'Done on {name}'
	String setUp({required Object name}) => 'Done on ${name}';

	/// en: '{name} has no curl, so it cannot send notifications or live status. Install curl there.'
	String noCurl({required Object name}) => '${name} has no curl, so it cannot send notifications or live status. Install curl there.';

	/// en: 'This server has no curl, so nothing is sent. Install curl there.'
	String get noCurlHint => 'This server has no curl, so nothing is sent. Install curl there.';

	/// en: 'Could not reach {name}. It is set up the next time you connect to it.'
	String notReached({required Object name}) => 'Could not reach ${name}. It is set up the next time you connect to it.';

	/// en: 'More'
	String get deviceMore => 'More';

	/// en: 'Rename'
	String get renameDevice => 'Rename';

	/// en: 'Use the default name'
	String get resetDeviceName => 'Use the default name';

	/// en: 'Name this device'
	String get renameDeviceTitle => 'Name this device';

	/// en: 'Name'
	String get deviceNameLabel => 'Name';

	/// en: 'Up to 40 characters'
	String get deviceNameTooLong => 'Up to 40 characters';
}

// Path: agentFeatures
class Translations$agentFeatures$en {
	Translations$agentFeatures$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Started with an older helper'
	String get title => 'Started with an older helper';

	/// en: 'This session keeps the helper it started with, so it does without:'
	String get body => 'This session keeps the helper it started with, so it does without:';

	/// en: 'A notification when a long command finishes'
	String get longCommandNotice => 'A notification when a long command finishes';

	/// en: 'Opening this session from a push'
	String get pushOpensSession => 'Opening this session from a push';

	/// en: 'Updating on its own without restarting'
	String get inPlaceUpdates => 'Updating on its own without restarting';

	/// en: 'A notification when an agent or program stops and may need you'
	String get wentQuietNotice => 'A notification when an agent or program stops and may need you';

	/// en: 'Notifications while Termphin is in the background on iPhone'
	String get backgroundNotices => 'Notifications while Termphin is in the background on iPhone';

	/// en: 'Showing your other devices that this session is open here'
	String get deviceInfo => 'Showing your other devices that this session is open here';

	/// en: 'Taking control of the session from another device'
	String get control => 'Taking control of the session from another device';

	/// en: 'A new session has all of them. Programs running here keep running until you close it.'
	String get hint => 'A new session has all of them. Programs running here keep running until you close it.';

	/// en: 'Open a new session'
	String get newSession => 'Open a new session';
}

// Path: proFeature
class Translations$proFeature$en {
	Translations$proFeature$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Notifications with Termphin closed'
	String get notificationsTitle => 'Notifications with Termphin closed';

	/// en: 'Termphin tells you when a command finishes or a program needs you. With Pro this reaches you even with the session detached and Termphin closed, through a relay that keeps nothing.'
	String get notificationsBody => 'Termphin tells you when a command finishes or a program needs you. With Pro this reaches you even with the session detached and Termphin closed, through a relay that keeps nothing.';

	/// en: 'Know when a command finishes'
	String get commandsTitle => 'Know when a command finishes';

	/// en: 'Start a build, a backup or an update and put the phone away. When it ends you get its name, the server and how long it took - even with the session detached and Termphin closed, through a relay that keeps nothing.'
	String get commandsBody => 'Start a build, a backup or an update and put the phone away. When it ends you get its name, the server and how long it took - even with the session detached and Termphin closed, through a relay that keeps nothing.';

	/// en: 'See Pro'
	String get seePro => 'See Pro';

	/// en: 'Your machines, live'
	String get liveTitle => 'Your machines, live';

	/// en: 'See which machines are online and which sessions are open, working or waiting for you, without connecting. The session list is encrypted on your server and opened only on your devices.'
	String get liveBody => 'See which machines are online and which sessions are open, working or waiting for you, without connecting. The session list is encrypted on your server and opened only on your devices.';

	/// en: 'Know what your AI agent needs'
	String get aiAgentsTitle => 'Know what your AI agent needs';

	/// en: 'Claude Code, Codex and other AI coding agents tell Termphin when they need your permission, have a question or are done - with what they said and what is still running. Your sessions list shows it too. Nothing to set up on the server.'
	String get aiAgentsBody => 'Claude Code, Codex and other AI coding agents tell Termphin when they need your permission, have a question or are done - with what they said and what is still running. Your sessions list shows it too. Nothing to set up on the server.';

	/// en: 'How it works'
	String get howItWorks => 'How it works';
}

// Path: proDemo
class Translations$proDemo$en {
	Translations$proDemo$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'A locked phone with notifications from servers arriving: an agent waiting for you, a deploy and a backup finished'
	String get notifications => 'A locked phone with notifications from servers arriving: an agent waiting for you, a deploy and a backup finished';

	/// en: 'A locked phone with notifications from servers arriving: a backup finished, then a deploy'
	String get commands => 'A locked phone with notifications from servers arriving: a backup finished, then a deploy';

	/// en: 'Termphin's home screen: machines online, with their sessions working and waiting'
	String get liveScreenshot => 'Termphin\'s home screen: machines online, with their sessions working and waiting';
}

// Path: proHub
class Translations$proHub$en {
	Translations$proHub$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Termphin Pro'
	String get title => 'Termphin Pro';

	/// en: 'Termphin Pro'
	String get row => 'Termphin Pro';

	/// en: 'Notifications, live status and sync'
	String get rowSubtitle => 'Notifications, live status and sync';

	/// en: 'Active'
	String get active => 'Active';
}

// Path: proWelcome
class Translations$proWelcome$en {
	Translations$proWelcome$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Welcome to Pro'
	String get title => 'Welcome to Pro';

	/// en: 'Thank you for backing Termphin. Here is everything that is now yours.'
	String get body => 'Thank you for backing Termphin. Here is everything that is now yours.';

	/// en: 'Set it up'
	String get setUp => 'Set it up';

	/// en: 'Later'
	String get later => 'Later';
}

// Path: legalUpdate
class Translations$legalUpdate$en {
	Translations$legalUpdate$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Our terms and privacy policy have changed'
	String get title => 'Our terms and privacy policy have changed';

	/// en: 'Got it'
	String get gotIt => 'Got it';
}

// Path: updates
class Translations$updates$en {
	Translations$updates$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Termphin is up to date.'
	String get upToDate => 'Termphin is up to date.';

	/// en: 'Could not check for updates.'
	String get checkFailed => 'Could not check for updates.';

	/// en: 'Update available'
	String get availableTitle => 'Update available';

	/// en: 'Termphin {version} (build {build}) is available. Download and install it now?'
	String availableMessage({required Object version, required Object build}) => 'Termphin ${version} (build ${build}) is available. Download and install it now?';

	/// en: 'Update'
	String get install => 'Update';

	/// en: 'Downloading update'
	String get downloadingTitle => 'Downloading update';

	/// en: 'Downloading Termphin {version}…'
	String downloading({required Object version}) => 'Downloading Termphin ${version}…';

	/// en: 'Verifying signature…'
	String get verifying => 'Verifying signature…';

	/// en: '{received} / {total} MB ({percent}%)'
	String progressBytes({required Object received, required Object total, required Object percent}) => '${received} / ${total} MB (${percent}%)';

	/// en: '{received} MB'
	String progressUnknown({required Object received}) => '${received} MB';

	/// en: 'Could not install the update.'
	String get installFailed => 'Could not install the update.';

	/// en: 'Update installed'
	String get readyTitle => 'Update installed';

	/// en: 'Termphin {version} is ready. Restart now to use the new version?'
	String readyMessage({required Object version}) => 'Termphin ${version} is ready. Restart now to use the new version?';

	/// en: 'Restart'
	String get restartNow => 'Restart';

	/// en: 'Later'
	String get later => 'Later';

	/// en: 'Update to {version}'
	String statusBarAvailable({required Object version}) => 'Update to ${version}';

	/// en: 'v{version} ({build})'
	String versionLabel({required Object version, required Object build}) => 'v${version} (${build})';
}

// Path: certificates
class Translations$certificates$en {
	Translations$certificates$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Certificate'
	String get title => 'Certificate';

	/// en: 'Add certificate'
	String get add => 'Add certificate';

	/// en: 'For servers that trust your certificate authority.'
	String get addHint => 'For servers that trust your certificate authority.';

	/// en: 'For a key you already have here.'
	String get addHintStored => 'For a key you already have here.';

	/// en: 'Replace certificate'
	String get replace => 'Replace certificate';

	/// en: 'Remove certificate'
	String get remove => 'Remove certificate';

	/// en: 'Remove certificate?'
	String get removeTitle => 'Remove certificate?';

	/// en: 'Servers that only trust the certificate will stop letting this key in.'
	String get removeConfirm => 'Servers that only trust the certificate will stop letting this key in.';

	/// en: 'Name'
	String get name => 'Name';

	/// en: 'Principals'
	String get principals => 'Principals';

	/// en: 'Any user'
	String get anyone => 'Any user';

	/// en: 'Valid until'
	String get validUntil => 'Valid until';

	/// en: 'Valid from'
	String get validFrom => 'Valid from';

	/// en: 'Expired'
	String get expired => 'Expired';

	/// en: 'Never expires'
	String get noEnd => 'Never expires';

	/// en: '(one) {{n} day left} (other) {{n} days left}'
	String daysLeft({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} day left',
		other: '${n} days left',
	);

	/// en: '(one) {{n} hour left} (other) {{n} hours left}'
	String hoursLeft({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} hour left',
		other: '${n} hours left',
	);

	/// en: '(one) {{n} minute left} (other) {{n} minutes left}'
	String minutesLeft({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} minute left',
		other: '${n} minutes left',
	);

	/// en: 'Certificate, {left}'
	String statusLeft({required Object left}) => 'Certificate, ${left}';

	/// en: 'Certificate expired'
	String get statusExpired => 'Certificate expired';

	/// en: 'Certificate not valid yet'
	String get statusNotYet => 'Certificate not valid yet';

	/// en: 'The *-cert.pub file your certificate authority made from your public key. Termphin finds the key it belongs to.'
	String get sheetAbout => 'The *-cert.pub file your certificate authority made from your public key. Termphin finds the key it belongs to.';

	/// en: 'Choose file'
	String get chooseFile => 'Choose file';

	/// en: 'The clipboard is empty.'
	String get clipboardEmpty => 'The clipboard is empty.';

	/// en: 'ssh-ed25519-cert-v01@openssh.com AAAA…'
	String get fieldHint => 'ssh-ed25519-cert-v01@openssh.com AAAA…';

	/// en: 'For the key "{name}".'
	String forKey({required Object name}) => 'For the key "${name}".';

	/// en: 'Replaces the certificate of the key "{name}".'
	String replaces({required Object name}) => 'Replaces the certificate of the key "${name}".';

	/// en: 'For the key "{name}". It comes from another authority, so the certificate already there stays.'
	String besides({required Object name}) => 'For the key "${name}". It comes from another authority, so the certificate already there stays.';

	/// en: 'It will be added together with the key you import.'
	String get waitsForKey => 'It will be added together with the key you import.';

	/// en: 'No key here belongs to this certificate. Import its key first.'
	String get noKey => 'No key here belongs to this certificate. Import its key first.';

	/// en: 'This certificate was made for another key.'
	String get otherKey => 'This certificate was made for another key.';

	/// en: 'The key is imported, but the certificate was made for another key and was left out.'
	String get importOtherKey => 'The key is imported, but the certificate was made for another key and was left out.';

	/// en: 'Certificate added to "{name}".'
	String added({required Object name}) => 'Certificate added to "${name}".';

	/// en: 'This is not a certificate Termphin can read.'
	String get problemUnreadable => 'This is not a certificate Termphin can read.';

	/// en: 'This is a private key. Add it as a key instead.'
	String get problemPrivateKey => 'This is a private key. Add it as a key instead.';

	/// en: 'This is the public key before signing. Your certificate authority turns it into a certificate.'
	String get problemPublicKey => 'This is the public key before signing. Your certificate authority turns it into a certificate.';

	/// en: 'This certificate is for a server, not for signing in.'
	String get problemHost => 'This certificate is for a server, not for signing in.';

	/// en: 'Termphin cannot sign in with a certificate for this type of key yet.'
	String get problemUnsupported => 'Termphin cannot sign in with a certificate for this type of key yet.';
}

// Path: passwords
class Translations$passwords$en {
	Translations$passwords$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Saved passwords'
	String get title => 'Saved passwords';

	/// en: 'New password'
	String get newTitle => 'New password';

	/// en: 'Edit password'
	String get editTitle => 'Edit password';

	/// en: 'Name'
	String get nameLabel => 'Name';

	/// en: 'sudo on prod'
	String get nameHint => 'sudo on prod';

	/// en: 'Password'
	String get secretLabel => 'Password';

	/// en: 'Use on these machines'
	String get machinesTitle => 'Use on these machines';

	/// en: 'No machines yet.'
	String get noMachines => 'No machines yet.';

	/// en: 'On {names}'
	String usedOn({required Object names}) => 'On ${names}';

	/// en: 'Delete password?'
	String get deleteTitle => 'Delete password?';

	/// en: '"{name}" will be deleted here and on every device that syncs with this one.'
	String deleteConfirm({required Object name}) => '"${name}" will be deleted here and on every device that syncs with this one.';

	/// en: 'Password deleted'
	String get deleted => 'Password deleted';

	/// en: 'Use a saved password'
	String get confirmReason => 'Use a saved password';

	/// en: 'Use which password?'
	String get pickTitle => 'Use which password?';

	/// en: 'Use a saved password'
	String get useSaved => 'Use a saved password';

	/// en: 'Saved password'
	String get linkedSubtitle => 'Saved password';

	/// en: 'Type a password instead'
	String get unlink => 'Type a password instead';

	/// en: 'Password'
	String get typeLabel => 'Password';

	/// en: 'Signs in to a machine, or is typed when sudo asks'
	String get typeSubtitle => 'Signs in to a machine, or is typed when sudo asks';

	/// en: 'Password'
	String get badge => 'Password';

	/// en: 'Set a PIN for saved passwords'
	String get unprotectedTitle => 'Set a PIN for saved passwords';

	/// en: 'Without a PIN in Termphin, anyone using this device can type or see them. The PIN locks Termphin too.'
	String get unprotectedBody => 'Without a PIN in Termphin, anyone using this device can type or see them. The PIN locks Termphin too.';
}

// Path: terminal.control
class Translations$terminal$control$en {
	Translations$terminal$control$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: '{device} is in control'
	String heldBy({required Object device}) => '${device} is in control';

	/// en: 'Another device is in control'
	String get heldElsewhere => 'Another device is in control';

	/// en: 'Take control'
	String get take => 'Take control';

	/// en: 'Show the whole terminal'
	String get showAll => 'Show the whole terminal';
}

// Path: sftp.errors
class Translations$sftp$errors$en {
	Translations$sftp$errors$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'File or directory not found.'
	String get notFound => 'File or directory not found.';

	/// en: 'Permission denied. You don't have access to this file or directory.'
	String get permissionDenied => 'Permission denied. You don\'t have access to this file or directory.';

	/// en: 'Operation failed. The server may be low on disk space or the file may be locked.'
	String get failure => 'Operation failed. The server may be low on disk space or the file may be locked.';

	/// en: 'Connection to the server was lost.'
	String get connectionLost => 'Connection to the server was lost.';

	/// en: 'Not enough disk space.'
	String get diskFull => 'Not enough disk space.';

	/// en: 'File is locked or in use.'
	String get fileLocked => 'File is locked or in use.';

	/// en: 'Network error. Check your connection.'
	String get networkError => 'Network error. Check your connection.';

	/// en: 'Operation timed out.'
	String get timeout => 'Operation timed out.';

	/// en: 'Failed to save file locally.'
	String get localWriteError => 'Failed to save file locally.';

	/// en: 'Failed to read local file for upload.'
	String get uploadReadError => 'Failed to read local file for upload.';

	/// en: 'Operation cancelled.'
	String get cancelled => 'Operation cancelled.';

	/// en: 'Stopped while Termphin was in the background. Start it again.'
	String get interrupted => 'Stopped while Termphin was in the background. Start it again.';

	/// en: 'Operation failed: {error}'
	String generic({required Object error}) => 'Operation failed: ${error}';

	/// en: 'This server only allows file transfers and runs no commands, so it cannot do this.'
	String get noShell => 'This server only allows file transfers and runs no commands, so it cannot do this.';

	/// en: 'Something with this name is already there.'
	String get alreadyExists => 'Something with this name is already there.';
}

// Path: sftp.queue
class Translations$sftp$queue$en {
	Translations$sftp$queue$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Show transfers'
	String get show => 'Show transfers';

	/// en: 'Hide transfers'
	String get hide => 'Hide transfers';

	/// en: 'Waiting'
	String get waiting => 'Waiting';

	/// en: 'Cancelling…'
	String get cancelling => 'Cancelling…';

	/// en: 'Cancelled'
	String get cancelled => 'Cancelled';

	/// en: 'Copying on the server'
	String get copying => 'Copying on the server';

	/// en: 'Moving on the server'
	String get moving => 'Moving on the server';

	/// en: '{position} of {count}'
	String position({required Object position, required Object count}) => '${position} of ${count}';

	/// en: '{count} failed - open to see why'
	String failedCount({required Object count}) => '${count} failed - open to see why';

	/// en: 'Clear'
	String get clearFinished => 'Clear';

	/// en: '{count} items'
	String items({required Object count}) => '${count} items';

	/// en: 'Uploading'
	String get uploading => 'Uploading';

	/// en: 'Downloading'
	String get downloading => 'Downloading';

	/// en: 'Copying'
	String get copyingTitle => 'Copying';

	/// en: 'Moving'
	String get movingTitle => 'Moving';

	/// en: 'Deleting'
	String get deletingTitle => 'Deleting';

	/// en: 'Deleting on the server'
	String get deleting => 'Deleting on the server';

	/// en: '{count} deleted'
	String deletedCount({required Object count}) => '${count} deleted';

	/// en: 'Extracting'
	String get extractingTitle => 'Extracting';

	/// en: 'Extracting on the server'
	String get extracting => 'Extracting on the server';

	/// en: 'Compressing'
	String get compressingTitle => 'Compressing';

	/// en: 'Compressing on the server'
	String get compressing => 'Compressing on the server';
}

// Path: sftp.properties
class Translations$sftp$properties$en {
	Translations$sftp$properties$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Folder'
	String get kindFolder => 'Folder';

	/// en: 'File'
	String get kindFile => 'File';

	/// en: 'Link'
	String get kindLink => 'Link';

	/// en: 'Location'
	String get location => 'Location';

	/// en: 'Size'
	String get size => 'Size';

	/// en: 'Modified'
	String get modified => 'Modified';

	/// en: 'Owner'
	String get owner => 'Owner';

	/// en: 'Group'
	String get group => 'Group';

	/// en: 'Links to'
	String get linksTo => 'Links to';

	/// en: 'Counting…'
	String get measuring => 'Counting…';

	/// en: 'Could not count it'
	String get unknownSize => 'Could not count it';

	/// en: 'Permissions'
	String get permissions => 'Permissions';

	/// en: 'Read'
	String get read => 'Read';

	/// en: 'Write'
	String get write => 'Write';

	/// en: 'Run'
	String get execute => 'Run';

	/// en: 'Open'
	String get enter => 'Open';

	/// en: 'Owner'
	String get ownerCan => 'Owner';

	/// en: 'Group'
	String get groupCan => 'Group';

	/// en: 'Everyone'
	String get everyoneCan => 'Everyone';

	/// en: 'Apply to everything inside'
	String get applyInside => 'Apply to everything inside';

	/// en: 'Files that are not programs do not become ones.'
	String get applyInsideHint => 'Files that are not programs do not become ones.';

	/// en: 'Save permissions'
	String get save => 'Save permissions';

	/// en: 'Permissions changed'
	String get saved => 'Permissions changed';
}

// Path: editor.keys
class Translations$editor$keys$en {
	Translations$editor$keys$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Undo'
	String get undo => 'Undo';

	/// en: 'Redo'
	String get redo => 'Redo';

	/// en: 'Indent'
	String get tab => 'Indent';

	/// en: 'Outdent'
	String get outdent => 'Outdent';

	/// en: 'Left'
	String get left => 'Left';

	/// en: 'Right'
	String get right => 'Right';

	/// en: 'Up'
	String get up => 'Up';

	/// en: 'Down'
	String get down => 'Down';

	/// en: 'Start of line'
	String get lineStart => 'Start of line';

	/// en: 'End of line'
	String get lineEnd => 'End of line';
}

// Path: editor.root
class Translations$editor$root$en {
	Translations$editor$root$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'root'
	String get badge => 'root';

	/// en: 'Save as root?'
	String get saveTitle => 'Save as root?';

	/// en: 'This account may not change {name}. It can be saved with sudo; the owner and permissions stay as they are.'
	String saveBody({required Object name}) => 'This account may not change ${name}. It can be saved with sudo; the owner and permissions stay as they are.';

	/// en: 'Save as root'
	String get save => 'Save as root';

	/// en: 'Open as root'
	String get open => 'Open as root';

	/// en: 'Password for sudo'
	String get passwordTitle => 'Password for sudo';

	/// en: 'Password'
	String get passwordLabel => 'Password';

	/// en: 'That password was not accepted.'
	String get passwordWrong => 'That password was not accepted.';
}

// Path: settings.notificationsDemo
class Translations$settings$notificationsDemo$en {
	Translations$settings$notificationsDemo$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Termphin · now'
	String get appLine => 'Termphin · now';

	/// en: 'cargo build finished'
	String get finishedTitle => 'cargo build finished';

	/// en: 'Finished release target in 41s'
	String get finishedBody => 'Finished release target in 41s';

	/// en: 'claude is waiting for you'
	String get waitingTitle => 'claude is waiting for you';

	/// en: 'Do you want to make this edit? (y/n)'
	String get waitingBody => 'Do you want to make this edit? (y/n)';

	/// en: 'npm test finished'
	String get testsTitle => 'npm test finished';

	/// en: 'Tests: 128 passed, 128 total'
	String get testsBody => 'Tests: 128 passed, 128 total';
}

// Path: settings.searchKeywords
class Translations$settings$searchKeywords$en {
	Translations$settings$searchKeywords$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'dark light mode colours colors'
	String get themeMode => 'dark light mode colours colors';

	/// en: 'font size colour color scheme cursor line height theme scrollback history lines buffer performance'
	String get terminalAppearance => 'font size colour color scheme cursor line height theme scrollback history lines buffer performance';

	/// en: 'keys keyboard esc ctrl tab arrows'
	String get keyToolbar => 'keys keyboard esc ctrl tab arrows';

	/// en: 'palette shortcuts buttons'
	String get actionDock => 'palette shortcuts buttons';

	/// en: 'tab strip position'
	String get tabsAtBottom => 'tab strip position';

	/// en: 'autocomplete completion suggest'
	String get commandSuggestions => 'autocomplete completion suggest';

	/// en: 'ai claude codex swipe autocorrect suggestions dictation typing'
	String get agentKeyboard => 'ai claude codex swipe autocorrect suggestions dictation typing';

	/// en: 'tui mouse keyboard tap toggle clickable'
	String get mouseKeyboardGuard => 'tui mouse keyboard tap toggle clickable';

	/// en: 'upload paste path'
	String get fastUpload => 'upload paste path';

	/// en: 'save location downloads'
	String get downloadFolder => 'save location downloads';

	/// en: 'editor code font'
	String get textEditor => 'editor code font';

	/// en: 'agent persistent sessions tmux screen reconnect'
	String get remoteAgentToggle => 'agent persistent sessions tmux screen reconnect';

	/// en: 'battery background optimization'
	String get batteryUnrestricted => 'battery background optimization';

	/// en: 'permission allow sound banners lock screen'
	String get notificationsPermission => 'permission allow sound banners lock screen';

	/// en: 'password passcode code lock'
	String get pinLock => 'password passcode code lock';

	/// en: 'fingerprint face unlock'
	String get biometricUnlock => 'fingerprint face unlock';

	/// en: 'host keys fingerprints trust'
	String get knownHosts => 'host keys fingerprints trust';

	/// en: 'hide screenshots privacy'
	String get anonymize => 'hide screenshots privacy';

	/// en: 'tracking telemetry crash reports'
	String get analyticsToggle => 'tracking telemetry crash reports';

	/// en: 'backup restore export import json'
	String get backup => 'backup restore export import json';

	/// en: 'community subreddit forum'
	String get reddit => 'community subreddit forum';

	/// en: 'email contact'
	String get sendFeedback => 'email contact';

	/// en: 'bug issue problem'
	String get reportBug => 'bug issue problem';

	/// en: 'open source licences'
	String get licenses => 'open source licences';
}

// Path: connection.quality
class Translations$connection$quality$en {
	Translations$connection$quality$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: '(one) {{n} key waiting to send} (other) {{n} keys waiting to send}'
	String queued({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} key waiting to send',
		other: '${n} keys waiting to send',
	);

	/// en: 'No reply for {seconds}s'
	String unresponsive({required Object seconds}) => 'No reply for ${seconds}s';

	/// en: 'Slow connection · {ms} ms'
	String slow({required Object ms}) => 'Slow connection · ${ms} ms';

	/// en: 'Connection log'
	String get openDetails => 'Connection log';
}

// Path: connection.errors
class Translations$connection$errors$en {
	Translations$connection$errors$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'The server did not answer. Check the address and port.'
	String get hostUnreachable => 'The server did not answer. Check the address and port.';

	/// en: 'This machine is on the network you're connected to, which Termphin doesn't have permission to reach yet.'
	String get localNetworkBlocked => 'This machine is on the network you\'re connected to, which Termphin doesn\'t have permission to reach yet.';

	/// en: 'Nothing answered at this address. It is on the network you're connected to, so either the machine is off or Termphin does not have permission to reach it.'
	String get localNetworkUnverified => 'Nothing answered at this address. It is on the network you\'re connected to, so either the machine is off or Termphin does not have permission to reach it.';

	/// en: 'The server stopped answering.'
	String get timeout => 'The server stopped answering.';

	/// en: 'The connection closed before sign-in finished.'
	String get handshakeDropped => 'The connection closed before sign-in finished.';

	/// en: 'You're offline. This connects by itself once you're back online.'
	String get offline => 'You\'re offline. This connects by itself once you\'re back online.';

	/// en: 'Wrong username or password.'
	String get authFailedPassword => 'Wrong username or password.';

	/// en: 'The server did not accept this key. Check the username, and that the key is authorised on the server.'
	String get authFailedKey => 'The server did not accept this key. Check the username, and that the key is authorised on the server.';

	/// en: 'The server did not accept the password or code you typed.'
	String get answerRefused => 'The server did not accept the password or code you typed.';

	/// en: 'This server is too old for RSA keys: it only takes the outdated kind of signature. Use an Ed25519 or ECDSA key here, or update the server.'
	String get rsaKeyOldServer => 'This server is too old for RSA keys: it only takes the outdated kind of signature. Use an Ed25519 or ECDSA key here, or update the server.';

	/// en: 'You did not accept the server's key. Nothing was sent.'
	String get hostKeyRejected => 'You did not accept the server\'s key. Nothing was sent.';

	/// en: 'This server's key has changed. Remove the old one in Settings → Known hosts if that was expected.'
	String get hostKeyMismatch => 'This server\'s key has changed. Remove the old one in Settings → Known hosts if that was expected.';

	/// en: 'This machine's key is gone from the key manager.'
	String get keyMissing => 'This machine\'s key is gone from the key manager.';

	/// en: 'Wrong passphrase for this key.'
	String get keyPassphrase => 'Wrong passphrase for this key.';

	/// en: 'This key could not be read.'
	String get keyInvalid => 'This key could not be read.';

	/// en: 'This key's certificate has expired. Replace it with a new one to sign in.'
	String get certificateExpired => 'This key\'s certificate has expired. Replace it with a new one to sign in.';

	/// en: 'The jump host connection failed.'
	String get jumpHost => 'The jump host connection failed.';

	/// en: 'This machine's jump host is not set up right.'
	String get jumpHostConfig => 'This machine\'s jump host is not set up right.';
}

// Path: account.live
class Translations$account$live$en {
	Translations$account$live$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Live status'
	String get title => 'Live status';

	/// en: 'Online machines and what their sessions are doing, without connecting. Turned on machine by machine.'
	String get subtitle => 'Online machines and what their sessions are doing, without connecting. Turned on machine by machine.';

	/// en: 'Online machines and live sessions, without connecting'
	String get proHint => 'Online machines and live sessions, without connecting';
}

// Path: account.browser
class Translations$account$browser$en {
	Translations$account$browser$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Sign in on your account page in the browser, with Google, GitHub, Apple or email, then type the code shown here.'
	String get intro => 'Sign in on your account page in the browser, with Google, GitHub, Apple or email, then type the code shown here.';

	/// en: 'Sign in with your browser'
	String get start => 'Sign in with your browser';

	/// en: 'Your code'
	String get code => 'Your code';

	/// en: 'Type this code on the page in your browser and confirm it…'
	String get waiting => 'Type this code on the page in your browser and confirm it…';

	/// en: 'Open the page again'
	String get openAgain => 'Open the page again';
}

// Path: account.pro
class Translations$account$pro$en {
	Translations$account$pro$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Termphin Pro'
	String get title => 'Termphin Pro';

	/// en: 'Restore purchases'
	String get restore => 'Restore purchases';

	/// en: 'Pro cannot be bought in this build.'
	String get unavailable => 'Pro cannot be bought in this build.';

	/// en: 'Pro'
	String get badge => 'Pro';

	/// en: 'Active'
	String get activeBadge => 'Active';

	/// en: 'The purchase did not go through.'
	String get failed => 'The purchase did not go through.';

	/// en: 'Pro is on. Thank you.'
	String get thanks => 'Pro is on. Thank you.';

	/// en: 'Get Termphin Pro'
	String get offerTitle => 'Get Termphin Pro';

	/// en: 'Agent alerts, live machines and sync'
	String get offerBody => 'Agent alerts, live machines and sync';

	/// en: 'Thank you for supporting Termphin.'
	String get activeSummary => 'Thank you for supporting Termphin.';

	/// en: 'See Pro'
	String get see => 'See Pro';

	/// en: 'Manage subscription'
	String get manage => 'Manage subscription';

	/// en: 'Upgrade to Lifetime'
	String get upgradeLifetime => 'Upgrade to Lifetime';

	/// en: 'One-time purchase, no renewal'
	String get upgradeLifetimeSubtitle => 'One-time purchase, no renewal';

	/// en: 'Bought on the web'
	String get boughtOnWeb => 'Bought on the web';

	/// en: 'Manage or cancel it in your account on the web.'
	String get boughtOnWebSubtitle => 'Manage or cancel it in your account on the web.';

	/// en: 'Pro from a code'
	String get granted => 'Pro from a code';

	/// en: 'Nothing to pay or cancel.'
	String get grantedSubtitle => 'Nothing to pay or cancel.';

	/// en: 'Until {date}. Nothing to pay or cancel.'
	String grantedUntil({required Object date}) => 'Until ${date}. Nothing to pay or cancel.';

	late final Translations$account$pro$paywall$en paywall = Translations$account$pro$paywall$en.internal(_root);

	/// en: 'You already have Pro.'
	String get already => 'You already have Pro.';

	/// en: 'Get Pro on the web, or in Termphin on your phone or tablet. It works here as soon as you sign in with the same account.'
	String get getOnPhoneBody => 'Get Pro on the web, or in Termphin on your phone or tablet. It works here as soon as you sign in with the same account.';

	/// en: 'Get Pro on the web'
	String get onTheWeb => 'Get Pro on the web';

	/// en: 'Google Play'
	String get googlePlay => 'Google Play';

	/// en: 'App Store'
	String get appStore => 'App Store';
}

// Path: account.sync
class Translations$account$sync$en {
	Translations$account$sync$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Sync'
	String get title => 'Sync';

	/// en: 'Keep machines, keys, snippets and groups the same on every device, see live sessions from all of them, and open the right session from any notification. End-to-end encrypted with a passphrase only you know.'
	String get off => 'Keep machines, keys, snippets and groups the same on every device, see live sessions from all of them, and open the right session from any notification. End-to-end encrypted with a passphrase only you know.';

	/// en: 'Sync is off'
	String get needsSyncTitle => 'Sync is off';

	/// en: 'Your other devices see these sessions only with sync on.'
	String get needsSyncLive => 'Your other devices see these sessions only with sync on.';

	/// en: 'Turn on sync'
	String get turnOn => 'Turn on sync';

	/// en: 'Choose a sync passphrase'
	String get choose => 'Choose a sync passphrase';

	/// en: 'At least 8 characters. It cannot be recovered: lose it and the synced copy is lost, though your devices keep theirs.'
	String get chooseHint => 'At least 8 characters. It cannot be recovered: lose it and the synced copy is lost, though your devices keep theirs.';

	/// en: 'Repeat the passphrase'
	String get repeat => 'Repeat the passphrase';

	/// en: 'The two passphrases differ.'
	String get mismatch => 'The two passphrases differ.';

	/// en: 'Use at least 8 characters.'
	String get tooShort => 'Use at least 8 characters.';

	/// en: 'This account syncs. Enter its passphrase to bring this device in.'
	String get locked => 'This account syncs. Enter its passphrase to bring this device in.';

	/// en: 'Enter passphrase'
	String get unlock => 'Enter passphrase';

	/// en: 'Sync passphrase'
	String get passphrase => 'Sync passphrase';

	/// en: 'Sync now'
	String get syncNow => 'Sync now';

	/// en: 'Syncing…'
	String get syncing => 'Syncing…';

	/// en: 'On'
	String get onBadge => 'On';

	/// en: 'Changes sync on their own, on every device.'
	String get auto => 'Changes sync on their own, on every device.';

	/// en: 'Changes sync on their own. Last synced {time}.'
	String autoLast({required Object time}) => 'Changes sync on their own. Last synced ${time}.';

	/// en: 'The last sync did not go through. It will try again.'
	String get failedRetry => 'The last sync did not go through. It will try again.';

	/// en: 'Synced: {pulled} in, {pushed} out'
	String done({required Object pulled, required Object pushed}) => 'Synced: ${pulled} in, ${pushed} out';

	/// en: 'Stop syncing on this device'
	String get turnOff => 'Stop syncing on this device';

	/// en: 'Stop syncing on this device?'
	String get turnOffTitle => 'Stop syncing on this device?';

	/// en: 'This device forgets the passphrase and keeps what it has. The synced copy and your other devices are not touched.'
	String get turnOffMessage => 'This device forgets the passphrase and keeps what it has. The synced copy and your other devices are not touched.';

	/// en: 'Confirm your email first, then sync can be turned on.'
	String get verifyFirst => 'Confirm your email first, then sync can be turned on.';

	late final Translations$account$sync$failure$en failure = Translations$account$sync$failure$en.internal(_root);

	/// en: 'Confirming your Pro with the server…'
	String get confirming => 'Confirming your Pro with the server…';

	/// en: 'Your Pro is on, but the server has not confirmed it yet. It usually takes a few seconds.'
	String get lagging => 'Your Pro is on, but the server has not confirmed it yet. It usually takes a few seconds.';

	/// en: 'Try again'
	String get retry => 'Try again';

	/// en: 'Paused'
	String get pausedBadge => 'Paused';

	/// en: 'Sync is paused because Pro has ended. Everything stays on your devices, and the synced copy waits for you: renew Pro and it picks up where it stopped.'
	String get paused => 'Sync is paused because Pro has ended. Everything stays on your devices, and the synced copy waits for you: renew Pro and it picks up where it stopped.';

	/// en: 'Renew Pro'
	String get renew => 'Renew Pro';

	/// en: 'Delete the synced copy'
	String get deleteAll => 'Delete the synced copy';

	/// en: 'Turn sync off everywhere?'
	String get deleteAllTitle => 'Turn sync off everywhere?';

	/// en: 'This deletes the encrypted copy from the server and turns sync off on all your devices. What is on your devices stays.'
	String get deleteAllMessage => 'This deletes the encrypted copy from the server and turns sync off on all your devices. What is on your devices stays.';

	/// en: 'Delete and turn off'
	String get deleteAllConfirm => 'Delete and turn off';

	/// en: 'Sync is off everywhere, and the synced copy is deleted.'
	String get deleted => 'Sync is off everywhere, and the synced copy is deleted.';

	/// en: 'Sync was turned off from another device. Turn it on again to sync this one.'
	String get turnedOffElsewhere => 'Sync was turned off from another device. Turn it on again to sync this one.';

	/// en: 'Sync was started again with a new passphrase on another device. Enter it to bring this device in.'
	String get rekeyedElsewhere => 'Sync was started again with a new passphrase on another device. Enter it to bring this device in.';

	/// en: 'Forgot the passphrase? Start over'
	String get forgot => 'Forgot the passphrase? Start over';

	/// en: 'This device already has machines'
	String get replaceTitle => 'This device already has machines';

	/// en: 'Replace them with the ones synced to this account, or keep both?'
	String get replaceBody => 'Replace them with the ones synced to this account, or keep both?';

	/// en: 'Replace'
	String get replace => 'Replace';

	/// en: 'Deletes the machines, keys and snippets that are only on this device.'
	String get replaceHint => 'Deletes the machines, keys and snippets that are only on this device.';

	/// en: 'Keep both'
	String get keepBoth => 'Keep both';

	/// en: 'This device and the account end up with all of them.'
	String get keepBothHint => 'This device and the account end up with all of them.';
}

// Path: account.failure
class Translations$account$failure$en {
	Translations$account$failure$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'That is not an email address.'
	String get invalidEmail => 'That is not an email address.';

	/// en: 'Wrong email or password.'
	String get wrongCredentials => 'Wrong email or password.';

	/// en: 'There is already an account with this email. Sign in the way you did before.'
	String get emailInUse => 'There is already an account with this email. Sign in the way you did before.';

	/// en: 'Use a password of at least 6 characters.'
	String get weakPassword => 'Use a password of at least 6 characters.';

	/// en: 'Sign in again, then try once more.'
	String get requiresRecentLogin => 'Sign in again, then try once more.';

	/// en: 'No connection. Try again when you are online.'
	String get network => 'No connection. Try again when you are online.';

	/// en: 'Too many attempts. Wait a moment and try again.'
	String get tooManyRequests => 'Too many attempts. Wait a moment and try again.';

	/// en: 'This way of signing in is not available yet.'
	String get unavailable => 'This way of signing in is not available yet.';

	/// en: 'That did not work. Try again.'
	String get unknown => 'That did not work. Try again.';
}

// Path: account.reset
class Translations$account$reset$en {
	Translations$account$reset$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Reset your password'
	String get title => 'Reset your password';

	/// en: 'Enter the email address you signed up with, and we will send you a link to set a new password.'
	String get body => 'Enter the email address you signed up with, and we will send you a link to set a new password.';

	/// en: 'Send link'
	String get send => 'Send link';

	/// en: 'Check your inbox'
	String get sentTitle => 'Check your inbox';

	/// en: 'If an account uses {email}, a link to set a new password is on its way. It can take a minute - look in spam too.'
	String sentBody({required Object email}) => 'If an account uses ${email}, a link to set a new password is on its way. It can take a minute - look in spam too.';

	/// en: 'Send again'
	String get resend => 'Send again';

	/// en: 'Back to sign in'
	String get back => 'Back to sign in';
}

// Path: account.pro.paywall
class Translations$account$pro$paywall$en {
	Translations$account$pro$paywall$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Know when your agent needs you'
	String get tagline => 'Know when your agent needs you';

	/// en: 'Pro, without renewals'
	String get upgradeHeadline => 'Pro, without renewals';

	/// en: 'Your AI agents reach you'
	String get agentsTitle => 'Your AI agents reach you';

	/// en: 'Claude Code or Codex asks a question, wants permission or is done: you get it with what it said.'
	String get agentsBody => 'Claude Code or Codex asks a question, wants permission or is done: you get it with what it said.';

	/// en: 'Know when a command finishes'
	String get commandsTitle => 'Know when a command finishes';

	/// en: 'Builds, backups, updates: a notification when a long one ends, even with Termphin closed.'
	String get commandsBody => 'Builds, backups, updates: a notification when a long one ends, even with Termphin closed.';

	/// en: 'Your machines, live'
	String get liveTitle => 'Your machines, live';

	/// en: 'See which machines are online, which sessions are open and which one is waiting for you, without connecting.'
	String get liveBody => 'See which machines are online, which sessions are open and which one is waiting for you, without connecting.';

	/// en: 'Sync across your devices'
	String get syncTitle => 'Sync across your devices';

	/// en: 'Machines, keys, snippets and groups everywhere, end-to-end encrypted with a passphrase only you know.'
	String get syncBody => 'Machines, keys, snippets and groups everywhere, end-to-end encrypted with a passphrase only you know.';

	/// en: 'Keep Termphin going'
	String get supportTitle => 'Keep Termphin going';

	/// en: 'Everything else stays free and open source. Pro pays for the servers and the work.'
	String get supportBody => 'Everything else stays free and open source. Pro pays for the servers and the work.';

	/// en: 'Yearly'
	String get yearly => 'Yearly';

	/// en: 'Monthly'
	String get monthly => 'Monthly';

	/// en: 'Lifetime'
	String get lifetime => 'Lifetime';

	/// en: '{price} a year'
	String perYear({required Object price}) => '${price} a year';

	/// en: '{price} a month'
	String perMonth({required Object price}) => '${price} a month';

	/// en: '{price} a week'
	String perWeek({required Object price}) => '${price} a week';

	/// en: '{price} a day'
	String perDay({required Object price}) => '${price} a day';

	/// en: '{percent}% OFF'
	String saveShort({required Object percent}) => '${percent}% OFF';

	/// en: '/yr'
	String get perYearShort => '/yr';

	/// en: '/mo'
	String get perMonthShort => '/mo';

	/// en: '{price}/mo'
	String perMonthCompact({required Object price}) => '${price}/mo';

	/// en: '{price}/yr'
	String perYearCompact({required Object price}) => '${price}/yr';

	/// en: 'Billed monthly'
	String get billedMonthly => 'Billed monthly';

	/// en: 'One-time purchase'
	String get lifetimeDetail => 'One-time purchase';

	/// en: 'Continue'
	String get subscribe => 'Continue';

	/// en: 'Sign in to continue'
	String get signInFirst => 'Sign in to continue';

	/// en: 'Prices could not be loaded.'
	String get noOffers => 'Prices could not be loaded.';

	/// en: 'Sign in to see the plans and their prices in your store.'
	String get signInForPrices => 'Sign in to see the plans and their prices in your store.';

	/// en: 'Try again'
	String get retry => 'Try again';

	/// en: 'Terms'
	String get terms => 'Terms';

	/// en: 'Privacy'
	String get privacy => 'Privacy';

	/// en: 'Close'
	String get close => 'Close';

	/// en: 'Try Pro free for {days} days'
	String trialHero({required Object days}) => 'Try Pro free for ${days} days';

	/// en: 'Try free for {days} days'
	String startTrial({required Object days}) => 'Try free for ${days} days';

	/// en: 'Try free'
	String get startTrialShort => 'Try free';

	/// en: 'Free for {days} days, then {price}. Renews until you cancel.'
	String termsTrial({required Object days, required Object price}) => 'Free for ${days} days, then ${price}. Renews until you cancel.';

	/// en: '{price}, renews until you cancel.'
	String termsRenewing({required Object price}) => '${price}, renews until you cancel.';

	/// en: 'One-time purchase, no renewal.'
	String get termsLifetime => 'One-time purchase, no renewal.';

	/// en: '{intro}, then {price}. Renews until you cancel.'
	String termsIntro({required Object intro, required Object price}) => '${intro}, then ${price}. Renews until you cancel.';

	/// en: 'Free for {days} days, then {intro}, then {price}. Renews until you cancel.'
	String termsTrialIntro({required Object days, required Object intro, required Object price}) => 'Free for ${days} days, then ${intro}, then ${price}. Renews until you cancel.';

	/// en: '{price} for {duration}'
	String introFor({required Object price, required Object duration}) => '${price} for ${duration}';

	/// en: '{price} every {period} for {duration}'
	String introEvery({required Object price, required Object period, required Object duration}) => '${price} every ${period} for ${duration}';

	/// en: 'for {duration}, then {price}'
	String introThen({required Object duration, required Object price}) => 'for ${duration}, then ${price}';

	/// en: '{percent}% off your first {duration}'
	String introHero({required Object percent, required Object duration}) => '${percent}% off your first ${duration}';

	/// en: 'Normally {price}'
	String normalPrice({required Object price}) => 'Normally ${price}';

	/// en: '(one) {{n} day} (other) {{n} days}'
	String introDays({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} day',
		other: '${n} days',
	);

	/// en: '(one) {{n} week} (other) {{n} weeks}'
	String introWeeks({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} week',
		other: '${n} weeks',
	);

	/// en: '(one) {{n} month} (other) {{n} months}'
	String introMonths({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} month',
		other: '${n} months',
	);

	/// en: '(one) {{n} year} (other) {{n} years}'
	String introYears({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} year',
		other: '${n} years',
	);

	/// en: 'This does not cancel your current subscription. Cancel it in your store account so it does not renew.'
	String get upgradeKeepsSubscription => 'This does not cancel your current subscription. Cancel it in your store account so it does not renew.';

	/// en: 'No purchase to restore on this account'
	String get nothingToRestore => 'No purchase to restore on this account';
}

// Path: account.sync.failure
class Translations$account$sync$failure$en {
	Translations$account$sync$failure$en.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Wrong passphrase.'
	String get wrongPassphrase => 'Wrong passphrase.';

	/// en: 'Sync is part of Pro.'
	String get notPro => 'Sync is part of Pro.';

	/// en: 'No connection. Try again when you are online.'
	String get network => 'No connection. Try again when you are online.';

	/// en: 'Sync was turned on from another device meanwhile. Enter its passphrase.'
	String get alreadySetUp => 'Sync was turned on from another device meanwhile. Enter its passphrase.';

	/// en: 'Sync did not work. Try again.'
	String get unknown => 'Sync did not work. Try again.';

	/// en: 'Sync was turned off from another device.'
	String get turnedOff => 'Sync was turned off from another device.';

	/// en: 'Sync has a new passphrase now.'
	String get passphraseChanged => 'Sync has a new passphrase now.';
}

/// The flat map containing all translations for locale <en>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on Translations {
	dynamic _flatMapFunction(String path) {
		return switch (path) {
			'nav.home' => 'Home',
			'nav.tunnels' => 'Tunnels',
			'nav.snippets' => 'Snippets',
			'nav.keys' => 'Keys',
			'nav.settings' => 'Settings',
			'nav.collapseSidebar' => 'Collapse sidebar',
			'nav.expandSidebar' => 'Expand sidebar',
			'nav.sessions' => 'Sessions',
			'errorReports.empty' => 'No errors recorded',
			'errorReports.emptySubtitle' => 'When Termphin runs into an error, it shows up here so you can send it to us.',
			'errorReports.privacy' => 'Kept on this device only. Nothing is sent until you send it.',
			'errorReports.sendEmail' => 'Send by email',
			'errorReports.share' => 'Share',
			'errorReports.clear' => 'Clear',
			'errorReports.clearTitle' => 'Clear error reports?',
			'errorReports.clearMessage' => 'Every recorded error is removed from this device.',
			'errorReports.repeated' => ({required Object count}) => '${count} times',
			'errorReports.emailSubject' => 'Termphin error report',
			'avatar.icons.desktop' => 'Desktop',
			'avatar.icons.hardDrives' => 'Server',
			'avatar.icons.cloud' => 'Cloud',
			'avatar.icons.database' => 'Database',
			'avatar.icons.globe' => 'Globe',
			'avatar.icons.house' => 'House',
			'avatar.icons.terminal' => 'Terminal',
			'avatar.icons.robot' => 'Robot',
			'avatar.icons.lightning' => 'Lightning',
			'avatar.icons.shieldCheck' => 'Shield',
			'avatar.icons.gameController' => 'Game controller',
			'avatar.icons.cpu' => 'Processor',
			'avatar.colors.4DA3FF' => 'Blue',
			'avatar.colors.4ADE80' => 'Green',
			'avatar.colors.8B5CF6' => 'Purple',
			'avatar.colors.F59E0B' => 'Orange',
			'avatar.colors.F87171' => 'Red',
			'avatar.colors.06B6D4' => 'Cyan',
			'avatar.colors.F472B6' => 'Pink',
			'common.increase' => ({required Object name}) => 'Increase ${name}',
			'common.decrease' => ({required Object name}) => 'Decrease ${name}',
			'common.moreActions' => 'More actions',
			'common.moveUp' => 'Move up',
			'common.moveDown' => 'Move down',
			'common.remove' => 'Remove',
			'common.previous' => 'Previous',
			'common.next' => 'Next',
			'common.repeatCount' => ({required Object count}) => '×${count}',
			'common.apply' => 'Apply',
			'common.cancel' => 'Cancel',
			'common.save' => 'Save',
			'common.delete' => 'Delete',
			'common.rename' => 'Rename',
			'common.import' => 'Import',
			'common.done' => 'Done',
			'common.copy' => 'Copy',
			'common.discard' => 'Discard',
			'common.unsavedTitle' => 'Discard changes?',
			'common.unsavedMessage' => 'What you changed here is not saved yet. Leave without saving it?',
			'common.required' => 'Required',
			'common.invalid' => 'Invalid',
			'common.optional' => 'optional',
			'common.reset' => 'Reset',
			'common.edit' => 'Edit',
			'common.retry' => 'Try again',
			'common.back' => 'Back',
			'common.refresh' => 'Refresh',
			'common.showPassword' => 'Show password',
			'common.hidePassword' => 'Hide password',
			'common.close' => 'Close',
			'common.disable' => 'Disable',
			'common.name' => 'Name',
			'common.keyCopied' => 'Public key copied.',
			'common.copied' => 'Copied.',
			'common.paste' => 'Paste',
			'common.share' => 'Share',
			'common.allow' => 'Allow',
			'common.allowed' => 'Allowed',
			'common.justNow' => 'just now',
			'common.minutesAgo' => ({required Object minutes}) => '${minutes}m ago',
			'common.hoursAgo' => ({required Object hours}) => '${hours}h ago',
			'common.daysAgo' => ({required Object days}) => '${days}d ago',
			'common.duplicate' => 'Duplicate',
			'common.selectAll' => 'Select all',
			'common.clearSelection' => 'Clear selection',
			'common.clearAll' => 'Clear all',
			'common.clearSearch' => 'Clear search',
			'common.undo' => 'Undo',
			'lock.incorrectPin' => 'Incorrect PIN',
			'lock.setPin' => 'Set PIN',
			'lock.confirmPin' => 'Confirm PIN',
			'lock.pinMismatch' => 'PINs don\'t match - try again',
			'lock.authenticateReason' => 'Authenticate to open Termphin',
			'lock.enterPin' => 'Enter your PIN',
			'lock.confirmChange' => 'Change how Termphin is locked',
			'lock.checking' => 'Checking…',
			'lock.incorrectPinTriesLeft' => ({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Incorrect PIN. One more try before a short wait.', other: 'Incorrect PIN. ${count} more tries before a short wait.', ), 
			'lock.tooManyAttempts' => ({required Object time}) => 'Too many attempts. Try again in ${time}.',
			'lock.pinLengthHint' => '4 to 6 digits',
			'lock.pinLengthHintDesktop' => '4 to 6 digits - type it, Enter to go on with fewer than 6',
			'lock.pinNext' => 'Next',
			'lock.typePinHint' => 'Type your PIN',
			'profiles.machinesHeading' => 'Your machines',
			'profiles.deleteTitle' => 'Delete machine?',
			'profiles.deleteConfirm' => ({required Object name}) => 'Are you sure you want to delete "${name}"?',
			'profiles.deleted' => 'Machine deleted.',
			'profiles.keyCopied' => ({required Object name}) => 'Public key "${name}" copied.',
			'profiles.searchHint' => 'Search machines…',
			'profiles.sortRecent' => 'Recent',
			'profiles.sortAZ' => 'A-z',
			'profiles.sortZA' => 'Z-a',
			'profiles.noResults' => ({required Object query}) => 'No results for "${query}"',
			'profiles.addMachineButton' => 'Add machine',
			'profiles.addFirstMachine' => 'Add your first machine',
			'profiles.emptyMachinesTitle' => 'No machines yet',
			'profiles.emptyMachinesSubtitle' => 'Add a server you can SSH into to start your first session.',
			'profiles.moreActions' => 'More actions',
			'profiles.sortMachines' => 'Sort machines',
			'profiles.returnToSession' => ({required Object name}) => 'Return to ${name}',
			'profiles.noServerYet' => 'No server yet?',
			'profiles.onAnotherDevice' => 'Have them on another device?',
			'profiles.quickAddHint' => 'user@host',
			'profiles.quickAddTooltip' => 'Add this machine',
			'profiles.quickAddInvalid' => 'Type it the way you would after ssh, like user@server.',
			'profiles.thisComputer' => 'This computer',
			'profiles.hideThisComputer' => 'Hide this computer',
			'profiles.connectWithoutAgent' => 'Connect without agent',
			'profileForm.changeAvatar' => 'Change avatar',
			'profileForm.newTitle' => 'New machine',
			'profileForm.editTitle' => 'Edit machine',
			'profileForm.connection' => 'Connection',
			'profileForm.nameHint' => 'e.g. Production',
			'profileForm.host' => 'Host',
			'profileForm.hostHint' => '192.168.1.1',
			'profileForm.port' => 'Port',
			'profileForm.portHint' => '22',
			'profileForm.username' => 'Username',
			'profileForm.usernameHint' => 'root',
			'profileForm.authentication' => 'Authentication',
			'profileForm.noAuth' => 'No authentication',
			'profileForm.password' => 'Password',
			'profileForm.sshKey' => 'SSH key',
			'profileForm.passphrase' => 'Passphrase',
			'profileForm.enterKeyManually' => 'Enter key manually',
			'profileForm.privateKeyRequired' => 'Private key is required.',
			'profileForm.saveFailed' => ({required Object error}) => 'Could not save: ${error}',
			'profileForm.avatar' => 'Avatar',
			'profileForm.moreOptions' => 'More options',
			'profileForm.moreOptionsHint' => 'Termphin agent, fallback hosts, jump host',
			'profileForm.moreFallbacks' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} fallback host', other: '${n} fallback hosts', ), 
			'profileForm.moreJumpHost' => ({required Object name}) => 'via ${name}',
			'profileForm.moreJumpHostHidden' => 'via a jump host',
			'profileForm.moreNoAgent' => 'no agent',
			'profileForm.fallbackHosts' => 'Fallback addresses',
			'profileForm.fallbackHostsHint' => 'Tried in order if the host above doesn\'t answer, e.g. a Tailscale IP or a LAN address.',
			'profileForm.fallbackHostHint' => 'host or host:port',
			'profileForm.addFallbackHost' => 'Add address',
			'profileForm.fallbackHostsEmpty' => 'No fallback addresses yet.',
			'profileForm.mainHostFirst' => 'Always try the main address first',
			'profileForm.mainHostFirstHint' => 'Turn off to start with the address that worked last time.',
			'profileForm.fallbackHostInvalid' => 'Enter a host, optionally as host:port.',
			'profileForm.jumpHost' => 'Jump host',
			'profileForm.jumpHostHint' => 'Connect through another machine first, the way OpenSSH\'s ProxyJump does. The session with this host stays end-to-end encrypted - the jump host moves the bytes, it cannot read them.',
			'profileForm.jumpHostNone' => 'Connect directly',
			'profileForm.jumpHostNoCandidates' => 'No other machine can be used here yet.',
			'profileForm.linkPrefilled' => 'Filled in from the link. Check it before saving.',
			'profileForm.linkInvalid' => 'That link is not a valid ssh:// address.',
			'profileForm.testConnection' => 'Test connection',
			'profileForm.testingConnection' => 'Connecting… press to stop',
			'profileForm.testSucceeded' => 'It works - the server let you in.',
			'profileForm.noAuthHint' => 'The server lets anyone in with just the username. Rare - mostly test machines.',
			'profileForm.passwordHint' => 'The account\'s password on the server. The simplest way to start; it is stored encrypted on this device.',
			'profileForm.sshKeyHint' => 'A key pair: the private half stays on this device, the public half goes into ~/.ssh/authorized_keys on the server. Safer than a password, and nothing to type.',
			'profileForm.createKey' => 'Create a new key',
			'profileForm.chooseAuth' => 'Choose how to sign in to this machine.',
			'profileForm.agentTitle' => 'Termphin agent',
			'profileForm.sessionsSection' => 'Sessions',
			'profileForm.agentOn' => 'Keeps sessions alive across disconnects',
			'profileForm.agentOff' => 'Plain shell, nothing installed',
			'profileForm.agentOffEverywhere' => 'Turned off for every machine in Settings',
			'keys.title' => 'SSH keys',
			'keys.emptyTitle' => 'No SSH keys yet',
			'keys.emptySubtitle' => 'Use + to generate or import a key.',
			'keys.deleteTitle' => 'Delete key?',
			'keys.deleteConfirm' => ({required Object name}) => 'Delete "${name}"? This cannot be undone.',
			'keys.copyPublicKey' => 'Copy public key',
			'keys.copyToServer' => 'Copy key to server',
			'keys.copyToServerAbout' => ({required Object name}) => 'Adds the public half of "${name}" to ~/.ssh/authorized_keys, so the machine lets this key in. The private key stays with you.',
			'keys.copyToServerMachine' => 'Machine',
			'keys.copyToServerPickMachine' => 'Choose a machine',
			'keys.copyToServerSignIn' => 'Sign in for this copy with',
			'keys.copyToServerOwn' => 'Saved login',
			'keys.copyToServerPassword' => 'Password',
			'keys.copyToServerOtherKey' => 'Another key',
			'keys.copyToServerOwnNote' => 'The way this machine signs in now.',
			'keys.copyToServerOnceNote' => 'Used once, for this copy. Nothing about the machine changes.',
			'keys.copyToServerUnlock' => ({required Object name}) => 'Passphrase of "${name}"',
			'keys.copyToServerAction' => 'Copy key',
			'keys.copyToServerCopying' => 'Copying…',
			'keys.copyToServerNoMachines' => 'Add a machine first.',
			'keys.copyToServerAdded' => 'Key copied.',
			'keys.copyToServerPresent' => 'The key was already there.',
			'keys.copyToServerWorks' => 'Signing in with it works.',
			'keys.copyToServerRefused' => 'The machine still did not let it in: it may not accept keys, or want a second step.',
			'keys.copyToServerUnknown' => 'Signing in with it could not be checked.',
			'keys.copyToServerWindows' => 'Copying a key to a Windows machine is not supported yet. Copy the public key and add it there yourself.',
			'keys.copyToServerInvalid' => 'This key has no readable public half.',
			'keys.copyToServerFailed' => 'The machine did not save the key.',
			'keys.keyCreatedTitle' => 'Key created',
			'keys.keyCreatedInstructions' => 'Add this public key to your server\'s ~/.ssh/authorized_keys:',
			'keys.keyNameLabel' => 'Key name',
			'keys.keyNameHint' => 'e.g. my-laptop',
			'keys.privateKeyLabel' => 'Private key (PEM)',
			'keys.privateKeyHint' => '-----BEGIN OPENSSH PRIVATE KEY-----\n...',
			'keys.keyPassphraseLabel' => 'Key passphrase',
			'keys.keyPassphraseHint' => 'This key is encrypted',
			'keys.keyPassphraseNote' => 'Used only to read the key. Termphin does not store it - enter it again on the machine that uses this key.',
			'keys.selectPrivateKeyFile' => 'Choose key file',
			'keys.selectedFile' => ({required Object name}) => 'Selected: ${name}',
			'keys.keyFileTooLarge' => 'The key file is too large.',
			'keys.keyFileEmpty' => 'The selected file is empty.',
			'keys.keyFileReadFailed' => ({required Object error}) => 'Could not read key file: ${error}',
			'keys.importSuccess' => ({required Object name}) => 'Key "${name}" imported.',
			'keys.localTitle' => 'On this computer',
			'keys.localSubtitle' => 'Found in ~/.ssh and not in Termphin yet',
			'keys.localImport' => 'Import',
			'keys.localImportAll' => 'Import all',
			'keys.localEncrypted' => 'Protected by a passphrase',
			'keys.localPassphraseTitle' => ({required Object name}) => 'Passphrase for ${name}',
			'keys.localImportedCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} key imported.', other: '${n} keys imported.', ), 
			'keys.addKey' => 'Add SSH key',
			'keys.deleted' => ({required Object name}) => 'Key "${name}" deleted.',
			'keys.importFailed' => ({required Object error}) => 'Import failed: ${error}',
			'keys.importWrongPassphrase' => 'That passphrase does not open this key.',
			'keys.importPassphraseRequired' => 'This key is encrypted. Enter its passphrase to import it.',
			'keys.generateFailed' => ({required Object error}) => 'Failed to generate key: ${error}',
			'keys.newKeyTitle' => 'New key',
			'keys.editKeyTitle' => 'Edit key',
			'keys.keyTypeLabel' => 'Key type',
			'keys.keyTypeEd25519' => 'Ed25519',
			'keys.keyTypeRsa2048' => 'RSA 2048',
			'keys.keyTypeRsa4096' => 'RSA 4096',
			'keys.keyTypeImport' => 'Import existing key',
			'keys.keyTypeEd25519Subtitle' => 'Fast and modern. The right choice unless a server demands otherwise.',
			'keys.keyTypeRsa2048Subtitle' => 'Widely compatible with older servers.',
			'keys.keyTypeRsa4096Subtitle' => 'Stronger RSA, slower to generate.',
			'keys.keyTypeImportSubtitle' => 'Paste a private key or pick a file.',
			'keys.generating' => 'Generating key…',
			'keys.inUseTitle' => 'Key is in use',
			'keys.inUseBody' => ({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 machine uses this key and will stop connecting:', other: '${count} machines use this key and will stop connecting:', ), 
			'keys.deleteAnyway' => 'Delete anyway',
			'terminal.control.heldBy' => ({required Object device}) => '${device} is in control',
			'terminal.control.heldElsewhere' => 'Another device is in control',
			'terminal.control.take' => 'Take control',
			'terminal.control.showAll' => 'Show the whole terminal',
			'terminal.selectDevice' => 'Pick a machine to connect to',
			'terminal.suggestionDismiss' => 'Hide suggestion',
			'terminal.suggestionPick' => 'pick',
			'terminal.suggestionInsert' => 'insert',
			'terminal.suggestionClose' => 'close',
			'terminal.newSession' => 'New session',
			'terminal.dropToUpload' => 'Drop to upload to this server',
			'terminal.dropFoldersSkipped' => 'Folders are not uploaded by dropping. Use the file browser for them.',
			'terminal.switchToTerminal' => 'Terminal',
			'terminal.switchToSftp' => 'SFTP browser',
			'terminal.modeTerminal' => 'Terminal',
			'terminal.modeFiles' => 'Files',
			'terminal.disconnect' => 'Disconnect',
			'terminal.connectFailed' => 'Failed to connect.',
			'terminal.paste' => 'Paste',
			'terminal.openInBrowser' => 'Open in browser',
			'terminal.scrollToBottom' => 'Scroll to bottom',
			'terminal.searchDevices' => 'Search machines…',
			'terminal.noDevices' => 'No machines found',
			'terminal.remoteCopied' => 'Remote host copied to clipboard.',
			'terminal.mouseModeActive' => 'Mouse mode: tap keyboard icon to type.',
			'terminal.splitWith' => 'Split screen with…',
			'terminal.splitWithTitle' => 'Split screen with',
			'terminal.newConnection' => 'New connection',
			'terminal.unsplit' => 'Move out of split',
			'terminal.splitDivider' => 'Resize split',
			'terminal.splitLayouts' => 'Layouts',
			'terminal.splitPresetColumns' => 'Columns',
			'terminal.splitPresetRows' => 'Rows',
			'terminal.splitPresetGrid' => 'Grid',
			'terminal.splitPresetMainAndStack' => 'Main and stack',
			'terminal.splitTooSmall' => 'Not enough room to split this pane.',
			'terminal.splitLimitReached' => ({required Object count}) => 'A group can hold at most ${count} panes.',
			'terminal.plainShellTab' => 'Plain shell, without the agent: it ends when the connection drops',
			'terminal.passwordFill' => 'Enter password',
			'terminal.passwordDismiss' => 'Not now',
			'terminal.passwordPickTitle' => 'Type which password?',
			'terminal.passwordLogin' => ({required Object name}) => 'Login password of ${name}',
			'terminal.passwordLinked' => 'This machine',
			'terminal.passwordAdd' => 'Add a password',
			'sftp.deleteTitle' => 'Delete?',
			'sftp.deleteConfirm' => ({required Object filename}) => 'Are you sure you want to delete ${filename}?',
			'sftp.deleteFolderConfirm' => ({required Object filename}) => 'The folder ${filename} and everything in it will be deleted. This cannot be undone.',
			'sftp.deleteSelectedTitle' => ({required Object count}) => 'Delete ${count} items?',
			'sftp.deleteSelectedConfirm' => ({required Object count}) => 'Are you sure you want to delete ${count} selected items?',
			'sftp.deleteSelectedFoldersConfirm' => ({required Object count}) => 'The ${count} selected items will be deleted, folders with everything in them. This cannot be undone.',
			'sftp.openInEditor' => 'Open in editor',
			'sftp.download' => 'Download',
			'sftp.downloadComplete' => ({required Object filename}) => '${filename} saved',
			'sftp.transferBytes' => ({required Object done, required Object total}) => '${done} of ${total}',
			'sftp.transferRate' => ({required Object rate}) => '${rate}/s',
			'sftp.transferItemCount' => ({required Object current, required Object total}) => '${current} of ${total}',
			'sftp.transferScanning' => ({required Object count}) => 'Scanning folder… ${count} items',
			'sftp.downloadCancelled' => 'Download cancelled',
			'sftp.uploadCancelled' => 'Upload cancelled',
			'sftp.preview' => 'Preview',
			'sftp.fileTooLarge' => ({required Object size}) => 'File too large to preview (${size}).\nUse Download instead.',
			'sftp.fileTooLargeToEdit' => ({required Object size}) => 'File too large to open in the editor (${size}).\nUse Download instead.',
			'sftp.imageDecodeError' => 'Could not decode image',
			'sftp.newFolder' => 'New folder',
			'sftp.newFile' => 'New file',
			'sftp.newFolderTitle' => 'New folder',
			'sftp.newFileTitle' => 'New file',
			'sftp.folderNameHint' => 'Folder name',
			'sftp.fileNameHint' => 'File name',
			'sftp.create' => 'Create',
			'sftp.createFailed' => ({required Object error}) => 'Create failed: ${error}',
			'sftp.overwriteTitle' => 'Replace file?',
			'sftp.overwriteConfirm' => ({required Object filename}) => '${filename} already exists on the server. Replace it?',
			'sftp.overwrite' => 'Replace',
			'sftp.sortBy' => 'Sort by',
			'sftp.sortName' => 'Name',
			'sftp.sortSize' => 'Size',
			'sftp.sortModified' => 'Date modified',
			'sftp.sortDirection' => 'Reverse order',
			'sftp.selectedCount' => ({required Object count}) => '${count} selected',
			'sftp.selectAll' => 'Select all',
			'sftp.copyPath' => 'Copy path',
			'sftp.pathCopied' => 'Path copied',
			'sftp.cancel' => 'Cancel',
			'sftp.imageCounter' => ({required Object current, required Object total}) => '${current} of ${total}',
			'sftp.errors.notFound' => 'File or directory not found.',
			'sftp.errors.permissionDenied' => 'Permission denied. You don\'t have access to this file or directory.',
			'sftp.errors.failure' => 'Operation failed. The server may be low on disk space or the file may be locked.',
			'sftp.errors.connectionLost' => 'Connection to the server was lost.',
			'sftp.errors.diskFull' => 'Not enough disk space.',
			'sftp.errors.fileLocked' => 'File is locked or in use.',
			'sftp.errors.networkError' => 'Network error. Check your connection.',
			'sftp.errors.timeout' => 'Operation timed out.',
			'sftp.errors.localWriteError' => 'Failed to save file locally.',
			'sftp.errors.uploadReadError' => 'Failed to read local file for upload.',
			'sftp.errors.cancelled' => 'Operation cancelled.',
			'sftp.errors.interrupted' => 'Stopped while Termphin was in the background. Start it again.',
			'sftp.errors.generic' => ({required Object error}) => 'Operation failed: ${error}',
			'sftp.errors.noShell' => 'This server only allows file transfers and runs no commands, so it cannot do this.',
			'sftp.errors.alreadyExists' => 'Something with this name is already there.',
			'sftp.checkingFile' => 'Checking file…',
			'sftp.openAsText' => 'Open as text anyway',
			'sftp.deleteFailedCount' => ({required Object count, required Object error}) => 'Could not delete ${count} items. ${error}',
			'sftp.savedToDownloads' => ({required Object name}) => 'Saved: ${name}',
			'sftp.savedFilesToDownloads' => ({required Object count, required Object folder}) => 'Saved ${count} files to ${folder}',
			'sftp.openDownload' => 'Open',
			'sftp.shareDownload' => 'Share',
			'sftp.noAppToOpen' => 'No app on this device can open it.',
			'sftp.couldNotShare' => 'Could not share it.',
			'sftp.downloadsFolder' => 'Downloads',
			'sftp.copyTo' => 'Copy to…',
			'sftp.moveTo' => 'Move to…',
			'sftp.copyItemsTo' => ({required Object count}) => 'Copy ${count} items to',
			'sftp.moveItemsTo' => ({required Object count}) => 'Move ${count} items to',
			'sftp.copyNameTo' => ({required Object name}) => 'Copy ${name} to',
			'sftp.moveNameTo' => ({required Object name}) => 'Move ${name} to',
			'sftp.copyHere' => 'Copy here',
			'sftp.moveHere' => 'Move here',
			'sftp.recentFolders' => 'Recent',
			'sftp.editPath' => 'Edit path',
			'sftp.conflictTitle' => 'Already there',
			'sftp.conflictOne' => ({required Object name, required Object folder}) => '${name} already exists in ${folder}.',
			'sftp.conflictMany' => ({required Object count, required Object total, required Object folder}) => '${count} of ${total} items already exist in ${folder}.',
			'sftp.conflictSkip' => 'Skip',
			'sftp.conflictSkipHint' => 'What is already there stays as it is.',
			'sftp.conflictReplace' => 'Replace',
			'sftp.conflictReplaceHint' => 'What is already there is lost.',
			'sftp.conflictKeepBoth' => 'Keep both',
			'sftp.conflictKeepBothHint' => 'The new one gets a number in its name.',
			'sftp.copiedName' => ({required Object name}) => 'Copied ${name}',
			'sftp.movedName' => ({required Object name}) => 'Moved ${name}',
			'sftp.copiedCount' => ({required Object count}) => 'Copied ${count} items',
			'sftp.movedCount' => ({required Object count}) => 'Moved ${count} items',
			'sftp.skippedCount' => ({required Object count}) => '${count} skipped',
			'sftp.nothingTransferred' => 'Nothing changed - every item was skipped',
			'sftp.copyFailedCount' => ({required Object count, required Object error}) => 'Could not copy ${count} items. ${error}',
			'sftp.moveFailedCount' => ({required Object count, required Object error}) => 'Could not move ${count} items. ${error}',
			'sftp.dropToUpload' => ({required Object folder}) => 'Drop to upload to ${folder}',
			'sftp.showHidden' => 'Show hidden files',
			'sftp.parentFolder' => 'Parent folder',
			'sftp.back' => 'Back',
			'sftp.openItem' => 'Open',
			'sftp.homeFolder' => 'Home',
			'sftp.locations' => 'Locations',
			'sftp.queue.show' => 'Show transfers',
			'sftp.queue.hide' => 'Hide transfers',
			'sftp.queue.waiting' => 'Waiting',
			'sftp.queue.cancelling' => 'Cancelling…',
			'sftp.queue.cancelled' => 'Cancelled',
			'sftp.queue.copying' => 'Copying on the server',
			'sftp.queue.moving' => 'Moving on the server',
			'sftp.queue.position' => ({required Object position, required Object count}) => '${position} of ${count}',
			'sftp.queue.failedCount' => ({required Object count}) => '${count} failed - open to see why',
			'sftp.queue.clearFinished' => 'Clear',
			'sftp.queue.items' => ({required Object count}) => '${count} items',
			'sftp.queue.uploading' => 'Uploading',
			'sftp.queue.downloading' => 'Downloading',
			'sftp.queue.copyingTitle' => 'Copying',
			'sftp.queue.movingTitle' => 'Moving',
			'sftp.queue.deletingTitle' => 'Deleting',
			'sftp.queue.deleting' => 'Deleting on the server',
			'sftp.queue.deletedCount' => ({required Object count}) => '${count} deleted',
			'sftp.queue.extractingTitle' => 'Extracting',
			'sftp.queue.extracting' => 'Extracting on the server',
			'sftp.queue.compressingTitle' => 'Compressing',
			'sftp.queue.compressing' => 'Compressing on the server',
			'sftp.dragItems' => ({required Object count}) => '${count} items',
			'sftp.dropToCopyInto' => ({required Object folder}) => 'Drop to copy into ${folder}',
			'sftp.moreActions' => 'More',
			'sftp.search' => 'Search',
			'sftp.searchHint' => 'Name contains',
			'sftp.searchSubfolders' => 'Search in subfolders',
			'sftp.searchingIn' => ({required Object folder}) => 'Searching in ${folder}…',
			'sftp.searchNothingHere' => ({required Object query}) => 'Nothing here matches "${query}"',
			'sftp.searchNothing' => ({required Object folder, required Object query}) => 'Nothing in ${folder} matches "${query}"',
			'sftp.searchCount' => ({required Object count}) => '${count} found',
			'sftp.searchMore' => ({required Object count}) => 'Showing the first ${count}',
			'sftp.closeSearch' => 'Close search',
			'sftp.showInFolder' => 'Show in folder',
			'sftp.emptyFolder' => 'This folder is empty',
			'sftp.addFavorite' => 'Add to favorites',
			'sftp.removeFavorite' => 'Remove from favorites',
			'sftp.openTerminalHere' => 'Open terminal here',
			'sftp.terminalBusy' => 'A program is already running in this terminal, so the folder was not opened there.',
			'sftp.terminalFolderName' => 'This folder has characters in its name that a terminal cannot take.',
			'sftp.details' => 'Details',
			'sftp.extractHere' => 'Extract',
			'sftp.extractedTo' => ({required Object folder}) => 'Extracted to ${folder}',
			'sftp.compress' => 'Compress…',
			'sftp.compressTitle' => 'Compress',
			'sftp.compressName' => 'Archive name',
			'sftp.compressHintTar' => 'Keeps owners and permissions. Opens on Linux and Mac without extra tools.',
			'sftp.compressHintZip' => 'Opens on every computer.',
			'sftp.compressedTo' => ({required Object name}) => 'Created ${name}',
			'sftp.uploadFiles' => 'Upload files',
			'sftp.uploadFolder' => 'Upload folder',
			'sftp.uploadPhotos' => 'Upload photos',
			'sftp.uploadFolderFailed' => 'Could not read this folder.',
			'sftp.conflictMergeHint' => 'Folders are merged. Files with the same name are replaced.',
			'sftp.showEnd' => 'Show the end',
			'sftp.deleteLinkConfirm' => ({required Object filename}) => 'The link ${filename} will be deleted. What it points to stays.',
			'sftp.thisMachine' => 'This machine',
			'sftp.copiedToMachine' => ({required Object name}) => 'Copied to ${name}',
			'sftp.closeTransfersTitle' => 'Stop the transfers?',
			'sftp.closeTransfersOne' => 'A transfer is still running in this tab. Closing it stops the transfer.',
			'sftp.closeTransfersMany' => ({required Object count}) => '${count} transfers are not finished in this tab. Closing it stops them.',
			'sftp.closeTransfersConfirm' => 'Close and stop',
			'sftp.properties.kindFolder' => 'Folder',
			'sftp.properties.kindFile' => 'File',
			'sftp.properties.kindLink' => 'Link',
			'sftp.properties.location' => 'Location',
			'sftp.properties.size' => 'Size',
			'sftp.properties.modified' => 'Modified',
			'sftp.properties.owner' => 'Owner',
			'sftp.properties.group' => 'Group',
			'sftp.properties.linksTo' => 'Links to',
			'sftp.properties.measuring' => 'Counting…',
			'sftp.properties.unknownSize' => 'Could not count it',
			'sftp.properties.permissions' => 'Permissions',
			'sftp.properties.read' => 'Read',
			'sftp.properties.write' => 'Write',
			'sftp.properties.execute' => 'Run',
			'sftp.properties.enter' => 'Open',
			'sftp.properties.ownerCan' => 'Owner',
			'sftp.properties.groupCan' => 'Group',
			'sftp.properties.everyoneCan' => 'Everyone',
			'sftp.properties.applyInside' => 'Apply to everything inside',
			'sftp.properties.applyInsideHint' => 'Files that are not programs do not become ones.',
			'sftp.properties.save' => 'Save permissions',
			'sftp.properties.saved' => 'Permissions changed',
			'editor.unsavedTitle' => 'Unsaved changes',
			'editor.discardConfirm' => 'Discard changes?',
			'editor.savedSuccess' => 'File saved successfully',
			'editor.error' => ({required Object error}) => 'Error: ${error}',
			'editor.modifiedRemotelyTitle' => 'File changed on server',
			'editor.modifiedRemotelyBody' => 'This file was modified on the server since it was opened. Saving now will overwrite those changes.',
			'editor.saveAnyway' => 'Save anyway',
			'editor.notUtf8' => 'This file is not UTF-8 text. It is read-only here, because saving would damage it.',
			'editor.find' => 'Find',
			'editor.findHint' => 'Find',
			'editor.replace' => 'Replace',
			'editor.replaceHint' => 'Replace with',
			'editor.replaceAll' => 'All',
			'editor.matchCount' => ({required Object current, required Object total}) => '${current}/${total}',
			'editor.noMatches' => 'None',
			'editor.matchCase' => 'Match case',
			'editor.regex' => 'Regular expression',
			'editor.previousMatch' => 'Previous match',
			'editor.nextMatch' => 'Next match',
			'editor.closeFind' => 'Close',
			'editor.more' => 'More',
			'editor.goToLine' => 'Go to line',
			'editor.goToLineHint' => ({required Object last}) => '1 - ${last}',
			'editor.go' => 'Go',
			'editor.wordWrap' => 'Wrap lines',
			'editor.showPreview' => 'Show preview',
			'editor.showSource' => 'Edit',
			'editor.keys.undo' => 'Undo',
			'editor.keys.redo' => 'Redo',
			'editor.keys.tab' => 'Indent',
			'editor.keys.outdent' => 'Outdent',
			'editor.keys.left' => 'Left',
			'editor.keys.right' => 'Right',
			_ => null,
		} ?? switch (path) {
			'editor.keys.up' => 'Up',
			'editor.keys.down' => 'Down',
			'editor.keys.lineStart' => 'Start of line',
			'editor.keys.lineEnd' => 'End of line',
			'editor.root.badge' => 'root',
			'editor.root.saveTitle' => 'Save as root?',
			'editor.root.saveBody' => ({required Object name}) => 'This account may not change ${name}. It can be saved with sudo; the owner and permissions stay as they are.',
			'editor.root.save' => 'Save as root',
			'editor.root.open' => 'Open as root',
			'editor.root.passwordTitle' => 'Password for sudo',
			'editor.root.passwordLabel' => 'Password',
			'editor.root.passwordWrong' => 'That password was not accepted.',
			'tail.shown' => ({required Object shown, required Object total}) => 'Last ${shown} of ${total}',
			'tail.whole' => ({required Object total}) => '${total}, all of it',
			'tail.earlier' => 'Load earlier',
			'tail.follow' => 'Follow new lines',
			'tail.stopFollowing' => 'Stop following',
			'tail.empty' => 'This file is empty',
			'usage.title' => 'Disk usage',
			'usage.free' => ({required Object size}) => '${size} free',
			'usage.used' => ({required Object used, required Object total}) => '${used} of ${total} used',
			'usage.unknownDisk' => 'This server does not say how full its disk is.',
			'document.large' => ({required Object size}) => 'This file is ${size}',
			'document.largeHint' => 'It has to come over whole before it can be shown.',
			'document.load' => 'Load it',
			'document.loading' => 'Loading',
			'document.openedOutside' => 'Opened in another app',
			'document.openAgain' => 'Open again',
			'document.noApp' => 'No app on this computer opens this file.',
			'document.locked' => 'This PDF is locked with a password.',
			'document.damaged' => 'This PDF cannot be read.',
			'document.cannotPlay' => 'This file cannot be played here. Download it and open it in another app.',
			'document.page' => ({required Object page, required Object pages}) => '${page} of ${pages}',
			'settings.title' => 'Settings',
			'settings.groupMachines' => 'Machines and sessions',
			'settings.groupApp' => 'App',
			'settings.groupSupport' => 'Support',
			'settings.themeMode' => 'Theme',
			'settings.themeModeSystem' => 'System',
			'settings.themeModeLight' => 'Light',
			'settings.themeModeDark' => 'Dark',
			'settings.terminal' => 'Terminal',
			'settings.terminalAppearance' => 'Terminal appearance',
			'settings.terminalNavSubtitle' => 'Colors, font, cursor and scrollback',
			'settings.terminalStyle' => 'Style',
			'settings.terminalBehavior' => 'Behavior',
			'settings.colorScheme' => 'Color scheme',
			'settings.font' => 'Font',
			'settings.fontSize' => 'Font size',
			'settings.lineHeight' => 'Line height',
			'settings.sidePadding' => 'Side padding',
			'settings.cursor' => 'Cursor',
			'settings.cursorBlock' => 'Block',
			'settings.cursorUnderline' => 'Underline',
			'settings.cursorBar' => 'Bar',
			'settings.cursorBlink' => 'Blink',
			'settings.predictiveEcho' => 'Predictive echo',
			'settings.predictiveEchoSubtitle' => 'Show typing instantly on slow connections',
			'settings.scrollback' => 'Scrollback',
			'settings.scrollbackLines' => ({required Object n}) => '${n} lines',
			'settings.scrollbackSubtitle' => 'How far back a session keeps its output. Fewer lines are lighter on a slow device. Applies to sessions opened or reconnected from now on.',
			'settings.notificationsRowSubtitle' => 'Commands, agents and servers',
			'settings.notificationsDemo.appLine' => 'Termphin · now',
			'settings.notificationsDemo.finishedTitle' => 'cargo build finished',
			'settings.notificationsDemo.finishedBody' => 'Finished release target in 41s',
			'settings.notificationsDemo.waitingTitle' => 'claude is waiting for you',
			'settings.notificationsDemo.waitingBody' => 'Do you want to make this edit? (y/n)',
			'settings.notificationsDemo.testsTitle' => 'npm test finished',
			'settings.notificationsDemo.testsBody' => 'Tests: 128 passed, 128 total',
			'settings.commandNotifications' => 'Commands and agents',
			'settings.commandNotificationsSubtitle' => 'When one finishes or needs you',
			'settings.notificationsBlocked' => 'Notifications are turned off for Termphin, so none of these reach you.',
			'settings.notificationsBlockedAction' => 'Allow notifications',
			'settings.iosNotificationsNote' => 'On iPhone, iOS pauses Termphin a moment after you switch away, so these notifications come only while it is open. To hear from your servers in the background, turn on “Notify me anywhere”.',
			'settings.noticeLines' => 'Quote the last line',
			'settings.noticeLinesSubtitle' => 'Shows what the command printed last',
			'settings.searchHint' => 'Search settings',
			'settings.searchEmpty' => ({required Object query}) => 'Nothing in Settings matches “${query}”',
			'settings.searchKeywords.themeMode' => 'dark light mode colours colors',
			'settings.searchKeywords.terminalAppearance' => 'font size colour color scheme cursor line height theme scrollback history lines buffer performance',
			'settings.searchKeywords.keyToolbar' => 'keys keyboard esc ctrl tab arrows',
			'settings.searchKeywords.actionDock' => 'palette shortcuts buttons',
			'settings.searchKeywords.tabsAtBottom' => 'tab strip position',
			'settings.searchKeywords.commandSuggestions' => 'autocomplete completion suggest',
			'settings.searchKeywords.agentKeyboard' => 'ai claude codex swipe autocorrect suggestions dictation typing',
			'settings.searchKeywords.mouseKeyboardGuard' => 'tui mouse keyboard tap toggle clickable',
			'settings.searchKeywords.fastUpload' => 'upload paste path',
			'settings.searchKeywords.downloadFolder' => 'save location downloads',
			'settings.searchKeywords.textEditor' => 'editor code font',
			'settings.searchKeywords.remoteAgentToggle' => 'agent persistent sessions tmux screen reconnect',
			'settings.searchKeywords.batteryUnrestricted' => 'battery background optimization',
			'settings.searchKeywords.notificationsPermission' => 'permission allow sound banners lock screen',
			'settings.searchKeywords.pinLock' => 'password passcode code lock',
			'settings.searchKeywords.biometricUnlock' => 'fingerprint face unlock',
			'settings.searchKeywords.knownHosts' => 'host keys fingerprints trust',
			'settings.searchKeywords.anonymize' => 'hide screenshots privacy',
			'settings.searchKeywords.analyticsToggle' => 'tracking telemetry crash reports',
			'settings.searchKeywords.backup' => 'backup restore export import json',
			'settings.searchKeywords.reddit' => 'community subreddit forum',
			'settings.searchKeywords.sendFeedback' => 'email contact',
			'settings.searchKeywords.reportBug' => 'bug issue problem',
			'settings.searchKeywords.licenses' => 'open source licences',
			'settings.terminalRowSubtitle' => 'Look, key toolbar, dock and tabs',
			'settings.terminalRowSubtitleDesktop' => 'Look, tabs, split screen and keyboard shortcuts',
			'settings.filesRow' => 'Files',
			'settings.filesTransfers' => 'Transfers',
			'settings.filesBrowser' => 'Browser and editor',
			'settings.filesRowSubtitle' => 'Downloads and the text editor',
			'settings.connectionRowSubtitle' => 'Agent, background, permissions',
			'settings.connectionRowSubtitleDesktop' => 'The Termphin agent and what it runs on your servers',
			'settings.privacySecurity' => 'Privacy & security',
			'settings.privacySecurityRowSubtitle' => 'PIN lock, known hosts, analytics',
			'settings.helpFeedback' => 'Help & feedback',
			'settings.helpFeedbackRowSubtitle' => 'Manual, feedback, bug reports',
			'settings.aboutTermphin' => 'About Termphin',
			'settings.aboutRowSubtitle' => 'Release notes, licenses and legal',
			'settings.openAppNotices' => 'While Termphin is open',
			'settings.openAppNoticesSubtitle' => 'From sessions you are not looking at',
			'settings.openAppNoticeInApp' => 'In Termphin',
			'settings.openAppNoticeSystem' => 'As system',
			'settings.fastUpload' => 'Fast upload',
			'settings.fastUploadNavSubtitleTmp' => 'Uploads land in the server\'s temporary directory',
			'settings.fastUploadNavSubtitleCurrentDir' => 'Uploads land in the shell\'s current directory',
			'settings.fastUploadNavSubtitleAsk' => 'Asks where to put each upload',
			'settings.newBadge' => 'New',
			'settings.uploadDestination' => 'Upload destination',
			'settings.uploadDestinationTmp' => 'Temporary directory (scratch folder)',
			'settings.uploadDestinationCurrentDir' => 'Shell\'s current directory',
			'settings.uploadDestinationAsk' => 'Ask every time',
			'settings.uploadDestinationCurrentDirHint' => 'Where the shell is, with the agent',
			'settings.uploadDestinationAskHint' => 'Pick a folder for every upload',
			'settings.uploadDestinationTmpHint' => 'Timestamped names, nothing overwritten',
			'settings.uploadAutoPaste' => 'Paste the path straight away',
			'settings.uploadAutoPasteSubtitle' => 'Type the path at the cursor when done',
			'settings.connection' => 'Connection',
			'settings.permissions' => 'Permissions',
			'settings.remoteAgentToggle' => 'Termphin agent',
			'settings.remoteAgentToggleSubtitle' => 'Keeps sessions alive across disconnects',
			'settings.remoteAgentHowItWorks' => 'How the Termphin agent works',
			'settings.backgroundSuspended' => 'Sessions in the background',
			'settings.backgroundSuspendedSubtitle' => 'The agent keeps your shell running',
			'settings.agentSheetTitle' => 'Termphin agent',
			'settings.agentSheetIntro' => 'A small helper Termphin uploads to your servers over SSH, and runs locally for This computer on desktop. It keeps your shell running, notifies you when commands or AI agents need you, and shares live session status.',
			'settings.agentSheetPointPlatforms' => 'Runs on Linux and macOS (x86_64 and arm64) and on Windows (x86_64).',
			'settings.agentSheetPointKeepsAlive' => 'Keeps each session\'s shell alive across disconnects and between devices. After a short drop you get only what you missed; after a longer one, the screen as it is now.',
			'settings.agentSheetPointWithout' => 'Without it a session ends when the connection drops. You also do without opening it on another device, restoring sessions after a reboot, alerts from long commands and AI agents, live status, uploads to the current folder, copying the current path and the regular keyboard for AI agents. The terminal, files, port forwarding and snippets work the same.',
			'settings.agentSheetPointNoNetwork' => 'Opens no listening network port. Sessions run over a user-only socket or pipe reached through SSH. Outbound HTTPS (via curl) is used only if you enable Pro notifications or live status.',
			'settings.agentSheetPointNoRoot' => 'Runs as your user - no root and nothing installed system-wide. Adds a user crontab entry only when live status is on, and Claude Code / Codex hooks (~/.claude/settings.json, ~/.codex/config.toml) only when push notifications are on; turning them off removes both.',
			'settings.agentSheetPointFiles' => 'The binary sits in ~/.local/lib/termphin (%LOCALAPPDATA%\\termphin\\bin on Windows), sessions and scrollback in ~/.cache/termphin/sessions (%LOCALAPPDATA%\\termphin\\sessions on Windows), and optional notification/presence configs in ~/.config/termphin. Ending a session deletes its folder.',
			'settings.agentSheetPointMemory' => 'Keeps up to 10,000 rows of scrollback and recent output in memory for instant resume, saving snapshots to disk so history survives a reboot. With notifications on, it watches command completion and reads recent Claude Code or Codex transcripts locally; presence reports are AES-256-GCM encrypted with your key.',
			'settings.agentSheetPointVerified' => 'Termphin checks the helper\'s SHA-256 checksum before uploading it, and checks the copy already on your server the same way. Idle sessions upgrade to new versions in place without restarting your shell.',
			'settings.agentSheetOpenSource' => 'It\'s open source (MIT): about 13,000 lines of Rust using vt100 (screen state), aes-gcm (encrypted presence), and serde_json (status and hooks), plus OS bindings (libc / windows-sys), so you can inspect everything it does.',
			'settings.agentSheetRepoButton' => 'View the source on GitHub',
			'settings.agentSheetLinkFailed' => 'Could not open the link.',
			'settings.appLock' => 'App lock',
			'settings.passwordsAndServers' => 'Passwords and servers',
			'settings.pinLock' => 'PIN lock',
			'settings.pinLockSubtitle' => 'Asked on launch and when you return',
			'settings.pinLockSubtitleDesktop' => 'Asked on launch, when you bring a hidden window back, and after 5 minutes in other apps',
			'settings.lockAfter' => 'Ask again',
			'settings.lockAfterImmediately' => 'Right away',
			'settings.lockAfter30s' => 'After 30 seconds',
			'settings.lockAfter1m' => 'After 1 minute',
			'settings.lockAfter5m' => 'After 5 minutes',
			'settings.biometricUnlock' => 'Biometric unlock',
			'settings.biometricSubtitle' => 'Use fingerprint or face as alternative',
			'settings.biometricSubtitleDesktop' => 'Unlock with the computer\'s own sign-in, a fingerprint or face, instead of the PIN',
			'settings.biometricUnavailable' => 'Not available on this device',
			'settings.enablePinFirst' => 'Enable PIN lock first',
			'settings.changePin' => 'Change PIN',
			'settings.exportImportSubtitle' => 'Machines, SSH keys and settings',
			'settings.groupsSubtitle' => 'Rename, recolor and reorder',
			'settings.analyticsToggle' => 'Share usage analytics',
			'settings.analyticsToggleSubtitle' => 'Anonymous usage and crash reports',
			'settings.terminalControls' => 'On screen',
			'settings.keyToolbar' => 'Key toolbar',
			'settings.keyToolbarSubtitle' => 'Esc, Tab, Ctrl and arrows',
			'settings.toolbarLayout' => 'Toolbar layout',
			'settings.actionDock' => 'Action dock',
			'settings.actionDockSwitchSubtitle' => 'Floating button with quick actions',
			'settings.tabsAtBottom' => 'Tabs at the bottom',
			'settings.tabsAtBottomSubtitle' => 'Within reach of your thumb',
			'settings.commandSuggestions' => 'Autocomplete',
			'settings.commandSuggestionsSubtitle' => 'Commands and paths as you type',
			'settings.agentKeyboard' => 'Regular keyboard for AI agents',
			'settings.agentKeyboardSubtitle' => 'Suggestions, corrections, swiping',
			'settings.mouseKeyboardGuard' => 'Manual keyboard in TUIs',
			'settings.mouseKeyboardGuardSubtitle' => 'Opens from the tab bar, not on taps',
			'settings.howItWorks' => 'How it works',
			'settings.actionDockLayout' => 'Dock actions',
			'settings.actionDockSubtitle' => 'Drag to move, − to hide, + to restore',
			'settings.actionDockPreview' => 'Dock',
			'settings.actionDockHiddenLabel' => 'Hidden',
			'settings.actionDockAllHidden' => 'Every tile is hidden. Tap + below or drag one here.',
			'settings.actionDockNoneHidden' => 'Nothing hidden - drag a tile here to hide it.',
			'settings.actionDockHide' => ({required Object name}) => 'Hide ${name}',
			'settings.actionDockShow' => ({required Object name}) => 'Add ${name} to the dock',
			'settings.actionDockReset' => 'Reset dock',
			'settings.actionDockResetTitle' => 'Reset the dock?',
			'settings.actionDockResetMessage' => 'The default actions come back, in the default order.',
			'settings.actionDockResetDone' => 'Dock reset',
			'settings.disableLockTitle' => 'Disable lock?',
			'settings.disableLockContent' => 'PIN and biometric lock will be removed.',
			'settings.layoutLabel' => ({required Object number}) => 'Layout ${number}',
			'settings.toolbarColumns' => 'Columns',
			'settings.toolbarRows' => 'Rows',
			'settings.toolbarPages' => 'Pages',
			'settings.toolbarButtonHeight' => 'Button height',
			'settings.toolbarAddCustom' => 'New key',
			'settings.toolbarSlotRemove' => 'Remove key',
			'settings.toolbarNoFreeSlot' => 'No free slot - remove a key first.',
			'settings.toolbarTapToPlace' => 'Tap a slot, then a key to fill it',
			'settings.toolbarSlotSelected' => 'Tap a key below to fill this slot',
			'settings.toolbarResizeTitle' => 'Smaller grid',
			'settings.toolbarResizeMessage' => ({required Object count}) => '${count} keys do not fit the new grid and will be taken off the toolbar.',
			'settings.toolbarResizeConfirm' => 'Shrink anyway',
			'settings.anonymize' => 'Anonymize',
			'settings.anonymizeSubtitle' => 'Hides hosts and usernames',
			'settings.downloadFolder' => 'Download folder',
			'settings.downloadFolderDefault' => 'System Downloads folder',
			'settings.downloadFolderReset' => 'Use system Downloads',
			'settings.downloadFolderUnavailable' => 'That folder is no longer available. Pick it again or fall back to Downloads.',
			'settings.privacy' => 'Privacy',
			'settings.textEditor' => 'Text editor',
			'settings.textEditorSubtitle' => ({required Object font, required Object size}) => '${font}, ${size} pt',
			'settings.editorStyle' => 'Style',
			'settings.editorPinchHint' => 'Pinch in the editor to resize text',
			'settings.editorLineNumbers' => 'Line numbers',
			'settings.editorWordWrap' => 'Wrap long lines',
			'settings.editorWordWrapSubtitle' => 'Off, a long line scrolls sideways instead.',
			'settings.batteryUnrestricted' => 'Unrestricted battery use',
			'settings.batteryUnrestrictedSubtitle' => 'Keeps background sessions alive',
			'settings.notificationsPermission' => 'System permission',
			'settings.notificationsPermissionSubtitle' => 'Sound, banners and the lock screen',
			'settings.localNetworkPermission' => 'Local network access',
			'settings.localNetworkPermissionSubtitle' => 'To reach machines on your network',
			'settings.feedback' => 'Feedback',
			'settings.reddit' => 'Join us on Reddit',
			'settings.redditSubtitle' => 'News and ideas on r/termphin',
			'settings.sendFeedback' => 'Send feedback',
			'settings.sendFeedbackSubtitle' => 'Ideas and requests, by email',
			'settings.reportBug' => 'Report a bug',
			'settings.reportBugSubtitle' => 'Something broke? Email us',
			'settings.issueTracker' => 'Issue tracker',
			'settings.openSource' => 'Open source',
			'settings.starOnGitHub' => 'Star on GitHub',
			'settings.starOnGitHubSubtitle' => 'Helps others find Termphin',
			'settings.contribute' => 'Contribute',
			'settings.sourceLicense' => 'License',
			'settings.sourceLicenseName' => 'GPL-3.0',
			'settings.legal' => 'Legal',
			'settings.manual' => 'Manual',
			'settings.manualSubtitle' => 'How to use Termphin',
			'settings.errorReports' => 'Error reports',
			'settings.errorReportsSubtitle' => 'To send with a bug report',
			'settings.feedbackEmailFailed' => 'Could not open your mail app.',
			'settings.releaseNotes' => 'Release notes',
			'settings.rateApp' => 'Rate Termphin',
			'settings.rateAppFailed' => 'Could not open Google Play.',
			'settings.rateAppFailedIos' => 'Could not open the App Store.',
			'settings.rateAppFailedWindows' => 'Could not open the Microsoft Store.',
			'settings.downloadFolderIos' => 'Files app (On My iPhone / Termphin)',
			'settings.licenses' => 'Open source licenses',
			'settings.privacyPolicy' => 'Privacy policy',
			'settings.terms' => 'Terms of service',
			'settings.legalLinkFailed' => 'Could not open your browser.',
			'settings.knownHosts' => 'Known hosts',
			'settings.passwordConfirm' => 'Ask before using a saved password',
			'settings.passwordConfirmSubtitle' => 'PIN or fingerprint, for 5 minutes',
			'settings.knownHostsSubtitle' => 'Host keys this device trusts',
			'settings.knownHostsEmpty' => 'No host keys pinned',
			'settings.knownHostsEmptyBody' => 'A server\'s key is pinned here the first time you accept it while connecting.',
			'settings.knownHostsAddedAt' => ({required Object date}) => 'Pinned ${date}',
			'settings.knownHostsForget' => 'Forget',
			'settings.knownHostsForgetTitle' => 'Forget this host key?',
			'settings.knownHostsForgetBody' => ({required Object host}) => 'The next connection to ${host} will ask you to accept its key again.',
			'settings.knownHostsForgotten' => 'Host key forgotten.',
			'settings.toolbarProfiles' => 'Toolbar layouts',
			'settings.toolbarProfileDefault' => 'Default',
			'settings.toolbarProfileActive' => 'In use',
			'settings.toolbarProfileNew' => 'New layout',
			'settings.toolbarProfileNewName' => ({required Object number}) => 'Layout ${number}',
			'settings.toolbarProfileRenameTitle' => 'Rename layout',
			'settings.toolbarProfileNameLabel' => 'Layout name',
			'settings.toolbarProfileDeleteTitle' => 'Delete this layout?',
			'settings.toolbarProfileDeleteConfirm' => ({required Object name}) => '“${name}” and the keys arranged in it are gone.',
			'settings.toolbarProfileDeleteLast' => 'This is the only layout left - the toolbar needs one.',
			'settings.toolbarPageCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} page', other: '${n} pages', ), 
			'settings.toolbarProfileSummary' => ({required Object count, required Object columns, required Object rows, required Object pages}) => '${count} keys · ${columns}x${rows}, ${pages}',
			'settings.toolbarGridSize' => 'Grid size',
			'settings.toolbarReset' => 'Reset layout',
			'settings.toolbarResetTitle' => 'Reset this layout?',
			'settings.toolbarResetMessage' => 'Every slot goes back to the default arrangement.',
			'settings.toolbarResetDone' => 'Layout reset',
			'settings.toolbarKeyRemoved' => ({required Object name}) => '“${name}” removed',
			'settings.toolbarKeyHeld' => 'Tap another slot to move it',
			'settings.editorTabWidth' => 'Tab width',
			'settings.sftpShowHidden' => 'Show hidden files',
			'settings.sftpShowHiddenSubtitle' => 'Names like .ssh and .bashrc',
			'settings.sftpFollowTerminal' => 'Follow the terminal',
			'settings.sftpFollowTerminalSubtitle' => 'Opens in the shell\'s current folder',
			'settings.terminalTyping' => 'Typing',
			'settings.terminalWindow' => 'Window',
			'settings.noKeyringTitle' => 'No system keyring',
			'settings.noKeyringSubtitle' => 'Saved passwords and keys are encrypted with a key kept in a file only your user can read. Start a Secret Service keyring, such as GNOME Keyring or KeePassXC, and Termphin moves the key into it on the next launch.',
			'settings.closeToTray' => 'Keep running in the tray',
			'settings.closeToTraySubtitle' => 'Closing the window leaves your sessions connected',
			'settings.closeToTrayUnavailable' => 'This desktop has no tray to keep Termphin in',
			'settings.showThisComputer' => 'Show This computer',
			'settings.showThisComputerSubtitle' => 'Pin local terminal sessions at the top of your machines list',
			'settings.notificationsSection' => 'Notifications',
			'settings.notificationsClosed' => 'With Termphin closed',
			'settings.notifyWhenClosed' => 'Notify me anywhere',
			'settings.seePro' => 'See Pro',
			'settings.notifyWhenClosedSubtitle' => 'Even with Termphin closed, through Termphin’s relay',
			'settings.notifyWhenClosedSubtitleIos' => 'Even with Termphin closed. On iPhone, the only way to hear from your servers in the background',
			'settings.notifyOnPhone' => 'Notifications on your phone',
			'settings.notifyOnPhoneSubtitle' => 'Servers you use here notify your phone, even with Termphin closed. Turn it on in Termphin on your phone.',
			'settings.notifyDenied' => 'Notifications are turned off for Termphin in the system settings.',
			'settings.notifyFailed' => 'That did not work. Try again.',
			'settings.notifyPaused' => 'Paused because Pro has ended. Your servers keep their keys; renew Pro and notifications come back.',
			'exportScreen.title' => 'Export & import',
			'exportScreen.exportInstructions' => 'Choose what to include in the backup file.',
			'exportScreen.saveDialogTitle' => 'Save backup',
			'exportScreen.includeSshProfiles' => 'Machines',
			'exportScreen.includeSshProfilesSubtitle' => 'Host, port, username, auth method',
			'exportScreen.includePasswords' => 'Include passwords',
			'exportScreen.includePasswordsSubtitle' => 'Machines\' login passwords and your saved passwords',
			'exportScreen.includeInlineKeys' => 'Include inline private keys',
			'exportScreen.includeInlineKeysSubtitle' => 'Private keys pasted directly into machines',
			'exportScreen.includeSshKeys' => 'SSH keys',
			'exportScreen.includeSshKeysSubtitle' => 'All keys from the key manager (incl. private)',
			'exportScreen.includeSnippets' => 'Snippets',
			'exportScreen.includeSnippetsSubtitle' => 'Saved commands, their tags and defaults',
			'exportScreen.includeKnownHosts' => 'Known hosts',
			'exportScreen.includeKnownHostsSubtitle' => 'Pinned server host keys',
			'exportScreen.includeTerminalSettings' => 'Terminal settings',
			'exportScreen.includeTerminalSettingsSubtitle' => 'Color scheme, font size, cursor style',
			'exportScreen.includeAppPreferences' => 'App preferences',
			'exportScreen.includeAppPreferencesSubtitle' => 'Toolbar, action dock, theme and view options',
			'exportScreen.sensitiveWarning' => 'The backup will contain passwords and private keys. Protect it with a passphrase, or keep the file secure and delete it after use.',
			'exportScreen.encryptTitle' => 'Protect with a passphrase',
			'exportScreen.encryptSubtitle' => 'Encrypts the file. Without the passphrase it cannot be restored - there is no recovery.',
			'exportScreen.passphraseLabel' => 'Passphrase',
			'exportScreen.passphraseConfirmLabel' => 'Repeat passphrase',
			'exportScreen.passphraseTooShort' => 'At least 8 characters.',
			'exportScreen.passphraseMismatch' => 'The two passphrases do not match.',
			'exportScreen.exportButton' => 'Export backup',
			'exportScreen.exporting' => 'Exporting…',
			'exportScreen.exportSuccess' => 'Backup saved',
			'exportScreen.exportNothingSelected' => 'Pick at least one section to export.',
			'exportScreen.confirmPlaintextTitle' => 'Export secrets unprotected?',
			'exportScreen.confirmPlaintextBody' => 'This file will hold passwords and private keys in plain text. Anything that can read the file can use them.',
			'exportScreen.confirmPlaintextContinue' => 'Export anyway',
			'exportScreen.lastBackup' => ({required Object date}) => 'Last backup ${date}',
			'exportScreen.lastBackupNever' => 'No backup taken from this device yet.',
			'exportScreen.estimatedContents' => ({required Object summary}) => 'About to write: ${summary}',
			'exportScreen.importInstructions' => 'Restore from a backup file. You choose what comes across and what happens to entries already on this device.',
			'exportScreen.selectFile' => 'Select backup file',
			'exportScreen.reading' => 'Reading file…',
			'exportScreen.importing' => 'Importing…',
			'exportScreen.exportedAt' => ({required Object date}) => 'Exported ${date}',
			'exportScreen.whatToImport' => 'What to import',
			'exportScreen.sectionProfiles' => 'Machines',
			'exportScreen.sectionSshKeys' => 'SSH keys',
			'exportScreen.sectionSnippets' => 'Snippets',
			'exportScreen.sectionKnownHosts' => 'Known hosts',
			'exportScreen.showItems' => 'Choose individually',
			'exportScreen.hideItems' => 'Hide entries',
			'exportScreen.selectAll' => 'All',
			'exportScreen.selectNone' => 'None',
			'exportScreen.alreadyHere' => 'Already here',
			'exportScreen.conflictsTitle' => 'Entries already on this device',
			'exportScreen.conflictsSkip' => 'Keep mine',
			'exportScreen.conflictsSkipSubtitle' => 'Leave the local entry alone and skip the one in the file.',
			'exportScreen.conflictsReplace' => 'Overwrite',
			'exportScreen.conflictsReplaceSubtitle' => 'Replace the local entry with the one in the file.',
			'exportScreen.conflictSummary' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} entry in this file is already on the device.', other: '${n} entries in this file are already on the device.', ), 
			'exportScreen.importSecretsWarning' => 'This backup carries passwords and private keys. They will be stored on this device.',
			'exportScreen.profileCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} machine', other: '${n} machines', ), 
			'exportScreen.keyCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} SSH key', other: '${n} SSH keys', ), 
			'exportScreen.snippetCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} snippet', other: '${n} snippets', ), 
			'exportScreen.knownHostCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} known host', other: '${n} known hosts', ), 
			'exportScreen.passphrasePromptTitle' => 'This backup is encrypted',
			'exportScreen.passphrasePromptBody' => 'Enter the passphrase it was exported with.',
			'exportScreen.passphraseWrong' => 'Wrong passphrase.',
			'exportScreen.unlock' => 'Unlock',
			'exportScreen.invalidFile' => 'That file is not a Termphin backup.',
			'exportScreen.unsupportedVersion' => 'This backup was written by a newer version of Termphin. Update the app and try again.',
			'exportScreen.emptyBackup' => 'This backup holds nothing to import.',
			'exportScreen.importSuccess' => ({required Object added, required Object replaced, required Object skipped}) => 'Imported ${added}, replaced ${replaced}, skipped ${skipped}',
			'exportScreen.importNothingChanged' => 'Nothing changed - everything in the file was already here.',
			'exportScreen.importMissingKeys' => ({required Object names}) => 'Machines left without their SSH key: ${names}',
			'exportScreen.importMissingJumpHosts' => ({required Object names}) => 'Machines left without their jump host: ${names}',
			'exportScreen.exportSection' => 'Export',
			'exportScreen.importSection' => 'Import',
			'exportScreen.hubExportSubtitle' => 'Write a backup file of your machines, keys and settings.',
			'exportScreen.hubImportSubtitle' => 'Restore from a backup file you exported earlier.',
			'exportScreen.syncTitle' => 'Keep your devices in sync',
			'exportScreen.syncSubtitle' => 'Automatic and end-to-end encrypted, no files to move.',
			'exportScreen.chooseAnotherFile' => 'Choose another file',
			'exportScreen.noFileChosen' => 'Pick a backup file to see what is in it.',
			'exportScreen.exportFailed' => ({required Object error}) => 'Export failed: ${error}',
			'exportScreen.importFailed' => ({required Object error}) => 'Import failed: ${error}',
			'connection.connecting' => 'Connecting…',
			'connection.allowLocalNetwork' => 'Allow local network',
			'connection.openLocalNetworkSettings' => 'Open settings',
			'connection.disconnected' => 'Disconnected',
			'connection.reconnecting' => ({required Object attempt}) => 'Reconnecting, attempt ${attempt}…',
			'connection.reconnectingIn' => ({required Object seconds}) => 'Retrying in ${seconds}s…',
			'connection.waitingForNetwork' => 'Waiting for a network…',
			'connection.restoringHistory' => 'Restoring history…',
			'connection.logEmpty' => 'No connection log yet',
			'connection.viewLog' => 'Connection log',
			'connection.quality.queued' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} key waiting to send', other: '${n} keys waiting to send', ), 
			'connection.quality.unresponsive' => ({required Object seconds}) => 'No reply for ${seconds}s',
			'connection.quality.slow' => ({required Object ms}) => 'Slow connection · ${ms} ms',
			'connection.quality.openDetails' => 'Connection log',
			'connection.errors.hostUnreachable' => 'The server did not answer. Check the address and port.',
			'connection.errors.localNetworkBlocked' => 'This machine is on the network you\'re connected to, which Termphin doesn\'t have permission to reach yet.',
			'connection.errors.localNetworkUnverified' => 'Nothing answered at this address. It is on the network you\'re connected to, so either the machine is off or Termphin does not have permission to reach it.',
			'connection.errors.timeout' => 'The server stopped answering.',
			'connection.errors.handshakeDropped' => 'The connection closed before sign-in finished.',
			'connection.errors.offline' => 'You\'re offline. This connects by itself once you\'re back online.',
			'connection.errors.authFailedPassword' => 'Wrong username or password.',
			'connection.errors.authFailedKey' => 'The server did not accept this key. Check the username, and that the key is authorised on the server.',
			'connection.errors.answerRefused' => 'The server did not accept the password or code you typed.',
			'connection.errors.rsaKeyOldServer' => 'This server is too old for RSA keys: it only takes the outdated kind of signature. Use an Ed25519 or ECDSA key here, or update the server.',
			'connection.errors.hostKeyRejected' => 'You did not accept the server\'s key. Nothing was sent.',
			'connection.errors.hostKeyMismatch' => 'This server\'s key has changed. Remove the old one in Settings → Known hosts if that was expected.',
			'connection.errors.keyMissing' => 'This machine\'s key is gone from the key manager.',
			'connection.errors.keyPassphrase' => 'Wrong passphrase for this key.',
			'connection.errors.keyInvalid' => 'This key could not be read.',
			'connection.errors.certificateExpired' => 'This key\'s certificate has expired. Replace it with a new one to sign in.',
			'connection.errors.jumpHost' => 'The jump host connection failed.',
			'connection.errors.jumpHostConfig' => 'This machine\'s jump host is not set up right.',
			'connectionLog.trying' => ({required Object host, required Object port}) => 'Trying ${host}:${port}',
			'connectionLog.connectingThrough' => ({required Object name}) => 'Connecting through ${name}',
			'connectionLog.reached' => ({required Object name}) => 'Reached ${name}',
			'connectionLog.connectingTo' => ({required Object host, required Object port}) => 'Connecting to ${host}:${port}',
			'connectionLog.authSuccessful' => 'Authentication successful',
			'connectionLog.checkingAgent' => 'Checking Termphin agent',
			'connectionLog.agentUnavailable' => ({required Object error}) => 'Termphin agent unavailable: ${error}',
			'connectionLog.openingSession' => 'Opening terminal session',
			'connectionLog.sessionReady' => 'Terminal session ready',
			'connectionLog.connectionLost' => 'Connection lost',
			'connectionLog.passwordFor' => ({required Object target}) => 'Password for ${target}',
			'groups.title' => 'Groups',
			'groups.general' => 'General',
			'groups.newGroup' => 'New group',
			'groups.editGroup' => 'Edit group',
			'groups.groupName' => 'Group name',
			'groups.groupNameHint' => 'e.g. Production',
			'groups.groupTitle' => 'Group',
			'groups.allGroups' => 'All',
			'groups.colorLabel' => 'Color',
			'groups.manageGroups' => 'Manage groups',
			'groups.defaultBadge' => 'Default',
			'groups.defaultNameLocked' => 'General is the fallback group. It cannot be renamed.',
			'groups.deleteTitle' => 'Delete group?',
			'groups.deleteConfirm' => ({required Object name}) => 'Are you sure you want to delete "${name}"? Machines, keys, tunnels, and snippets in this group will be moved to General.',
			'groups.countMachines' => ({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${count} machine', other: '${count} machines', ), 
			'groups.countKeys' => ({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${count} key', other: '${count} keys', ), 
			'groups.countTunnels' => ({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${count} tunnel', other: '${count} tunnels', ), 
			'groups.countSnippets' => ({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${count} snippet', other: '${count} snippets', ), 
			'groups.groupEmpty' => 'Empty',
			'groups.alreadyExists' => 'A group with this name already exists.',
			'groups.noColor' => 'No color',
			'groups.otherGroups' => 'Other groups',
			'groups.reorderHint' => 'Hold a group and drag it to change the order.',
			'tunnels.title' => 'Tunnels',
			'tunnels.newTitle' => 'New tunnel',
			'tunnels.editTitle' => 'Edit tunnel',
			'tunnels.manage' => 'Manage tunnels',
			'tunnels.add' => 'Add tunnel',
			'tunnels.emptyTitle' => 'No tunnels yet',
			'tunnels.emptySubtitle' => 'Open a dashboard or a database that runs on your server, without opening a terminal.',
			'tunnels.machineEmpty' => 'No tunnels on this machine yet',
			'tunnels.serverRoute' => ({required Object port, required Object target}) => 'server:${port} → ${target}',
			'tunnels.open' => 'Open',
			'tunnels.on' => ({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${count} tunnel on', other: '${count} tunnels on', ), 
			'tunnels.starting' => 'Connecting…',
			'tunnels.reconnecting' => 'Reconnecting…',
			'tunnels.tryAgain' => 'Try again',
			'tunnels.signIn' => 'Sign in',
			'tunnels.needsSignIn' => 'The machine asks you to sign in again.',
			'tunnels.machineGone' => 'Its machine was deleted.',
			'tunnels.chooseMachine' => 'Choose a machine',
			'tunnels.portInvalid' => 'Use a port from 1 to 65535.',
			'tunnels.portTaken' => ({required Object port, required Object name}) => 'Port ${port} is already used by the tunnel ${name}.',
			'tunnels.portTakenByAnother' => ({required Object port}) => 'Port ${port} is already used by another tunnel.',
			'tunnels.portInUse' => ({required Object port}) => 'Port ${port} is already used by another program on this device.',
			'tunnels.portNotAllowed' => ({required Object port}) => 'This device does not let Termphin open port ${port}. Use one above 1023.',
			'tunnels.serverRefused' => ({required Object port}) => 'The server did not open port ${port}. It may be in use, or the server does not allow it.',
			'tunnels.notAllowed' => 'The server does not allow this tunnel.',
			'tunnels.nothingAnswers' => ({required Object target}) => 'Nothing answers at ${target} on the server.',
			'tunnels.nothingAnswersHere' => ({required Object target}) => 'Nothing answers at ${target} on this device.',
			'tunnels.machine' => 'Machine',
			'tunnels.noMachines' => 'Add a machine first.',
			'tunnels.direction' => 'Direction',
			'tunnels.fromServer' => 'From the server to here',
			'tunnels.fromServerHint' => 'Use something that runs on the server',
			'tunnels.toServer' => 'From here to the server',
			'tunnels.toServerHint' => 'Let the server reach something on this device',
			'tunnels.serviceOnServer' => 'Service on the server',
			'tunnels.serviceHere' => 'Service on this device',
			'tunnels.portHere' => 'Port on this device',
			'tunnels.portOnServer' => 'Port on the server',
			'tunnels.options' => 'Options',
			'tunnels.webPage' => 'Web page',
			'tunnels.webPageHintApp' => 'Opens inside Termphin',
			'tunnels.webPageHintBrowser' => 'Opens in your browser',
			_ => null,
		} ?? switch (path) {
			'tunnels.https' => 'HTTPS',
			'tunnels.httpsHint' => 'For pages that ask for it, such as Proxmox',
			'tunnels.startWithMachine' => 'Start with the machine',
			'tunnels.startWithMachineHint' => ({required Object machine}) => 'Turns on when you connect to ${machine}',
			'tunnels.startWithMachineHintAny' => 'Turns on when you connect to it',
			'tunnels.temporary' => 'Temporary',
			'tunnels.untilClosed' => 'Until the session closes',
			'tunnels.keep' => 'Keep after the session',
			'tunnels.keepHint' => 'Saved with your other tunnels',
			'tunnels.kept' => ({required Object name}) => '${name} saved in Tunnels.',
			'tunnels.turnOn' => 'Turn on',
			'tunnels.suspendNote' => 'iOS pauses Termphin soon after you leave it, and the tunnel with it. A web page can be opened inside Termphin instead.',
			'tunnels.deleteTitle' => 'Delete tunnel?',
			'tunnels.deleteConfirm' => ({required Object name}) => 'Are you sure you want to delete "${name}"?',
			'tunnels.deleted' => ({required Object name}) => '${name} deleted.',
			'tunnels.pageAddress' => ({required Object address, required Object machine}) => '${address} on ${machine}',
			'tunnels.reload' => 'Reload',
			'tunnels.openInBrowser' => 'Open in browser',
			'tunnels.pageFailed' => 'The page did not load',
			'tunnels.pageFailedBody' => ({required Object address}) => 'Nothing answered at ${address}.',
			'tunnels.pageOffBody' => 'The tunnel is off.',
			'tunnels.certificateTitle' => 'Open this page?',
			'tunnels.certificateBody' => ({required Object address}) => 'This device does not know the certificate of ${address}. That is normal for a service that made its own, such as Proxmox. Open it only if you trust the service.',
			'tunnels.certificateOpen' => 'Open page',
			'tunnels.pageSignIn' => ({required Object address}) => 'Sign in to ${address}',
			'tunnels.pageUser' => 'Username',
			'tunnels.pagePassword' => 'Password',
			'notifications.openSession' => 'Open',
			'notifications.transferDoneTitle' => 'Download finished',
			'notifications.transferDoneOne' => ({required Object name}) => '${name} saved',
			'notifications.transferDoneMany' => ({required Object count, required Object folder}) => '${count} files saved to ${folder}',
			'notifications.transferFailedTitle' => 'Download failed',
			'notifications.transferFailedBody' => ({required Object name}) => '${name} did not finish.',
			'notifications.sessionDroppedTitle' => 'Session disconnected',
			'notifications.sessionDroppedBody' => ({required Object name}) => '${name} lost its connection.',
			'notifications.sessionChannelName' => 'Session alerts',
			'notifications.sessionChannelDescription' => 'When a session loses its connection and cannot get it back.',
			'notifications.terminalChannelName' => 'From the terminal',
			'notifications.terminalChannelDescription' => 'What programs in your sessions ask to announce, such as a finished build or an agent waiting for you.',
			'notifications.downloadProgressChannelName' => 'Download progress',
			'notifications.downloadProgressChannelDescription' => 'Shown while a file is being downloaded.',
			'notifications.downloadCompleteChannelName' => 'Download complete',
			'notifications.downloadCompleteChannelDescription' => 'Shown when a download has finished.',
			'notifications.downloadSaved' => 'Saved',
			'notifications.transferDownloading' => 'Downloading…',
			'notifications.transferDownloadingPercent' => ({required Object percent}) => 'Downloading · ${percent}%',
			'notifications.transferDownloadingItem' => ({required Object current, required Object total}) => 'Downloading (${current}/${total})…',
			'notifications.transferDownloadingItemPercent' => ({required Object current, required Object total, required Object percent}) => 'Downloading (${current}/${total}) · ${percent}%',
			'notifications.transferUploading' => 'Uploading…',
			'notifications.transferUploadingPercent' => ({required Object percent}) => 'Uploading · ${percent}%',
			'notifications.transferUploadingItem' => ({required Object current, required Object total}) => 'Uploading (${current}/${total})…',
			'notifications.transferUploadingItemPercent' => ({required Object current, required Object total, required Object percent}) => 'Uploading (${current}/${total}) · ${percent}%',
			'notifications.uploadDoneTitle' => 'Upload finished',
			'notifications.uploadDoneOne' => ({required Object name}) => '${name} uploaded',
			'notifications.uploadDoneMany' => ({required Object count, required Object folder}) => '${count} files uploaded to ${folder}',
			'notifications.uploadFailedTitle' => 'Upload failed',
			'notifications.uploadSaved' => 'Uploaded',
			'linkPreview.loading' => 'Loading preview…',
			'linkPreview.copyLink' => 'Copy link',
			'linkPreview.noPreview' => 'No preview available',
			'session.serverOnline' => 'Online',
			'session.checkingStatus' => 'Checking live status…',
			'session.openOnDevices' => ({required Object devices}) => 'Open on ${devices}',
			'session.openElsewhere' => 'Open elsewhere',
			'session.endedNowShowing' => ({required Object name, required Object next}) => '${name} ended. Now showing ${next}.',
			'session.deviceKindPhone' => 'Phone',
			'session.deviceKindTablet' => 'Tablet',
			'session.deviceKindDesktop' => 'Computer',
			'session.moreDevices' => ({required Object count}) => '+${count}',
			'session.activityWorking' => 'Working',
			'session.activityWaiting' => 'Waiting for you',
			'session.activityRunning' => 'Running',
			'session.activityLine' => ({required Object command, required Object state}) => '${command} · ${state}',
			'session.programNeedsPermission' => ({required Object name}) => '${name} needs your permission',
			'session.programHasQuestion' => ({required Object name}) => '${name} has a question',
			'session.programNeedsSignIn' => ({required Object name}) => '${name} needs you to sign in',
			'session.programNeedsYou' => ({required Object name}) => '${name} needs you',
			'session.programWorking' => ({required Object name}) => '${name} is working',
			'session.programDone' => ({required Object name}) => '${name} is done',
			'session.programFailed' => ({required Object name}) => '${name} stopped with an error',
			'session.programWaitsFor' => ({required num n, required Object name}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${name} is waiting on a task', other: '${name} is waiting on ${n} tasks', ), 
			'session.programLeftRunning' => ({required num n, required Object name}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${name} left a task running', other: '${name} left ${n} tasks running', ), 
			'session.programFallback' => 'The program',
			'session.restoresWhenOpened' => 'Restores when opened',
			'session.restoreAll' => ({required Object count}) => 'Restore all (${count})',
			'session.restoredSessions' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Restored ${n} session. It keeps running on the server until you open it.', other: 'Restored ${n} sessions. They keep running on the server until you open them.', ), 
			'session.nothingToRestore' => 'Nothing left to restore - the sessions are already running.',
			'session.restoreFailed' => ({required Object host, required Object error}) => 'Couldn\'t restore the sessions on ${host}: ${error}',
			'session.restoreNeedsNewerHelper' => ({required Object host}) => 'The Termphin helper on ${host} can\'t restore sessions yet. Open them one by one, or update Termphin.',
			'session.untitled' => 'Session',
			'session.rebootRestored' => 'The remote shell was restarted - reattached in the same directory, previous shell state is gone.',
			'session.offlineTitle' => 'Session detached',
			'session.offlineBody' => 'The session is still running on the server. Re-attach to pick up where you left off.',
			'session.attach' => 'Re-attach',
			'session.localUnavailableHere' => 'This session is running locally on another computer. Add that computer as an SSH machine to connect from here.',
			'session.detach' => 'Detach (keep running)',
			'session.menuSection' => 'Session',
			'session.latency' => ({required Object ms}) => '${ms} ms',
			'session.endSession' => 'End session',
			'session.endSessionTitle' => 'End session?',
			'session.endSessionConfirm' => ({required Object host}) => 'This kills the persistent session on ${host}. Anything running in it stops.',
			'session.endSessionFailed' => ({required Object host, required Object error}) => 'Couldn\'t end the session on ${host}: ${error}',
			'session.noServerSessions' => 'No detached sessions on this server.',
			'session.serverSessionsFailed' => ({required Object error}) => 'Could not list sessions: ${error}',
			'session.loadSessions' => 'Load sessions',
			'session.loadedSessions' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Loaded ${n} session.', other: 'Loaded ${n} sessions.', ), 
			'session.loadGroupSessions' => 'Load sessions for every machine',
			'session.loadedFromMachines' => ({required num n, required Object sessions}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Loaded ${sessions} from ${n} machine.', other: 'Loaded ${sessions} from ${n} machines.', ), 
			'session.sessionCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} session', other: '${n} sessions', ), 
			'session.noGroupServerSessions' => 'No detached sessions on these servers.',
			'session.stopLoading' => 'Stop',
			'session.loadStopped' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Stopped. Loaded ${n} session.', other: 'Stopped. Loaded ${n} sessions.', ), 
			'session.groupSessionsFailed' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Could not reach ${n} machine.', other: 'Could not reach ${n} machines.', ), 
			'session.killSessionTitle' => 'Kill session?',
			'session.killSessionConfirm' => ({required Object name}) => 'Session ${name} and everything running in it will be terminated.',
			'session.kill' => 'Kill',
			'session.killed' => ({required Object name}) => 'Session ${name} killed.',
			'session.agentUpdateTooltip' => 'Update Termphin agent',
			'session.agentUpdating' => 'Updating Termphin agent…',
			'session.agentUpdated' => ({required Object version}) => 'Termphin agent updated to ${version}.',
			'session.agentUpdateFailed' => ({required Object error}) => 'Could not update Termphin agent: ${error}',
			'session.detached' => 'Detached',
			'session.restoreDock' => ({required Object target}) => 'Ready to restore · ${target}',
			'session.rename' => 'Rename session',
			'session.renameTitle' => 'Rename session',
			'session.renameLabel' => 'Session name',
			'session.renameNameEmpty' => 'Name cannot be empty',
			'session.renameNameInvalid' => 'Use only letters, numbers, \'-\' and \'_\'',
			'session.renameFailed' => ({required Object error}) => 'Rename failed: ${error}',
			'session.renamed' => ({required Object name}) => 'Session renamed to ${name}.',
			'session.unreachableTitle' => 'Couldn\'t reach the session',
			'session.unreachableBody' => ({required Object error}) => '${error}\n\nIf the server was reset or lost power, the session is probably gone for good. Forget it on this device?',
			'session.forget' => 'Forget',
			'session.loadingServerSessions' => 'Loading sessions from the server…',
			'session.checkedJustNow' => 'Checked just now',
			'session.checkedMinutesAgo' => ({required Object minutes}) => 'Checked ${minutes}m ago',
			'session.checkedHoursAgo' => ({required Object hours}) => 'Checked ${hours}h ago',
			'session.checkedDaysAgo' => ({required Object days}) => 'Checked ${days}d ago',
			'snippets.title' => 'Snippets',
			'snippets.newTitle' => 'New snippet',
			'snippets.editTitle' => 'Edit snippet',
			'snippets.nameHint' => 'Name',
			'snippets.commandHint' => 'Command',
			'snippets.placeholderHint' => 'Wrap a word in double curly braces to ask for it each time.',
			'snippets.argumentsTitle' => 'Arguments',
			'snippets.argumentsHint' => 'A default fills the field in for you when the snippet runs. Leave one blank to be asked from scratch.',
			'snippets.deleteTitle' => 'Delete snippet?',
			'snippets.deleteConfirm' => ({required Object name}) => 'Are you sure you want to delete "${name}"?',
			'snippets.emptyTitle' => 'No snippets yet',
			'snippets.emptySubtitle' => 'Use + to save a command or script.',
			'snippets.copyCommand' => 'Copy command',
			'snippets.commandCopied' => 'Command copied.',
			'snippets.run' => 'Run',
			'snippets.runTitle' => 'Run snippet',
			'snippets.pickMachines' => 'Choose machines',
			'snippets.pickMachinesEmpty' => 'Add a machine first to run snippets on it.',
			'snippets.runNow' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Run on ${n} machine', other: 'Run on ${n} machines', ), 
			'snippets.runsTitle' => 'Runs',
			'snippets.runsEmpty' => 'No runs yet',
			'snippets.runsEmptySubtitle' => 'Run a snippet on one or more machines to see its progress here.',
			'snippets.runPending' => 'Waiting',
			'snippets.runConnecting' => 'Connecting',
			'snippets.runRunning' => 'Running',
			'snippets.runSucceeded' => 'Done',
			'snippets.runFailed' => ({required Object code}) => 'Exit ${code}',
			'snippets.runError' => 'Failed to start',
			'snippets.runSummary' => ({required Object done, required Object total}) => '${done} of ${total} finished',
			'snippets.runForget' => 'Clear',
			'snippets.runStageFailed' => ({required Object error}) => 'Could not send the snippet: ${error}',
			'snippets.duplicateSuffix' => ({required Object name}) => '${name} copy',
			'snippets.duplicated' => ({required Object name}) => 'Copied to “${name}”.',
			'snippets.deleted' => ({required Object name}) => 'Deleted “${name}”.',
			'snippets.moreActions' => 'More actions',
			'snippets.runsSubtitle' => 'What your snippets did, and what each machine said back.',
			'snippets.runsClearAllTitle' => 'Clear run history?',
			'snippets.runsClearAllConfirm' => 'Every run listed here is forgotten. Nothing running is stopped.',
			'snippets.runForgetTitle' => 'Clear this run?',
			'snippets.runForgetConfirm' => ({required Object name}) => '“${name}” and everything it printed is forgotten.',
			'snippets.runAgain' => 'Run again',
			'snippets.copyOutput' => 'Copy output',
			'snippets.outputCopied' => 'Output copied.',
			'snippets.runNoOutput' => 'Nothing printed yet.',
			'snippets.pickMachinesSelected' => ({required Object count, required Object total}) => '${count} of ${total} selected',
			'snippets.commandSection' => 'Command',
			'snippets.runArgumentsHint' => 'Filled in once, for every machine in this run.',
			'toolbar.searchHint' => 'Search keys…',
			'toolbar.noResults' => 'No keys match',
			'toolbar.categoryNavigation' => 'Navigation',
			'toolbar.categoryEditing' => 'Editing',
			'toolbar.categoryModifiers' => 'Modifiers',
			'toolbar.categoryFunction' => 'Function keys',
			'toolbar.categorySymbols' => 'Symbols',
			'toolbar.categoryCustom' => 'Custom',
			'toolbar.customTextHint' => 'Text to send',
			'toolbar.goToPage' => ({required Object number}) => 'Go to page ${number}',
			'toolbar.quickActions' => 'Quick actions',
			'toolbar.quickTabSessions' => 'Sessions',
			'toolbar.quickTabToolbar' => 'Toolbar',
			'toolbar.quickTabAppearance' => 'Appearance',
			'toolbar.allTerminalSettings' => 'All terminal settings',
			'toolbar.importTitle' => 'Add toolbar layout',
			'toolbar.importUnnamed' => 'Shared layout',
			'toolbar.importTextKeys' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 key types text', other: '${n} keys type text', ), 
			'toolbar.importPressEnter' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 presses Enter', other: '${n} press Enter', ), 
			'toolbar.importEnterNote' => 'A key marked Enter runs its command the moment it is tapped.',
			'toolbar.importEnter' => 'Enter',
			'toolbar.importDropped' => ({required Object count}) => 'Left out ${count} keys this version does not have.',
			'toolbar.importAdd' => 'Add',
			'toolbar.importAddAndUse' => 'Add and use',
			'toolbar.importAdded' => 'Layout added',
			'toolbar.importInvalid' => 'This toolbar link could not be read.',
			'toolbar.manageLayouts' => 'Manage layouts',
			'toolbar.emptyLayout' => 'No keys yet',
			'toolbar.escape' => 'Escape',
			'toolbar.tab' => 'Tab',
			'toolbar.backTab' => 'Back tab',
			'toolbar.home' => 'Home',
			'toolbar.end' => 'End',
			'toolbar.control' => 'Control',
			'toolbar.alt' => 'Alt',
			'toolbar.shift' => 'Shift',
			'toolbar.enter' => 'Enter',
			'toolbar.delete' => 'Delete',
			'toolbar.backspace' => 'Backspace',
			'toolbar.pageUp' => 'Page up',
			'toolbar.pageDown' => 'Page down',
			'toolbar.insert' => 'Insert',
			'toolbar.space' => 'Space',
			'toolbar.arrowLeft' => 'Arrow left',
			'toolbar.arrowUp' => 'Arrow up',
			'toolbar.arrowDown' => 'Arrow down',
			'toolbar.arrowRight' => 'Arrow right',
			'toolbar.showKeyboard' => 'Show keyboard',
			'toolbar.hideKeyboard' => 'Hide keyboard',
			'toolbar.functionKey' => ({required Object number}) => 'F${number}',
			'toolbar.ctrlCombo' => ({required Object key}) => 'Control ${key}',
			'toolbar.symbol' => ({required Object char}) => 'Symbol ${char}',
			'toolbar.sendText' => ({required Object text}) => 'Send text ${text}',
			'toolbar.runSnippet' => 'Run snippet',
			'toolbar.snippetMissing' => 'Snippet no longer exists.',
			'toolbar.newCustomKey' => 'New key',
			'toolbar.editCustomKey' => 'Edit key',
			'toolbar.customTextHelp' => 'Sent to the terminal exactly as typed here.',
			'toolbar.customAppendEnter' => 'Press Enter after',
			'toolbar.customAppendEnterSubtitle' => 'Runs the text instead of only typing it',
			'toolbar.comboMode' => 'Key combo',
			'toolbar.textMode' => 'Text',
			'toolbar.comboHint' => 'Tap the box and press a key - whatever the keyboard sends becomes the key.',
			'toolbar.comboAwaitingKey' => 'press a key',
			'toolbar.comboSpecialKeys' => 'Keys the keyboard cannot send',
			'actionDock.uploadFile' => 'Fast upload',
			'actionDock.uploadNameTo' => ({required Object name}) => 'Upload ${name} to',
			'actionDock.uploadItemsTo' => ({required Object count}) => 'Upload ${count} files to',
			'actionDock.uploadHere' => 'Upload here',
			'actionDock.copyPath' => 'Copy path',
			'actionDock.copyPathRequiresAgent' => 'Copying the current path needs a Termphin agent session - this connection doesn\'t have one.',
			'actionDock.copyPathUnknown' => 'Couldn\'t find the current directory.',
			'actionDock.uploaded' => ({required Object path}) => 'Uploaded to ${path}',
			'actionDock.uploadedMany' => ({required Object count, required Object path}) => 'Uploaded ${count} files to ${path}',
			'actionDock.pasteUploadedPath' => 'Paste path',
			'actionDock.paste' => 'Paste',
			'actionDock.search' => 'Search',
			'actionDock.copyAll' => 'Copy all',
			'actionDock.copiedAll' => 'Terminal output copied',
			'actionDock.copyAllFailed' => 'Couldn\'t copy the output - it may be too large for the clipboard. Try saving it to a file.',
			'actionDock.saveOutput' => 'Save output',
			'actionDock.saveOutputDialogTitle' => 'Save terminal output',
			'actionDock.outputSaved' => 'Terminal output saved',
			'actionDock.saveOutputFailed' => ({required Object error}) => 'Couldn\'t save the output: ${error}',
			'actionDock.nothingToCopy' => 'The terminal is empty.',
			'actionDock.split' => 'Split',
			'actionDock.zoom' => 'Zoom pane',
			'share.uploadTo' => 'Upload to',
			'share.uploadManyTo' => ({required Object count}) => 'Upload ${count} files to',
			'share.searchHint' => 'Search machines',
			'share.noFiles' => 'Couldn\'t read the shared files.',
			'share.textOnly' => 'Only files can be sent to a server. Share a file instead.',
			'share.connecting' => ({required Object name}) => 'Connecting to ${name}',
			'share.connectFailed' => 'Couldn\'t connect',
			'share.uploading' => 'Uploading',
			'share.fileOf' => ({required Object index, required Object count}) => 'File ${index} of ${count}',
			'share.done' => 'Uploaded',
			'terminalSearch.hint' => 'Search the output',
			'terminalSearch.matchCount' => ({required Object current, required Object total}) => '${current}/${total}',
			'terminalSearch.noMatches' => 'None',
			'terminalSearch.matchCase' => 'Match case',
			'terminalSearch.older' => 'Older match',
			'terminalSearch.newer' => 'Newer match',
			'terminalSearch.close' => 'Close search',
			'commandPalette.searchHintSnippets' => 'Search snippets…',
			'commandPalette.empty' => 'Nothing here yet',
			'commandPalette.noResults' => 'No matches',
			'commandPalette.enterToRun' => 'Enter to run',
			'commandPalette.insertSnippetTitle' => 'Insert snippet',
			'background.channelName' => 'Active sessions',
			'background.channelDescription' => 'Shown while Termphin keeps SSH sessions and tunnels connected in the background.',
			'background.notificationTitleOne' => '1 session connected',
			'background.notificationTitleOther' => ({required Object count}) => '${count} sessions connected',
			'background.tunnelsTitleOne' => '1 tunnel on',
			'background.tunnelsTitleOther' => ({required Object count}) => '${count} tunnels on',
			'background.notificationText' => 'Tap to return',
			'analyticsConsent.legalNotice' => 'By continuing you accept the terms of service and the privacy policy.',
			'analyticsConsent.privacyLink' => 'Privacy policy',
			'analyticsConsent.termsLink' => 'Terms of service',
			'analyticsConsent.askTitle' => 'Help improve Termphin?',
			'analyticsConsent.askBody' => 'Share anonymous stats on which features get used, and crash reports. Never what you type, see or connect to.',
			'analyticsConsent.askYes' => 'Sure',
			'analyticsConsent.askNo' => 'No thanks',
			'onboarding.welcomeTitle' => 'Welcome to Termphin',
			'onboarding.welcomeBody' => 'An SSH client whose sessions survive a dropped connection. Lock the phone, lose signal, come back - your shell is still there.',
			'onboarding.welcomeBodyDesktop' => 'An SSH client whose sessions survive a dropped connection. Close the lid, change networks, come back - your shell is still there.',
			'onboarding.stepWelcome' => 'Welcome',
			'onboarding.stepServer' => 'Your server',
			'onboarding.stepAgent' => 'How it works',
			'onboarding.agentTitle' => 'Your shell stays on the server',
			'onboarding.agentBody' => 'When you first connect, Termphin adds a small helper to your server: the Termphin agent. It keeps your sessions running.',
			'onboarding.agentBodyDesktop' => 'When you first connect, Termphin adds a small helper to your server: the Termphin agent. It keeps your sessions running, the ones on this computer too.',
			'onboarding.agentSwitch' => 'Use the Termphin agent',
			'onboarding.agentSwitchOn' => 'You can change this later in Settings',
			'onboarding.agentSwitchOff' => 'Nothing is installed on your servers',
			'onboarding.agentOnly' => 'Only with the agent',
			'onboarding.agentOnlySurvive' => 'Sessions that survive a lost connection',
			'onboarding.agentOnlyDevices' => 'The same session on your other devices',
			'onboarding.agentOnlyAlerts' => 'Alerts from long commands and AI agents',
			'onboarding.agentOnlyFolder' => 'Uploads to the folder you are in',
			'onboarding.agentOnlyLive' => 'Live status of your machines',
			'onboarding.pro' => 'Pro',
			'onboarding.agentFacts' => 'A program under 1 MB in your home folder. No root, no open ports, open source.',
			'onboarding.agentWithout' => 'Without it you still have the terminal, files, port forwarding and snippets.',
			'onboarding.stepOf' => ({required Object step, required Object total}) => 'Step ${step} of ${total}',
			'onboarding.keyContinue' => 'to continue',
			'onboarding.keyFinish' => 'to finish',
			'onboarding.targetLabel' => 'Add one now',
			'onboarding.targetHelper' => 'Optional. The machine form opens filled in with it.',
			'onboarding.sshConfigTitle' => 'Found in ~/.ssh/config',
			'onboarding.sshConfigSubtitle' => 'The ticked ones are added with the keys they sign in with.',
			'onboarding.sshConfigNoKey' => 'no key found, add it by hand',
			'onboarding.sshConfigEncrypted' => 'its key has a passphrase, add it by hand',
			'onboarding.sshConfigUnreadable' => 'its key file cannot be read',
			'onboarding.sshConfigAlready' => 'already added',
			'onboarding.sshConfigJumpHost' => 'its jump host has to be added by hand first',
			'onboarding.getStarted' => 'Get started',
			'onboarding.serverTitle' => 'Do you have a server?',
			'onboarding.serverBody' => 'Termphin connects over SSH to machines you run.',
			'onboarding.serverYes' => 'Yes, I have one',
			'onboarding.serverYesSubtitle' => 'A VPS, a Raspberry Pi, a machine at work - anything you can SSH into.',
			'onboarding.serverNotYet' => 'Not yet',
			'onboarding.serverNotYetSubtitle' => 'See where to get one.',
			'onboarding.permissionsTitle' => 'A few things to set up',
			'onboarding.permissionsBody' => 'All optional, and all changeable later in Settings.',
			'onboarding.backgroundTitle' => 'Unrestricted battery use',
			'onboarding.backgroundSubtitle' => 'Lets the system keep Termphin running so SSH sessions survive when you switch apps or lock the screen.',
			'onboarding.notificationsTitle' => 'Notifications',
			'onboarding.notificationsSubtitle' => 'Shows what sessions are running and how downloads are getting on.',
			'onboarding.localNetworkTitle' => 'Local network access',
			'onboarding.localNetworkSubtitle' => 'Lets you reach machines on the network you\'re connected to. Skip it if yours are all elsewhere.',
			'onboarding.continueAction' => 'Continue',
			'onboarding.finish' => 'Finish',
			'onboarding.back' => 'Back',
			'onboarding.signInLink' => 'Already use Termphin? Sign in',
			'onboarding.unlockTitle' => 'Unlock your machines',
			'onboarding.unlockBody' => 'Your account syncs your machines, keys and snippets. Enter your sync passphrase to bring them to this device.',
			'onboarding.unlockAction' => 'Unlock',
			'onboarding.notNow' => 'Not now',
			'serverGuide.title' => 'Where to get a server',
			'serverGuide.computerTitle' => 'Your own computer',
			'serverGuide.computerBody' => 'Turn on SSH: Remote Login on a Mac, OpenSSH Server on Windows or Linux. Then add its address here.',
			'serverGuide.cloudTitle' => 'A cloud server',
			'serverGuide.cloudBody' => 'Any Linux VPS works. The provider gives you an address, a username and a password or key.',
			'whatsNew.gotIt' => 'Got it',
			'whatsNew.nowAvailable' => 'Now available',
			'whatsNew.next' => 'Next',
			'hostKey.newTitle' => 'Unknown host',
			'hostKey.changedTitle' => 'Host key changed',
			'hostKey.newBody' => 'Termphin has not connected to this address before. Check that the fingerprint matches the server before you connect. Connecting once does not save this host, so Termphin asks again after the tab is closed.',
			'hostKey.changedBody' => 'The key this address presented is not the one Termphin pinned. A rebuilt server or a rotated key looks like this - so does someone sitting between you and it.',
			'hostKey.changedWarning' => 'Only accept this if you know the server\'s key changed.',
			'hostKey.endpoint' => ({required Object host, required Object port}) => '${host}:${port}',
			'hostKey.fingerprintLabel' => 'Fingerprint',
			'hostKey.pinnedLabel' => 'Previously pinned',
			'hostKey.verifyHint' => 'On the server, ssh-keygen -lf its host key file prints the same fingerprint.',
			'hostKey.accept' => 'Accept and remember',
			'hostKey.acceptOnce' => 'Connect once',
			'hostKey.acceptChanged' => 'Accept new key',
			'hostKey.reject' => 'Do not connect',
			'keyboardInteractive.title' => 'The server is asking',
			'keyboardInteractive.fallbackPrompt' => 'Response',
			'keyboardInteractive.submit' => 'Send',
			'manual.title' => 'Manual',
			'manual.loadFailed' => 'Could not load the manual.',
			'manual.loadFailedBody' => 'Check your connection and try again.',
			'manual.retry' => 'Try again',
			'manual.openInBrowser' => 'Open in browser',
			'manual.openFailed' => 'Could not open the link.',
			'manual.howToFix' => 'How to fix this',
			'manual.troubleshooting' => 'Troubleshooting guide',
			'manual.readMore' => 'Read more in the manual',
			'manual.whatIsThis' => 'What is this?',
			'tagMigration.title' => 'Convert tags to groups',
			'tagMigration.explanation' => 'Tags have been replaced by groups. Each machine and snippet now belongs to a single group. Choose which tags to convert into groups.',
			'tagMigration.multipleTagsNotice' => 'Records with several tags will join the first of their tags kept in this list.',
			'tagMigration.usageCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} record', other: '${n} records', ), 
			'tagMigration.createGroups' => 'Create groups',
			'tagMigration.startFresh' => 'Start fresh',
			'tagMigration.skipDialogTitle' => 'Discard tags?',
			'tagMigration.skipDialogMessage' => 'Your tags will be discarded and cannot be restored. All machines and snippets will be moved to General.',
			'tagMigration.skipDialogConfirm' => 'Discard tags',
			'selection.countSelected' => ({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${count} selected', other: '${count} selected', ), 
			'selection.moveToGroup' => 'Move to group',
			'selection.clear' => 'Clear selection',
			'selection.selectAll' => 'Select all',
			'selection.deleteTitle' => ({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Delete ${count} item?', other: 'Delete ${count} items?', ), 
			'selection.deleteConfirm' => 'This cannot be undone.',
			'selection.deleteAnyway' => 'Delete anyway',
			'selection.moved' => ({required num n, required Object count, required Object group}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Moved ${count} to ${group}', other: 'Moved ${count} to ${group}', ), 
			'selection.deleted' => ({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Deleted ${count} item', other: 'Deleted ${count} items', ), 
			'selection.machinesInUseBody' => ({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 machine connects through one you are deleting and will stop connecting:', other: '${count} machines connect through one you are deleting and will stop connecting:', ), 
			'selection.keysInUseBody' => ({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 machine uses a key you are deleting and will stop connecting:', other: '${count} machines use a key you are deleting and will stop connecting:', ), 
			'selection.inUseTitle' => 'Still in use',
			'selection.more' => 'More',
			'globalSearch.hint' => 'Search everything',
			'globalSearch.back' => 'Back',
			'globalSearch.clear' => 'Clear',
			'globalSearch.machines' => 'Machines',
			'globalSearch.sessions' => 'Sessions',
			'globalSearch.groups' => 'Groups',
			'globalSearch.tunnels' => 'Tunnels',
			'globalSearch.snippets' => 'Snippets',
			'globalSearch.keys' => 'Keys',
			'globalSearch.recentMachines' => 'Recent machines',
			'globalSearch.openSessions' => 'Open sessions',
			'globalSearch.emptyHint' => 'Find machines by name, address or username, and sessions, groups, tunnels, snippets and keys by name.',
			'globalSearch.noResults' => ({required Object query}) => 'Nothing matches "${query}"',
			'globalSearch.inGroup' => ({required Object group}) => 'In ${group}',
			'globalSearch.leaveGroup' => 'Search everything again',
			'globalSearch.machineCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} machine', other: '${n} machines', ), 
			'globalSearch.tunnelCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} tunnel', other: '${n} tunnels', ), 
			'globalSearch.snippetCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} snippet', other: '${n} snippets', ), 
			'globalSearch.keyCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} key', other: '${n} keys', ), 
			'globalSearch.emptyGroup' => 'Empty',
			'globalSearch.quickConnect' => 'Quick connect',
			'globalSearch.quickConnectTo' => ({required Object target}) => 'Connect to ${target}',
			'globalSearch.quickConnectHint' => 'Not saved, no agent',
			'globalSearch.quickConnectSave' => 'Save as a machine',
			'globalSearch.quickConnectSaveHint' => 'Opens the form with this filled in',
			'commands.globalSearch' => 'Search everything',
			'commands.newMachine' => 'New machine',
			'commands.newSession' => 'New session',
			'commands.closeTab' => 'Close tab',
			'commands.nextTab' => 'Next tab',
			'commands.previousTab' => 'Previous tab',
			'commands.selectTab' => 'Go to tab 1–9',
			'commands.findInTerminal' => 'Find in terminal',
			'commands.uploadFile' => 'Fast upload',
			'commands.typePassword' => 'Type a saved password',
			'commands.zoomIn' => 'Larger text',
			'commands.zoomOut' => 'Smaller text',
			'commands.zoomReset' => 'Default text size',
			'commands.openSettings' => 'Settings',
			'commands.toggleSidebar' => 'Show or hide the sidebar',
			'commands.showShortcuts' => 'Keyboard shortcuts',
			'commands.openManual' => 'Manual',
			'commands.shortcutsTitle' => 'Keyboard shortcuts',
			'commands.shortcutsGeneral' => 'General',
			'commands.shortcutsTerminal' => 'Terminal',
			'commands.shortcutsFiles' => 'Files',
			'commands.endSession' => 'End session',
			'commands.toggleFiles' => 'Switch between terminal and files',
			'commands.shortcutsCopy' => 'Copy the selection',
			'commands.shortcutsPaste' => 'Paste',
			'commands.shortcutsSelectAll' => 'Select all',
			'commands.quit' => 'Quit Termphin',
			'commands.splitRight' => 'Split right',
			'commands.splitDown' => 'Split down',
			'commands.focusPaneLeft' => 'Pane to the left',
			'commands.focusPaneRight' => 'Pane to the right',
			'commands.focusPaneUp' => 'Pane above',
			'commands.focusPaneDown' => 'Pane below',
			'commands.resizePaneLeft' => 'Move the divider left',
			'commands.resizePaneRight' => 'Move the divider right',
			'commands.resizePaneUp' => 'Move the divider up',
			'commands.resizePaneDown' => 'Move the divider down',
			'commands.zoomPane' => 'Zoom the pane',
			'commands.shortcutsPanes' => 'Split panes',
			'window.minimize' => 'Minimize',
			'window.maximize' => 'Maximize',
			'window.restore' => 'Restore',
			'window.close' => 'Close',
			'window.menuApp' => 'Termphin',
			'window.menuView' => 'View',
			'window.menuHelp' => 'Help',
			'window.menuSession' => 'Session',
			'window.menuFiles' => 'Files',
			'window.menuMachines' => 'Machines',
			'window.menuTunnels' => 'Tunnels',
			'window.menuSnippets' => 'Snippets',
			'window.menuKeys' => 'Keys',
			'window.menuSettings' => 'Settings',
			'window.releaseNotes' => 'What\'s new',
			'window.checkForUpdates' => 'Check for updates…',
			'window.reportIssue' => 'Report an issue',
			'window.search' => 'Search',
			'window.trayShow' => 'Show Termphin',
			'window.trayNoSessions' => 'No connected sessions',
			'window.trayNewSession' => 'New session',
			'window.trayTooltip' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, zero: 'Termphin', one: 'Termphin - ${n} session connected', other: 'Termphin - ${n} sessions connected', ), 
			'window.closeAskTitle' => 'Keep Termphin running?',
			'window.closeAskBody' => 'With the window closed, Termphin can stay in the tray and keep your sessions connected. You can change this in Settings.',
			'window.closeAskKeep' => 'Keep running',
			'window.closeAskQuit' => 'Quit',
			'window.quitConfirmTitle' => 'Quit Termphin?',
			'window.quitConfirmBody' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} connected session will be closed. A session kept on the server stays there to resume.', other: '${n} connected sessions will be closed. Sessions kept on the server stay there to resume.', ), 
			_ => null,
		} ?? switch (path) {
			'window.quitConfirm' => 'Quit',
			'contextMenu.copy' => 'Copy',
			'contextMenu.paste' => 'Paste',
			'contextMenu.selectAll' => 'Select all',
			'contextMenu.find' => 'Find…',
			'contextMenu.clearSelection' => 'Clear selection',
			'contextMenu.connect' => 'Connect',
			'contextMenu.edit' => 'Edit',
			'contextMenu.delete' => 'Delete',
			'contextMenu.select' => 'Select',
			'contextMenu.duplicate' => 'Duplicate',
			'contextMenu.showInFolder' => 'Show in folder',
			'frameStats.summary' => ({required Object frames, required Object ui, required Object raster, required Object slow}) => '${frames} frames · ui ${ui} ms · raster ${raster} ms · ${slow} slow',
			'frameStats.glyphAtlas' => 'glyph atlas · tap for text',
			'frameStats.paragraphs' => 'text · tap for glyph atlas',
			'account.live.title' => 'Live status',
			'account.live.subtitle' => 'Online machines and what their sessions are doing, without connecting. Turned on machine by machine.',
			'account.live.proHint' => 'Online machines and live sessions, without connecting',
			'account.section' => 'Account',
			'account.signIn' => 'Sign in',
			'account.signInSubtitle' => 'For Pro: notifications from your AI agents and servers, and sync',
			'account.title' => 'Account',
			'account.intro' => 'An account is only needed for Pro. Everything else works without one.',
			'account.introOtherDevice' => 'Sign in with the account from your other device. With sync on, your machines show up here. Sync is part of Pro.',
			'account.continueWithGoogle' => 'Continue with Google',
			'account.continueWithApple' => 'Continue with Apple',
			'account.continueWithGitHub' => 'Continue with GitHub',
			'account.agreeNotice' => 'By signing in or creating an account you agree to the terms of service and the privacy policy.',
			'account.browser.intro' => 'Sign in on your account page in the browser, with Google, GitHub, Apple or email, then type the code shown here.',
			'account.browser.start' => 'Sign in with your browser',
			'account.browser.code' => 'Your code',
			'account.browser.waiting' => 'Type this code on the page in your browser and confirm it…',
			'account.browser.openAgain' => 'Open the page again',
			'account.orEmail' => 'Or with an email address',
			'account.email' => 'Email',
			'account.password' => 'Password',
			'account.signInWithEmail' => 'Sign in',
			'account.createAccount' => 'Create account',
			'account.forgotPassword' => 'Forgot password?',
			'account.signedInWith' => ({required Object provider}) => 'Signed in with ${provider}',
			'account.planPro' => 'Termphin Pro',
			'account.planFree' => 'Free plan',
			'account.providerGoogle' => 'Google',
			'account.providerApple' => 'Apple',
			'account.providerGitHub' => 'GitHub',
			'account.providerPassword' => 'email and password',
			'account.signOut' => 'Sign out',
			'account.manageOnWeb' => 'Manage on the web',
			'account.manageOnWebSubtitle' => 'Your account, Pro, sync and servers, from any browser',
			'account.deleteAccount' => 'Delete account',
			'account.deleteTitle' => 'Delete your account?',
			'account.deleteMessage' => 'Your account and everything stored with it are deleted for good. Machines and keys on this device stay.',
			'account.deleteRenewsTitle' => 'Pro keeps renewing',
			'account.deleteRenewsMessage' => 'Deleting your account does not cancel a Pro subscription bought in the store. The store keeps charging for it until you cancel it in your subscriptions. One bought on the web is cancelled with the account.',
			'account.deleteAnyway' => 'Delete anyway',
			'account.deleteConfirm' => 'Delete account',
			'account.passwordToDelete' => 'Enter your password to delete the account',
			'account.deleted' => 'Account deleted',
			'account.signedOut' => 'Signed out',
			'account.verifyTitle' => 'Confirm your email',
			'account.verifyBody' => ({required Object email}) => 'We sent a link to ${email}. Open it to confirm the address; Pro needs a confirmed one.',
			'account.verifyResend' => 'Send again',
			'account.verifySent' => ({required Object email}) => 'Sent again to ${email}.',
			'account.verifyCheck' => 'I have confirmed it',
			'account.verifyNotYet' => 'Not confirmed yet. Open the link in the email first.',
			'account.verifyDone' => 'Email confirmed',
			'account.unavailable' => 'Accounts are not available in this build.',
			'account.pro.title' => 'Termphin Pro',
			'account.pro.restore' => 'Restore purchases',
			'account.pro.unavailable' => 'Pro cannot be bought in this build.',
			'account.pro.badge' => 'Pro',
			'account.pro.activeBadge' => 'Active',
			'account.pro.failed' => 'The purchase did not go through.',
			'account.pro.thanks' => 'Pro is on. Thank you.',
			'account.pro.offerTitle' => 'Get Termphin Pro',
			'account.pro.offerBody' => 'Agent alerts, live machines and sync',
			'account.pro.activeSummary' => 'Thank you for supporting Termphin.',
			'account.pro.see' => 'See Pro',
			'account.pro.manage' => 'Manage subscription',
			'account.pro.upgradeLifetime' => 'Upgrade to Lifetime',
			'account.pro.upgradeLifetimeSubtitle' => 'One-time purchase, no renewal',
			'account.pro.boughtOnWeb' => 'Bought on the web',
			'account.pro.boughtOnWebSubtitle' => 'Manage or cancel it in your account on the web.',
			'account.pro.granted' => 'Pro from a code',
			'account.pro.grantedSubtitle' => 'Nothing to pay or cancel.',
			'account.pro.grantedUntil' => ({required Object date}) => 'Until ${date}. Nothing to pay or cancel.',
			'account.pro.paywall.tagline' => 'Know when your agent needs you',
			'account.pro.paywall.upgradeHeadline' => 'Pro, without renewals',
			'account.pro.paywall.agentsTitle' => 'Your AI agents reach you',
			'account.pro.paywall.agentsBody' => 'Claude Code or Codex asks a question, wants permission or is done: you get it with what it said.',
			'account.pro.paywall.commandsTitle' => 'Know when a command finishes',
			'account.pro.paywall.commandsBody' => 'Builds, backups, updates: a notification when a long one ends, even with Termphin closed.',
			'account.pro.paywall.liveTitle' => 'Your machines, live',
			'account.pro.paywall.liveBody' => 'See which machines are online, which sessions are open and which one is waiting for you, without connecting.',
			'account.pro.paywall.syncTitle' => 'Sync across your devices',
			'account.pro.paywall.syncBody' => 'Machines, keys, snippets and groups everywhere, end-to-end encrypted with a passphrase only you know.',
			'account.pro.paywall.supportTitle' => 'Keep Termphin going',
			'account.pro.paywall.supportBody' => 'Everything else stays free and open source. Pro pays for the servers and the work.',
			'account.pro.paywall.yearly' => 'Yearly',
			'account.pro.paywall.monthly' => 'Monthly',
			'account.pro.paywall.lifetime' => 'Lifetime',
			'account.pro.paywall.perYear' => ({required Object price}) => '${price} a year',
			'account.pro.paywall.perMonth' => ({required Object price}) => '${price} a month',
			'account.pro.paywall.perWeek' => ({required Object price}) => '${price} a week',
			'account.pro.paywall.perDay' => ({required Object price}) => '${price} a day',
			'account.pro.paywall.saveShort' => ({required Object percent}) => '${percent}% OFF',
			'account.pro.paywall.perYearShort' => '/yr',
			'account.pro.paywall.perMonthShort' => '/mo',
			'account.pro.paywall.perMonthCompact' => ({required Object price}) => '${price}/mo',
			'account.pro.paywall.perYearCompact' => ({required Object price}) => '${price}/yr',
			'account.pro.paywall.billedMonthly' => 'Billed monthly',
			'account.pro.paywall.lifetimeDetail' => 'One-time purchase',
			'account.pro.paywall.subscribe' => 'Continue',
			'account.pro.paywall.signInFirst' => 'Sign in to continue',
			'account.pro.paywall.noOffers' => 'Prices could not be loaded.',
			'account.pro.paywall.signInForPrices' => 'Sign in to see the plans and their prices in your store.',
			'account.pro.paywall.retry' => 'Try again',
			'account.pro.paywall.terms' => 'Terms',
			'account.pro.paywall.privacy' => 'Privacy',
			'account.pro.paywall.close' => 'Close',
			'account.pro.paywall.trialHero' => ({required Object days}) => 'Try Pro free for ${days} days',
			'account.pro.paywall.startTrial' => ({required Object days}) => 'Try free for ${days} days',
			'account.pro.paywall.startTrialShort' => 'Try free',
			'account.pro.paywall.termsTrial' => ({required Object days, required Object price}) => 'Free for ${days} days, then ${price}. Renews until you cancel.',
			'account.pro.paywall.termsRenewing' => ({required Object price}) => '${price}, renews until you cancel.',
			'account.pro.paywall.termsLifetime' => 'One-time purchase, no renewal.',
			'account.pro.paywall.termsIntro' => ({required Object intro, required Object price}) => '${intro}, then ${price}. Renews until you cancel.',
			'account.pro.paywall.termsTrialIntro' => ({required Object days, required Object intro, required Object price}) => 'Free for ${days} days, then ${intro}, then ${price}. Renews until you cancel.',
			'account.pro.paywall.introFor' => ({required Object price, required Object duration}) => '${price} for ${duration}',
			'account.pro.paywall.introEvery' => ({required Object price, required Object period, required Object duration}) => '${price} every ${period} for ${duration}',
			'account.pro.paywall.introThen' => ({required Object duration, required Object price}) => 'for ${duration}, then ${price}',
			'account.pro.paywall.introHero' => ({required Object percent, required Object duration}) => '${percent}% off your first ${duration}',
			'account.pro.paywall.normalPrice' => ({required Object price}) => 'Normally ${price}',
			'account.pro.paywall.introDays' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} day', other: '${n} days', ), 
			'account.pro.paywall.introWeeks' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} week', other: '${n} weeks', ), 
			'account.pro.paywall.introMonths' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} month', other: '${n} months', ), 
			'account.pro.paywall.introYears' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} year', other: '${n} years', ), 
			'account.pro.paywall.upgradeKeepsSubscription' => 'This does not cancel your current subscription. Cancel it in your store account so it does not renew.',
			'account.pro.paywall.nothingToRestore' => 'No purchase to restore on this account',
			'account.pro.already' => 'You already have Pro.',
			'account.pro.getOnPhoneBody' => 'Get Pro on the web, or in Termphin on your phone or tablet. It works here as soon as you sign in with the same account.',
			'account.pro.onTheWeb' => 'Get Pro on the web',
			'account.pro.googlePlay' => 'Google Play',
			'account.pro.appStore' => 'App Store',
			'account.sync.title' => 'Sync',
			'account.sync.off' => 'Keep machines, keys, snippets and groups the same on every device, see live sessions from all of them, and open the right session from any notification. End-to-end encrypted with a passphrase only you know.',
			'account.sync.needsSyncTitle' => 'Sync is off',
			'account.sync.needsSyncLive' => 'Your other devices see these sessions only with sync on.',
			'account.sync.turnOn' => 'Turn on sync',
			'account.sync.choose' => 'Choose a sync passphrase',
			'account.sync.chooseHint' => 'At least 8 characters. It cannot be recovered: lose it and the synced copy is lost, though your devices keep theirs.',
			'account.sync.repeat' => 'Repeat the passphrase',
			'account.sync.mismatch' => 'The two passphrases differ.',
			'account.sync.tooShort' => 'Use at least 8 characters.',
			'account.sync.locked' => 'This account syncs. Enter its passphrase to bring this device in.',
			'account.sync.unlock' => 'Enter passphrase',
			'account.sync.passphrase' => 'Sync passphrase',
			'account.sync.syncNow' => 'Sync now',
			'account.sync.syncing' => 'Syncing…',
			'account.sync.onBadge' => 'On',
			'account.sync.auto' => 'Changes sync on their own, on every device.',
			'account.sync.autoLast' => ({required Object time}) => 'Changes sync on their own. Last synced ${time}.',
			'account.sync.failedRetry' => 'The last sync did not go through. It will try again.',
			'account.sync.done' => ({required Object pulled, required Object pushed}) => 'Synced: ${pulled} in, ${pushed} out',
			'account.sync.turnOff' => 'Stop syncing on this device',
			'account.sync.turnOffTitle' => 'Stop syncing on this device?',
			'account.sync.turnOffMessage' => 'This device forgets the passphrase and keeps what it has. The synced copy and your other devices are not touched.',
			'account.sync.verifyFirst' => 'Confirm your email first, then sync can be turned on.',
			'account.sync.failure.wrongPassphrase' => 'Wrong passphrase.',
			'account.sync.failure.notPro' => 'Sync is part of Pro.',
			'account.sync.failure.network' => 'No connection. Try again when you are online.',
			'account.sync.failure.alreadySetUp' => 'Sync was turned on from another device meanwhile. Enter its passphrase.',
			'account.sync.failure.unknown' => 'Sync did not work. Try again.',
			'account.sync.failure.turnedOff' => 'Sync was turned off from another device.',
			'account.sync.failure.passphraseChanged' => 'Sync has a new passphrase now.',
			'account.sync.confirming' => 'Confirming your Pro with the server…',
			'account.sync.lagging' => 'Your Pro is on, but the server has not confirmed it yet. It usually takes a few seconds.',
			'account.sync.retry' => 'Try again',
			'account.sync.pausedBadge' => 'Paused',
			'account.sync.paused' => 'Sync is paused because Pro has ended. Everything stays on your devices, and the synced copy waits for you: renew Pro and it picks up where it stopped.',
			'account.sync.renew' => 'Renew Pro',
			'account.sync.deleteAll' => 'Delete the synced copy',
			'account.sync.deleteAllTitle' => 'Turn sync off everywhere?',
			'account.sync.deleteAllMessage' => 'This deletes the encrypted copy from the server and turns sync off on all your devices. What is on your devices stays.',
			'account.sync.deleteAllConfirm' => 'Delete and turn off',
			'account.sync.deleted' => 'Sync is off everywhere, and the synced copy is deleted.',
			'account.sync.turnedOffElsewhere' => 'Sync was turned off from another device. Turn it on again to sync this one.',
			'account.sync.rekeyedElsewhere' => 'Sync was started again with a new passphrase on another device. Enter it to bring this device in.',
			'account.sync.forgot' => 'Forgot the passphrase? Start over',
			'account.sync.replaceTitle' => 'This device already has machines',
			'account.sync.replaceBody' => 'Replace them with the ones synced to this account, or keep both?',
			'account.sync.replace' => 'Replace',
			'account.sync.replaceHint' => 'Deletes the machines, keys and snippets that are only on this device.',
			'account.sync.keepBoth' => 'Keep both',
			'account.sync.keepBothHint' => 'This device and the account end up with all of them.',
			'account.failure.invalidEmail' => 'That is not an email address.',
			'account.failure.wrongCredentials' => 'Wrong email or password.',
			'account.failure.emailInUse' => 'There is already an account with this email. Sign in the way you did before.',
			'account.failure.weakPassword' => 'Use a password of at least 6 characters.',
			'account.failure.requiresRecentLogin' => 'Sign in again, then try once more.',
			'account.failure.network' => 'No connection. Try again when you are online.',
			'account.failure.tooManyRequests' => 'Too many attempts. Wait a moment and try again.',
			'account.failure.unavailable' => 'This way of signing in is not available yet.',
			'account.failure.unknown' => 'That did not work. Try again.',
			'account.reset.title' => 'Reset your password',
			'account.reset.body' => 'Enter the email address you signed up with, and we will send you a link to set a new password.',
			'account.reset.send' => 'Send link',
			'account.reset.sentTitle' => 'Check your inbox',
			'account.reset.sentBody' => ({required Object email}) => 'If an account uses ${email}, a link to set a new password is on its way. It can take a minute - look in spam too.',
			'account.reset.resend' => 'Send again',
			'account.reset.back' => 'Back to sign in',
			'serversPanel.thisDevice' => 'This device',
			'serversPanel.iphone' => 'iPhone',
			'serversPanel.ipad' => 'iPad',
			'serversPanel.androidPhone' => 'Android phone',
			'serversPanel.androidTablet' => 'Android tablet',
			'serversPanel.failed' => 'Could not save that. Try again.',
			'serversPanel.phonesTitle' => 'Notifications on your phones and tablets',
			'serversPanel.phonesSubtitle' => 'Choose below which of them get notifications. A machine sends them once you turn them on with the bell next to it.',
			'serversPanel.linkTitle' => 'Phones and tablets',
			'serversPanel.linkSubtitle' => 'Which of your devices get notifications',
			'serversPanel.devicesTitle' => 'Phones and tablets',
			'serversPanel.buttonTooltip' => 'Notifications and live status',
			'serversPanel.hideBell' => 'Hide on all machines',
			'serversPanel.notifications' => 'Notifications',
			'serversPanel.live' => 'Live status',
			'serversPanel.setUp' => ({required Object name}) => 'Done on ${name}',
			'serversPanel.noCurl' => ({required Object name}) => '${name} has no curl, so it cannot send notifications or live status. Install curl there.',
			'serversPanel.noCurlHint' => 'This server has no curl, so nothing is sent. Install curl there.',
			'serversPanel.notReached' => ({required Object name}) => 'Could not reach ${name}. It is set up the next time you connect to it.',
			'serversPanel.deviceMore' => 'More',
			'serversPanel.renameDevice' => 'Rename',
			'serversPanel.resetDeviceName' => 'Use the default name',
			'serversPanel.renameDeviceTitle' => 'Name this device',
			'serversPanel.deviceNameLabel' => 'Name',
			'serversPanel.deviceNameTooLong' => 'Up to 40 characters',
			'agentFeatures.title' => 'Started with an older helper',
			'agentFeatures.body' => 'This session keeps the helper it started with, so it does without:',
			'agentFeatures.longCommandNotice' => 'A notification when a long command finishes',
			'agentFeatures.pushOpensSession' => 'Opening this session from a push',
			'agentFeatures.inPlaceUpdates' => 'Updating on its own without restarting',
			'agentFeatures.wentQuietNotice' => 'A notification when an agent or program stops and may need you',
			'agentFeatures.backgroundNotices' => 'Notifications while Termphin is in the background on iPhone',
			'agentFeatures.deviceInfo' => 'Showing your other devices that this session is open here',
			'agentFeatures.control' => 'Taking control of the session from another device',
			'agentFeatures.hint' => 'A new session has all of them. Programs running here keep running until you close it.',
			'agentFeatures.newSession' => 'Open a new session',
			'proFeature.notificationsTitle' => 'Notifications with Termphin closed',
			'proFeature.notificationsBody' => 'Termphin tells you when a command finishes or a program needs you. With Pro this reaches you even with the session detached and Termphin closed, through a relay that keeps nothing.',
			'proFeature.commandsTitle' => 'Know when a command finishes',
			'proFeature.commandsBody' => 'Start a build, a backup or an update and put the phone away. When it ends you get its name, the server and how long it took - even with the session detached and Termphin closed, through a relay that keeps nothing.',
			'proFeature.seePro' => 'See Pro',
			'proFeature.liveTitle' => 'Your machines, live',
			'proFeature.liveBody' => 'See which machines are online and which sessions are open, working or waiting for you, without connecting. The session list is encrypted on your server and opened only on your devices.',
			'proFeature.aiAgentsTitle' => 'Know what your AI agent needs',
			'proFeature.aiAgentsBody' => 'Claude Code, Codex and other AI coding agents tell Termphin when they need your permission, have a question or are done - with what they said and what is still running. Your sessions list shows it too. Nothing to set up on the server.',
			'proFeature.howItWorks' => 'How it works',
			'proDemo.notifications' => 'A locked phone with notifications from servers arriving: an agent waiting for you, a deploy and a backup finished',
			'proDemo.commands' => 'A locked phone with notifications from servers arriving: a backup finished, then a deploy',
			'proDemo.liveScreenshot' => 'Termphin\'s home screen: machines online, with their sessions working and waiting',
			'proHub.title' => 'Termphin Pro',
			'proHub.row' => 'Termphin Pro',
			'proHub.rowSubtitle' => 'Notifications, live status and sync',
			'proHub.active' => 'Active',
			'proWelcome.title' => 'Welcome to Pro',
			'proWelcome.body' => 'Thank you for backing Termphin. Here is everything that is now yours.',
			'proWelcome.setUp' => 'Set it up',
			'proWelcome.later' => 'Later',
			'legalUpdate.title' => 'Our terms and privacy policy have changed',
			'legalUpdate.gotIt' => 'Got it',
			'updates.upToDate' => 'Termphin is up to date.',
			'updates.checkFailed' => 'Could not check for updates.',
			'updates.availableTitle' => 'Update available',
			'updates.availableMessage' => ({required Object version, required Object build}) => 'Termphin ${version} (build ${build}) is available. Download and install it now?',
			'updates.install' => 'Update',
			'updates.downloadingTitle' => 'Downloading update',
			'updates.downloading' => ({required Object version}) => 'Downloading Termphin ${version}…',
			'updates.verifying' => 'Verifying signature…',
			'updates.progressBytes' => ({required Object received, required Object total, required Object percent}) => '${received} / ${total} MB (${percent}%)',
			'updates.progressUnknown' => ({required Object received}) => '${received} MB',
			'updates.installFailed' => 'Could not install the update.',
			'updates.readyTitle' => 'Update installed',
			'updates.readyMessage' => ({required Object version}) => 'Termphin ${version} is ready. Restart now to use the new version?',
			'updates.restartNow' => 'Restart',
			'updates.later' => 'Later',
			'updates.statusBarAvailable' => ({required Object version}) => 'Update to ${version}',
			'updates.versionLabel' => ({required Object version, required Object build}) => 'v${version} (${build})',
			'certificates.title' => 'Certificate',
			'certificates.add' => 'Add certificate',
			'certificates.addHint' => 'For servers that trust your certificate authority.',
			'certificates.addHintStored' => 'For a key you already have here.',
			'certificates.replace' => 'Replace certificate',
			'certificates.remove' => 'Remove certificate',
			'certificates.removeTitle' => 'Remove certificate?',
			'certificates.removeConfirm' => 'Servers that only trust the certificate will stop letting this key in.',
			'certificates.name' => 'Name',
			'certificates.principals' => 'Principals',
			'certificates.anyone' => 'Any user',
			'certificates.validUntil' => 'Valid until',
			'certificates.validFrom' => 'Valid from',
			'certificates.expired' => 'Expired',
			'certificates.noEnd' => 'Never expires',
			'certificates.daysLeft' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} day left', other: '${n} days left', ), 
			'certificates.hoursLeft' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} hour left', other: '${n} hours left', ), 
			'certificates.minutesLeft' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} minute left', other: '${n} minutes left', ), 
			'certificates.statusLeft' => ({required Object left}) => 'Certificate, ${left}',
			'certificates.statusExpired' => 'Certificate expired',
			'certificates.statusNotYet' => 'Certificate not valid yet',
			'certificates.sheetAbout' => 'The *-cert.pub file your certificate authority made from your public key. Termphin finds the key it belongs to.',
			'certificates.chooseFile' => 'Choose file',
			'certificates.clipboardEmpty' => 'The clipboard is empty.',
			'certificates.fieldHint' => 'ssh-ed25519-cert-v01@openssh.com AAAA…',
			'certificates.forKey' => ({required Object name}) => 'For the key "${name}".',
			'certificates.replaces' => ({required Object name}) => 'Replaces the certificate of the key "${name}".',
			'certificates.besides' => ({required Object name}) => 'For the key "${name}". It comes from another authority, so the certificate already there stays.',
			'certificates.waitsForKey' => 'It will be added together with the key you import.',
			'certificates.noKey' => 'No key here belongs to this certificate. Import its key first.',
			'certificates.otherKey' => 'This certificate was made for another key.',
			'certificates.importOtherKey' => 'The key is imported, but the certificate was made for another key and was left out.',
			'certificates.added' => ({required Object name}) => 'Certificate added to "${name}".',
			'certificates.problemUnreadable' => 'This is not a certificate Termphin can read.',
			'certificates.problemPrivateKey' => 'This is a private key. Add it as a key instead.',
			'certificates.problemPublicKey' => 'This is the public key before signing. Your certificate authority turns it into a certificate.',
			'certificates.problemHost' => 'This certificate is for a server, not for signing in.',
			'certificates.problemUnsupported' => 'Termphin cannot sign in with a certificate for this type of key yet.',
			'passwords.title' => 'Saved passwords',
			'passwords.newTitle' => 'New password',
			'passwords.editTitle' => 'Edit password',
			'passwords.nameLabel' => 'Name',
			'passwords.nameHint' => 'sudo on prod',
			'passwords.secretLabel' => 'Password',
			'passwords.machinesTitle' => 'Use on these machines',
			'passwords.noMachines' => 'No machines yet.',
			'passwords.usedOn' => ({required Object names}) => 'On ${names}',
			'passwords.deleteTitle' => 'Delete password?',
			'passwords.deleteConfirm' => ({required Object name}) => '"${name}" will be deleted here and on every device that syncs with this one.',
			'passwords.deleted' => 'Password deleted',
			'passwords.confirmReason' => 'Use a saved password',
			'passwords.pickTitle' => 'Use which password?',
			'passwords.useSaved' => 'Use a saved password',
			'passwords.linkedSubtitle' => 'Saved password',
			'passwords.unlink' => 'Type a password instead',
			'passwords.typeLabel' => 'Password',
			'passwords.typeSubtitle' => 'Signs in to a machine, or is typed when sudo asks',
			'passwords.badge' => 'Password',
			'passwords.unprotectedTitle' => 'Set a PIN for saved passwords',
			'passwords.unprotectedBody' => 'Without a PIN in Termphin, anyone using this device can type or see them. The PIN locks Termphin too.',
			_ => null,
		};
	}
}
