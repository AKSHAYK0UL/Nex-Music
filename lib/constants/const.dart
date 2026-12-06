const qualitySettingsBox = "qualitysettingsbox";
const thinkBox = "thinkbox";
const themeBox = "themebox";
const userCollection = "users";
const recentsCollection = "recentPlayed";
const favoritesCollection = "favorites";
const playlistCollection = "playlist";
const userPlaylistSongs = "userPlaylistSongs";
const thinkUserData = "thinkUserData";
const savedArtistsCollection = "savedArtists";
const searchHistoryCollection = "searchHistory";
const publicPlaylistsCollection = "publicPlaylists";
const savedPlaylistsCollection = "savedPlaylists";
const lyricsSyncOffsetsCollection = "lyric_sync_offsets";
const lyricsSyncOffsetsBox = "lyricsSyncOffsets";

//  CDN Cache
// Global (non-user-scoped) Firestore collection for caching YouTube playlists.
const cdnPlaylistCacheCollection = "Playlist_cache_CDN";

// Global (non-user-scoped) Firestore collection for caching YouTube albums.
const cdnAlbumCacheCollection = "Album_cache_CDN";

// Hive box for persisting CDN preference (enabled/disabled by the user).
const cdnPreferenceBox = "cdnPreferenceBox";

// Hive box for persisting paused downloads across app restarts.
const pausedDownloadsBox = "pausedDownloadsBox";

// Hive box for persisting YouTube Music authentication cookie.
const ytMusicCookieBox = "ytMusicCookieBox";
const ytMusicCookieKey = "ytMusicCookie";

// Hive box for saved result-filter sort selections.
const resultFilterPreferencesBox = "resultFilterPreferencesBox";
