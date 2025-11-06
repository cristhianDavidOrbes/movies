import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

void main() {
  runApp(const MoviesApp());
}

class MoviesApp extends StatelessWidget {
  const MoviesApp({super.key});

  static const Color accentColor = Color(0xFFFF1F63);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Explore Top Movies',
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.white,
        textTheme: Theme.of(context).textTheme.apply(
              bodyColor: const Color(0xFF21263D),
              displayColor: const Color(0xFF21263D),
            ),
      ),
      home: const ExplorePage(),
    );
  }
}

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  late Future<_MoviesPayload> moviesFuture;

  static const List<Map<String, String>> days = [
    {'day': 'Th', 'date': '15'},
    {'day': 'Fr', 'date': '16'},
    {'day': 'Sat', 'date': '17'},
    {'day': 'Sun', 'date': '18'},
    {'day': 'Mon', 'date': '19'},
    {'day': 'Tue', 'date': '20'},
  ];

  @override
  void initState() {
    super.initState();
    moviesFuture = _fetchMovies();
  }

  Future<_MoviesPayload> _fetchMovies() async {
    const placeholder =
        'https://via.placeholder.com/300x450.png?text=Movie+Poster';
    final uri = Uri.parse(
      'https://yts.mx/api/v2/list_movies.json?limit=20&sort_by=rating',
    );
    final response = await http.get(uri);

    if (response.statusCode != 200) {
      throw Exception('No se pudieron obtener las peliculas (${response.statusCode}).');
    }

    final decoded = json.decode(response.body) as Map<String, dynamic>;
    final moviesRaw = (decoded['data']?['movies'] as List?) ?? [];
    if (moviesRaw.isEmpty) {
      throw Exception('La API no devolvio resultados.');
    }

    final parsedMovies = <_Movie>[];
    for (var i = 0; i < moviesRaw.length; i++) {
      final item = moviesRaw[i] as Map<String, dynamic>;
      final genres = (item['genres'] as List?)?.cast<String>() ?? <String>[];
      final runtime = item['runtime'] as int? ?? 0;
      final rating = (item['rating'] as num?)?.toDouble() ?? 0;
      final rawDescription =
          (item['description_full'] ?? item['summary'] ?? '').toString().trim();
      final description =
          rawDescription.isEmpty ? 'No plot summary available.' : rawDescription;
      final trailerCode = (item['yt_trailer_code'] ?? '').toString();
      final trailerUrl =
          trailerCode.isNotEmpty ? 'https://www.youtube.com/watch?v=$trailerCode' : null;
      final cast = List<_CastMember>.generate(
        4,
        (offset) => _castSamples[(i + offset) % _castSamples.length],
      );

      parsedMovies.add(
        _Movie(
          title: item['title'] ?? 'Unknown title',
          poster: item['large_cover_image'] ??
              item['medium_cover_image'] ??
              placeholder,
          trailerUrl: trailerUrl,
          year: item['year'] is int
              ? item['year'] as int
              : int.tryParse(item['year']?.toString() ?? '') ??
                  DateTime.now().year,
          rating: rating,
          runtimeMinutes: runtime,
          description: description,
          director: _directorSamples[i % _directorSamples.length],
          genres: genres,
          cast: cast,
        ),
      );
    }

    final filteredForFeatured =
        parsedMovies.length > 1 ? parsedMovies.sublist(1) : parsedMovies;
    final featured = filteredForFeatured.take(4).toList();
    final trailerPool = filteredForFeatured.skip(featured.length).toList();
    final trailers = trailerPool.isNotEmpty
        ? trailerPool.take(8).toList()
        : (filteredForFeatured.isNotEmpty ? filteredForFeatured : parsedMovies);

    return _MoviesPayload(
      featured: featured.isNotEmpty ? featured : parsedMovies,
      trailers: trailers.isNotEmpty ? trailers : parsedMovies,
    );
  }

  void _retryFetch() {
    setState(() {
      moviesFuture = _fetchMovies();
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SearchBar(),
              const SizedBox(height: 28),
              const Text(
                'Explore',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF7D7C9B),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Top Movies',
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 26),
              SizedBox(
                height: 90,
                child: ListView.separated(
                  clipBehavior: Clip.none,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  scrollDirection: Axis.horizontal,
                  itemCount: days.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final selected = index == 1;
                    final data = days[index];
                    return _DayPill(
                      day: data['day']!,
                      date: data['date']!,
                      selected: selected,
                    );
                  },
                ),
              ),
              const SizedBox(height: 30),
              FutureBuilder<_MoviesPayload>(
                future: moviesFuture,
                builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 80),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: MoviesApp.accentColor,
                          ),
                        ),
                      );
                    }

                    if (snapshot.hasError || !snapshot.hasData) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 60),
                        child: Column(
                          children: [
                            const Icon(Icons.error_outline,
                                color: Colors.grey, size: 40),
                            const SizedBox(height: 12),
                            Text(
                              snapshot.error?.toString() ??
                                  'Hubo un problema al cargar las peliculas.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFF7D7C9B),
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: MoviesApp.accentColor,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                              onPressed: _retryFetch,
                              child: const Text('Reintentar'),
                            ),
                          ],
                        ),
                      );
                    }

                  final movies = snapshot.data!;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: screenWidth,
                        height: 310,
                        child: ListView.separated(
                          clipBehavior: Clip.none,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          scrollDirection: Axis.horizontal,
                          itemCount: movies.featured.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 24),
                          itemBuilder: (context, index) =>
                              _FeaturedMovieCard(
                            movie: movies.featured[index],
                            highlight: index == 0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 34),
                      const Text(
                        'Trailers',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: screenWidth,
                        height: 110,
                        child: ListView.separated(
                          clipBehavior: Clip.none,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          scrollDirection: Axis.horizontal,
                          itemCount: movies.trailers.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 18),
                          itemBuilder: (context, index) => _TrailerCard(
                            movie: movies.trailers[index],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          const SizedBox(width: 20),
          const Text(
            'Search',
            style: TextStyle(
              fontSize: 16,
              color: Color(0xFFB7B6C5),
            ),
          ),
          const Spacer(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 18),
            child: Icon(
              Icons.search,
              color: MoviesApp.accentColor,
              size: 24,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayPill extends StatelessWidget {
  const _DayPill({
    required this.day,
    required this.date,
    this.selected = false,
  });

  final String day;
  final String date;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 68,
      decoration: BoxDecoration(
        color: selected ? MoviesApp.accentColor : const Color(0xFFF4F3F8),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(selected ? 0.15 : 0.07),
            blurRadius: selected ? 16 : 10,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            day,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFF9A9AAF),
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            date,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFF1D1F2E),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturedMovieCard extends StatelessWidget {
  const _FeaturedMovieCard({
    required this.movie,
    this.highlight = false,
  });

  final _Movie movie;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => MovieDetailPage(movie: movie),
          ),
        );
      },
      child: Container(
        width: highlight ? 200 : 170,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.25),
              blurRadius: 22,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: Hero(
          tag: movie.poster,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.network(
                    movie.poster,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withOpacity(0.05),
                          Colors.black.withOpacity(0.8),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MovieDetailPage extends StatelessWidget {
  const MovieDetailPage({super.key, required this.movie});

  final _Movie movie;

  List<Widget> _buildStars() {
    final ratingOnFive = (movie.rating.clamp(0, 10) / 2).clamp(0, 5);
    return List<Widget>.generate(5, (index) {
      final value = ratingOnFive - index;
      if (value >= 1) {
        return const Icon(Icons.star, color: Color(0xFFFFB74A), size: 18);
      } else if (value > 0) {
        return const Icon(Icons.star_half, color: Color(0xFFFFB74A), size: 18);
      }
      return const Icon(Icons.star_border, color: Color(0xFFFFB74A), size: 18);
    });
  }

  @override
  Widget build(BuildContext context) {
    final genreChips = movie.genres.isNotEmpty ? movie.genres : ['Drama'];
    final hasSummary =
        movie.description.isNotEmpty && movie.description != 'No plot summary available.';
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    height: 380,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFEE4EA), Color(0xFFF7F3FA)],
                      ),
                    ),
                    child: Hero(
                      tag: movie.poster,
                      child: ClipRRect(
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(36),
                          bottomRight: Radius.circular(36),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.network(
                              movie.poster,
                              fit: BoxFit.cover,
                            ),
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [
                                    Colors.black.withOpacity(0.4),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 16,
                    left: 16,
                    child: _DetailCircleButton(
                      icon: Icons.arrow_back_ios_new,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ),
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: -70,
                    child: _MovieHeadlineCard(
                      movie: movie,
                      starWidgets: _buildStars(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 110),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasSummary) ...[
                      const Text(
                        'Plot Summary',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        movie.description,
                        style: const TextStyle(
                          color: Color(0xFF8D8C9F),
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: genreChips.take(4).map((genre) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF2F1F6),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              genre,
                              style: const TextStyle(
                                color: Color(0xFF6D6C7E),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 24),
                    ],
                    const Text(
                      'Cast',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 140,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  scrollDirection: Axis.horizontal,
                  itemBuilder: (context, index) {
                    final castList =
                        movie.cast.isNotEmpty ? movie.cast : _castSamples;
                    return _CastBubble(
                      member: castList[index % castList.length],
                    );
                  },
                  separatorBuilder: (_, __) => const SizedBox(width: 18),
                  itemCount: movie.cast.isNotEmpty
                      ? movie.cast.length
                      : _castSamples.length,
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _MovieHeadlineCard extends StatelessWidget {
  const _MovieHeadlineCard({
    required this.movie,
    required this.starWidgets,
  });

  final _Movie movie;
  final List<Widget> starWidgets;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 25,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      movie.title.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        ...starWidgets,
                        const SizedBox(width: 8),
                        Text(
                          movie.rating.toStringAsFixed(1),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD34D),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Text(
                  'IMDb',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _InfoStat(label: 'Year', value: movie.year.toString()),
              _InfoStat(label: 'Type', value: movie.primaryGenre),
              _InfoStat(label: 'Hour', value: movie.runtimeLabel),
              _InfoStat(label: 'Director', value: movie.director),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoStat extends StatelessWidget {
  const _InfoStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF1F1E2F),
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF9E9DAF),
              fontWeight: FontWeight.w500,
              fontSize: 14,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _CastBubble extends StatelessWidget {
  const _CastBubble({required this.member});

  final _CastMember member;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: 12,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Image.network(
              member.avatar,
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: 80,
          child: Text(
            member.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          member.role,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF9C9BB3),
          ),
        ),
      ],
    );
  }
}

class _DetailCircleButton extends StatelessWidget {
  const _DetailCircleButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.28),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(
          icon,
          color: Colors.white,
          size: 20,
        ),
      ),
    );
  }
}

