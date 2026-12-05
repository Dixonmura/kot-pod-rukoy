const githubProjectPath = '/Dixonmura/kot-pod-rukoy';

final githubReleases = Uri.https('github.com', '$githubProjectPath/releases');

bool allowsGithubReleasePage(Uri uri) => uri == githubReleases;
