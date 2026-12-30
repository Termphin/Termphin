/// Where the public side of the project lives.
///
/// Issues live on the app's own public repository (`Termphin/Termphin`), so a
/// bug report lands somewhere public and searchable rather than in one
/// mailbox. The mailto rows in Settings stay for anything the user would
/// rather not write in the open.
class ProjectUrls {
  const ProjectUrls._();

  static const repository = 'https://github.com/Termphin/Termphin';
  static const issues = '$repository/issues';
  static const contributing = '$repository/blob/main/CONTRIBUTING.md';
  static const license = '$repository/blob/main/LICENSE';

  /// The community on Reddit.
  static const reddit = 'https://www.reddit.com/r/termphin/';

  /// The web account page, where the account can be managed and deleted from
  /// a browser too.
  static const accountPage = 'https://app.termphin.dev';

  /// Termphin's listing on Google Play.
  static const googlePlay =
      'https://play.google.com/store/apps/details?id=dev.termphin.termphin';

  /// Termphin's listing on the App Store.
  static const appStore = 'https://apps.apple.com/app/id6813191168';

  /// Termphin's product ID in the Microsoft Store.
  static const microsoftStoreId = '9NFQM1RW2MQT';
}