class _TrailerCard extends StatelessWidget {
  const _TrailerCard({required this.movie});

  final _Movie movie;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _openTrailer(context),
      child: Container(
        width: 150,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 12,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.network(
                  movie.poster,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withOpacity(0.4),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Color(0xFF0BAA5D),
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openTrailer(BuildContext context) async {
    final url = movie.trailerUrl;
    if (url == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Trailer no disponible para esta pelicula.'),
        ),
      );
      return;
    }
    final uri = Uri.parse(url);
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo abrir el trailer.'),
        ),
      );
    }
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 60,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Icon(
        icon,
        color: const Color(0xFFB8B8C9),
        size: 24,
      ),
    );
  }
}

class _Movie {
  final String title;
  final String poster;
  final String? trailerUrl;
  final int year;
  final double rating;
  final int runtimeMinutes;
  final String description;
  final String director;
  final List<String> genres;
  final List<_CastMember> cast;

  const _Movie({
    required this.title,
    required this.poster,
    required this.trailerUrl,
    required this.year,
    required this.rating,
    required this.runtimeMinutes,
    required this.description,
    required this.director,
    required this.genres,
    required this.cast,
  });

  String get runtimeLabel {
    if (runtimeMinutes <= 0) return '2h 0m';
    final hours = runtimeMinutes ~/ 60;
    final minutes = runtimeMinutes % 60;
    if (hours == 0) {
      return '${minutes}m';
    }
    if (minutes == 0) {
      return '${hours}h';
    }
    return '${hours}h ${minutes}m';
  }

