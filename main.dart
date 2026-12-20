import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

void main() => runApp(const JihadMediaApp());

// Get a free API key from https://www.pexels.com/api/
// Replace the text below with your own key.
const String pexelsApiKey = 'YOUR_PEXELS_API_KEY';

class JihadMediaApp extends StatelessWidget {
  const JihadMediaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Jihad Media',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const MediaHomePage(),
    );
  }
}

class MediaHomePage extends StatefulWidget {
  const MediaHomePage({super.key});

  @override
  State<MediaHomePage> createState() => _MediaHomePageState();
}

class _MediaHomePageState extends State<MediaHomePage> {
  final TextEditingController _searchController =
      TextEditingController(text: 'nature');
  final Dio _dio = Dio();
  List<dynamic> _photos = [];
  List<dynamic> _videos = [];
  bool _loadingPhotos = false;
  bool _loadingVideos = false;
  String? _photoError;
  String? _videoError;

  @override
  void initState() {
    super.initState();
    _searchPhotos('nature');
    _searchVideos('nature');
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasApiKey =>
      pexelsApiKey.trim().isNotEmpty &&
      pexelsApiKey != 'YOUR_PEXELS_API_KEY';

  Future<void> _searchPhotos(String query) async {
    if (!_hasApiKey) {
      setState(() => _photoError = 'আগে main.dart ফাইলে Pexels API key বসাও।');
      return;
    }
    setState(() {
      _loadingPhotos = true;
      _photoError = null;
    });
    try {
      final response = await _dio.get(
        'https://api.pexels.com/v1/search',
        queryParameters: {'query': query, 'per_page': 30},
        options: Options(headers: {'Authorization': pexelsApiKey}),
      );
      setState(() => _photos = response.data['photos'] as List<dynamic>);
    } catch (e) {
      setState(() => _photoError = 'ছবি লোড হয়নি। ইন্টারনেট/API key পরীক্ষা করো।');
    } finally {
      if (mounted) setState(() => _loadingPhotos = false);
    }
  }

  Future<void> _searchVideos(String query) async {
    if (!_hasApiKey) {
      setState(() => _videoError = 'আগে main.dart ফাইলে Pexels API key বসাও।');
      return;
    }
    setState(() {
      _loadingVideos = true;
      _videoError = null;
    });
    try {
      final response = await _dio.get(
        'https://api.pexels.com/videos/search',
        queryParameters: {'query': query, 'per_page': 20},
        options: Options(headers: {'Authorization': pexelsApiKey}),
      );
      setState(() => _videos = response.data['videos'] as List<dynamic>);
    } catch (e) {
      setState(() => _videoError = 'ভিডিও লোড হয়নি। ইন্টারনেট/API key পরীক্ষা করো।');
    } finally {
      if (mounted) setState(() => _loadingVideos = false);
    }
  }

  void _searchAll() {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    _searchPhotos(query);
    _searchVideos(query);
    FocusScope.of(context).unfocus();
  }

  Future<void> _downloadMedia(String url, {required bool isVideo}) async {
    try {
      final hasAccess = await Gal.hasAccess();
      if (!hasAccess) {
        final granted = await Gal.requestAccess();
        if (!granted) {
          _showMessage('গ্যালারিতে সেভ করার অনুমতি পাওয়া যায়নি।');
          return;
        }
      }

      final directory = await getTemporaryDirectory();
      final extension = isVideo ? 'mp4' : 'jpg';
      final file = File(
        '${directory.path}/jihad_media_${DateTime.now().millisecondsSinceEpoch}.$extension',
      );
      await _dio.download(url, file.path);

      if (isVideo) {
        await Gal.putVideo(file.path, album: 'Jihad Media');
      } else {
        await Gal.putImage(file.path, album: 'Jihad Media');
      }
      _showMessage('ডাউনলোড হয়েছে — Gallery-এর Jihad Media অ্যালবামে দেখো।');
    } catch (e) {
      _showMessage('ডাউনলোড করা যায়নি। আবার চেষ্টা করো।');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Jihad Media',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.photo_library_outlined), text: 'ছবি'),
              Tab(icon: Icon(Icons.play_circle_outline), text: 'ভিডিও'),
            ],
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _searchAll(),
                      decoration: InputDecoration(
                        hintText: 'ছবি বা ভিডিও খুঁজুন...',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _searchAll,
                    icon: const Icon(Icons.search),
                    tooltip: 'Search',
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildPhotoGrid(),
                  _buildVideoFeed(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoGrid() {
    if (_loadingPhotos) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_photoError != null) return _errorView(_photoError!);
    if (_photos.isEmpty) return const Center(child: Text('কোনো ছবি পাওয়া যায়নি।'));

    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.78,
      ),
      itemCount: _photos.length,
      itemBuilder: (context, index) {
        final photo = _photos[index] as Map<String, dynamic>;
        final src = photo['src'] as Map<String, dynamic>;
        final imageUrl = src['large'] as String;
        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(imageUrl, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const Center(child: Icon(Icons.broken_image))),
              Positioned(
                right: 6,
                bottom: 6,
                child: IconButton.filled(
                  onPressed: () => _downloadMedia(imageUrl, isVideo: false),
                  icon: const Icon(Icons.download),
                  tooltip: 'ছবি ডাউনলোড',
                ),
              ),
              Positioned(
                left: 8,
                right: 48,
                bottom: 12,
                child: Text(
                  'ছবি: ${photo['photographer'] ?? 'Unknown'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    shadows: [Shadow(blurRadius: 5, color: Colors.black)],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVideoFeed() {
    if (_loadingVideos) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_videoError != null) return _errorView(_videoError!);
    if (_videos.isEmpty) return const Center(child: Text('কোনো ভিডিও পাওয়া যায়নি।'));

    return PageView.builder(
      scrollDirection: Axis.vertical,
      itemCount: _videos.length,
      itemBuilder: (context, index) {
        final video = _videos[index] as Map<String, dynamic>;
        final files = video['video_files'] as List<dynamic>;
        final usable = files.where((f) =>
          (f as Map<String, dynamic>)['file_type'] == 'video/mp4'
        ).toList();
        if (usable.isEmpty) {
          return const Center(child: Text('এই ভিডিওটি চালানো যাচ্ছে না।'));
        }
        usable.sort((a, b) {
          final aw = (a as Map<String, dynamic>)['width'] ?? 0;
          final bw = (b as Map<String, dynamic>)['width'] ?? 0;
          return (bw as int).compareTo(aw as int);
        });
        final videoUrl = (usable.first as Map<String, dynamic>)['link'] as String;
        final imageUrl = video['image'] as String?;
        return Stack(
          fit: StackFit.expand,
          children: [
            VideoPlayerCard(videoUrl: videoUrl, thumbnail: imageUrl),
            Positioned(
              right: 14,
              bottom: 28,
              child: Column(
                children: [
                  IconButton.filled(
                    onPressed: () => _downloadMedia(videoUrl, isVideo: true),
                    icon: const Icon(Icons.download),
                    tooltip: 'ভিডিও ডাউনলোড',
                  ),
                  const SizedBox(height: 8),
                  const Text('Download'),
                ],
              ),
            ),
            Positioned(
              left: 16,
              bottom: 28,
              right: 90,
              child: Text(
                'ভিডিও • ${video['user']?['name'] ?? 'Pexels creator'}',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  shadows: [Shadow(blurRadius: 6, color: Colors.black)],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _errorView(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}

class VideoPlayerCard extends StatefulWidget {
  final String videoUrl;
  final String? thumbnail;

  const VideoPlayerCard({
    super.key,
    required this.videoUrl,
    this.thumbnail,
  });

  @override
  State<VideoPlayerCard> createState() => _VideoPlayerCardState();
}

class _VideoPlayerCardState extends State<VideoPlayerCard> {
  late final VideoPlayerController _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() => _ready = true);
        _controller.setLooping(true);
        _controller.play();
      }).catchError((_) {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (!_ready) return;
        setState(() {
          _controller.value.isPlaying ? _controller.pause() : _controller.play();
        });
      },
      child: Container(
        color: Colors.black,
        alignment: Alignment.center,
        child: _ready
            ? AspectRatio(
                aspectRatio: _controller.value.aspectRatio,
                child: VideoPlayer(_controller),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  if (widget.thumbnail != null)
                    Image.network(widget.thumbnail!, fit: BoxFit.cover),
                  const Center(child: CircularProgressIndicator()),
                ],
              ),
      ),
    );
  }
}