  String get primaryGenre =>
      genres.isNotEmpty ? genres.first : 'Drama';
}

class _CastMember {
  final String name;
  final String role;
  final String avatar;

  const _CastMember({
    required this.name,
    required this.role,
    required this.avatar,
  });
}

const List<_CastMember> _castSamples = [
  _CastMember(
    name: 'Joaquin Phoenix',
    role: 'Actor',
    avatar:
        'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?auto=format&fit=crop&w=300&q=80',
  ),
  _CastMember(
    name: 'Spike Jonze',
    role: 'Director',
    avatar:
        'https://images.unsplash.com/photo-1546525848-3ce03ca516f6?auto=format&fit=crop&w=300&q=80',
  ),
  _CastMember(
    name: 'Scarlett Johansson',
    role: 'Voice',
    avatar:
        'https://images.unsplash.com/photo-1544723795-3fb6469f5b39?auto=format&fit=crop&w=300&q=80',
  ),
  _CastMember(
    name: 'Rooney Mara',
    role: 'Actor',
    avatar:
        'https://images.unsplash.com/photo-1544005313-94ddf0286df2?auto=format&fit=crop&w=300&q=80',
  ),
  _CastMember(
    name: 'Olivia Wilde',
    role: 'Actor',
    avatar:
        'https://images.unsplash.com/photo-1548946526-f69e2424cf45?auto=format&fit=crop&w=300&q=80',
  ),
  _CastMember(
    name: 'Chris Pratt',
    role: 'Actor',
    avatar:
        'https://images.unsplash.com/photo-1542291026-7eec264c27ff?auto=format&fit=crop&w=300&q=80',
  ),
];

const List<String> _directorSamples = [
  'Spike Jonze',
  'Christopher Nolan',
  'Greta Gerwig',
  'Martin Scorsese',
  'Denis Villeneuve',
];

class _MoviesPayload {
  final List<_Movie> featured;
  final List<_Movie> trailers;

  const _MoviesPayload({
    required this.featured,
    required this.trailers,
  });
}
