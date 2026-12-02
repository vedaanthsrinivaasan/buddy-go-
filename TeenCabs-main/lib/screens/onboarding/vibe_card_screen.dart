import 'dart:io';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/vibe_analyzer.dart';
import '../match/match_loader.dart';

class VibeCardScreen extends StatefulWidget {
  final String uid;
  final Map<String, Map<String, String>>? initialChoices;

  const VibeCardScreen({super.key, required this.uid, this.initialChoices});

  @override
  State<VibeCardScreen> createState() => _VibeCardScreenState();
}

class _VibeCardScreenState extends State<VibeCardScreen> with SingleTickerProviderStateMixin {
  final GlobalKey _vibeCardKey = GlobalKey();
  late AnimationController _ac;
  late Animation<double> _slideAnim;
  late Animation<double> _scaleAnim;

  List<CardInfo> _resolvedCards = [];
  bool _loading = true;
  bool _isSharing = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _ac = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _slideAnim = Tween<double>(begin: 80.0, end: 0.0).animate(
      CurvedAnimation(parent: _ac, curve: Curves.easeOutBack),
    );

    _scaleAnim = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _ac, curve: Curves.easeOutBack),
    );

    _fetchUserChoices();
  }

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  Future<void> _shareVibeCardImage(VibeArchetype archetype) async {
    if (_isSharing) return;
    setState(() => _isSharing = true);

    try {
      final RenderRepaintBoundary? boundary =
          _vibeCardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;

      if (boundary == null) {
        throw Exception("Card view is still loading");
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception("Failed to process card image");
      }

      final pngBytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final file = await File('${tempDir.path}/vibe_card_${DateTime.now().millisecondsSinceEpoch}.png').create();
      await file.writeAsBytes(pngBytes);

      final String vibeEssenceList = _resolvedCards.map((c) => c.label.replaceAll(RegExp(r'[_-]'), ' ').trim()).join(', ');
      final String shareText =
          '⚡ TeenCabs Aesthetic Vibe Pass ⚡\n\n'
          '🔮 Archetype: ${archetype.title}\n'
          '💬 Motto: "${archetype.motto}"\n\n'
          '✨ Vibe Essence: $vibeEssenceList\n\n'
          'Match your travel vibes on TeenCabs!';

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: shareText,
        ),
      );
    } catch (e) {
      debugPrint("Sharing image failed: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Sharing failed: $e"),
            backgroundColor: Colors.black87,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  Future<double> _updateArchetypeStats(String archetypeName) async {
    final uid = widget.uid;
    final userProfileRef = FirebaseFirestore.instance.collection('user_profiles').doc(uid);
    final statsRef = FirebaseFirestore.instance.collection('archetype_stats').doc(archetypeName);
    final globalRef = FirebaseFirestore.instance.collection('system_stats').doc('global');

    int archetypeCount = 1;
    int globalUserCount = 1;

    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final userSnap = await tx.get(userProfileRef);
        final statsSnap = await tx.get(statsRef);
        final globalSnap = await tx.get(globalRef);

        final userData = userSnap.data() ?? {};
        final String? existingArchetype = userData['assignedArchetype'] as String?;
        final bool alreadyCompleted = userData['onboardingCompleted'] ?? false;

        // 1. Update user profile with archetype
        tx.set(userProfileRef, {
          'assignedArchetype': archetypeName,
          'onboardingCompleted': true,
        }, SetOptions(merge: true));

        // 2. Increment global user count if not already completed
        if (!alreadyCompleted) {
          int prevGlobal = 0;
          if (globalSnap.exists) {
            prevGlobal = globalSnap.data()?['userCount'] ?? 0;
          }
          tx.set(globalRef, {'userCount': prevGlobal + 1}, SetOptions(merge: true));
          globalUserCount = prevGlobal + 1;
        } else {
          globalUserCount = globalSnap.exists ? (globalSnap.data()?['userCount'] ?? 1) : 1;
        }

        // 3. Increment archetype count if it changed
        if (existingArchetype != archetypeName) {
          int prevCount = 0;
          if (statsSnap.exists) {
            prevCount = statsSnap.data()?['count'] ?? 0;
          }
          tx.set(statsRef, {'count': prevCount + 1}, SetOptions(merge: true));
          archetypeCount = prevCount + 1;

          // If they had an old archetype, decrement it
          if (existingArchetype != null) {
            final oldStatsRef = FirebaseFirestore.instance.collection('archetype_stats').doc(existingArchetype);
            tx.set(oldStatsRef, {'count': FieldValue.increment(-1)}, SetOptions(merge: true));
          }
        } else {
          archetypeCount = statsSnap.exists ? (statsSnap.data()?['count'] ?? 1) : 1;
        }
      });
    } catch (e) {
      debugPrint("Failed transaction for stats: $e");
    }

    if (globalUserCount <= 0) globalUserCount = 1;

    // Fallback: If user count is small during test cycles, default to 0.07 (7%)
    if (globalUserCount < 3) {
      return 0.07;
    }
    return (archetypeCount.toDouble() / globalUserCount.toDouble());
  }

  Future<void> _fetchUserChoices() async {
    try {
      final Map<dynamic, dynamic> scores;
      if (widget.initialChoices != null && widget.initialChoices!.isNotEmpty) {
        scores = widget.initialChoices!;
      } else {
        final doc = await FirebaseFirestore.instance.collection('user_profiles').doc(widget.uid).get();
        if (!doc.exists) {
          throw Exception("Profile details not found");
        }
        final data = doc.data() ?? {};
        scores = data['categoryScores'] as Map<dynamic, dynamic>? ?? {};
      }

      final List<CardInfo> resolvedCards = [];

      for (var entry in scores.entries) {
        final category = entry.key.toString();
        final val = entry.value;
        if (val is Map && val['label'] != null) {
          final String label = val['label'].toString();
          final String cardId = (val['cardId'] ?? '').toString();

          Map<String, double> traits = {};
          try {
            final cardSnap = await FirebaseFirestore.instance.collection('interest_cards').doc(cardId).get();
            if (cardSnap.exists) {
              final cData = cardSnap.data() ?? {};
              if (cData['traits'] != null) {
                final tMap = cData['traits'] as Map<dynamic, dynamic>;
                traits = {
                  'creativity': (tMap['creativity'] ?? 0.5).toDouble(),
                  'techSavvy': (tMap['techSavvy'] ?? 0.5).toDouble(),
                  'socialEnergy': (tMap['socialEnergy'] ?? 0.5).toDouble(),
                  'adventurous': (tMap['adventurous'] ?? 0.5).toDouble(),
                };
              }
            }
          } catch (e) {
            debugPrint("Failed to fetch traits for card $cardId: $e");
          }

          if (traits.isEmpty) {
            traits = VibeAnalyzer.getFallbackTraits(category, label);
          }

          resolvedCards.add(CardInfo(
            cardId: cardId,
            label: label,
            category: category,
            traits: traits,
          ));
        }
      }

      if (resolvedCards.isEmpty) {
        throw Exception("No interest card selections found");
      }

      // Aggregate and run transaction stats
      final tempArchetype = VibeAnalyzer.analyze(resolvedCards);
      await _updateArchetypeStats(tempArchetype.title);

      if (mounted) {
        setState(() {
          _resolvedCards = resolvedCards;
          _loading = false;
        });
        _ac.forward();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF7F9F7),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: Color(0xFF024425)),
              SizedBox(height: 20),
              Text(
                "Calculating your aesthetic archetype...",
                style: TextStyle(color: Color(0xFF024425), fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
    }

    if (_error.isNotEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFFF7F9F7),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.red, size: 48),
                const SizedBox(height: 16),
                Text(
                  "Failed to load Vibe Card: $_error",
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black87, fontSize: 14),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => MatchLoader(uid: widget.uid)),
                  ),
                  child: const Text("Continue to Matches"),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final archetype = VibeAnalyzer.analyze(_resolvedCards);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F7),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            children: [
              // Header (Your Aesthetic Identity)
              const SizedBox(height: 10),
              RichText(
                textAlign: TextAlign.center,
                text: const TextSpan(
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF024425),
                  ),
                  children: [
                    TextSpan(text: 'Your '),
                    TextSpan(
                      text: 'Aesthetic',
                      style: TextStyle(
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF024425),
                      ),
                    ),
                    TextSpan(text: ' Identity'),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'This card represents your core mindset\nand profile archetype.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54, fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 8),
              // Gold Divider line with small center star
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(width: 40, height: 1, color: const Color(0xFFD4A843).withValues(alpha: 0.3)),
                  const SizedBox(width: 8),
                  const Icon(Icons.star_rounded, color: Color(0xFFD4A843), size: 10),
                  const SizedBox(width: 8),
                  Container(width: 40, height: 1, color: const Color(0xFFD4A843).withValues(alpha: 0.3)),
                ],
              ),
              const SizedBox(height: 24),

              // Animated Card Widget
              AnimatedBuilder(
                animation: _ac,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(0, _slideAnim.value),
                    child: Transform.scale(
                      scale: _scaleAnim.value,
                      child: child,
                    ),
                  );
                },
                child: RepaintBoundary(
                  key: _vibeCardKey,
                  child: _buildVibeCard(archetype),
                ),
              ),

              const SizedBox(height: 28),

              // Action Buttons
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF024425),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (context) => MatchLoader(uid: widget.uid)),
                    );
                  },
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Find My Vibe Matches',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(width: 8),
                      Icon(Icons.flash_on_rounded, size: 16, color: Colors.white),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF024425),
                    side: const BorderSide(color: Color(0xFF024425), width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _isSharing ? null : () => _shareVibeCardImage(archetype),
                  icon: _isSharing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF024425)),
                        )
                      : const Icon(Icons.share_rounded, size: 16),
                  label: Text(
                    _isSharing ? 'Generating Image...' : 'Share My Identity',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVibeCard(VibeArchetype archetype) {
    final int creativity = archetype.creativity;
    final int techSavvy = archetype.techSavvy;
    final int socialEnergy = archetype.socialEnergy;
    final int adventurous = archetype.adventurous;

    final List<MapEntry<String, int>> sortedStats = [
      MapEntry('creativity', creativity),
      MapEntry('techSavvy', techSavvy),
      MapEntry('socialEnergy', socialEnergy),
      MapEntry('adventurous', adventurous),
    ]..sort((a, b) => b.value.compareTo(a.value));
    final String topTrait = sortedStats.first.key;

    final words = archetype.title.split(' ');
    final String titleMain = words.take(words.length - 1).join(' ');
    final String titleLast = words.isNotEmpty ? words.last : '';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF012B18), // Dark Green Card theme
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF024425).withValues(alpha: 0.25),
            blurRadius: 28,
            offset: const Offset(0, 14),
            spreadRadius: 2,
          ),
        ],
      ),
      child: CustomPaint(
        painter: CardDecorPainter(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Card Header Area
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 26, 26, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TEENCABS VIBE PASS',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2.0,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'BUDDYGO DIRECT ACCESS',
                        style: TextStyle(
                          color: Color(0xFF34D399),
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(),
                ],
              ),
            ),

            // Main Columns (Left: Arch photo, Right: details)
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 14, 26, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Left Arch Photo
                  _buildArchImage(topTrait, _resolvedCards),
                  const SizedBox(width: 20),
                  // Right Details
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Text(
                              'AESTHETIC ARCHETYPE',
                              style: TextStyle(color: Colors.white38, fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                            ),
                            SizedBox(width: 4),
                            Icon(Icons.star_rounded, color: Color(0xFFD4A843), size: 8),
                          ],
                        ),
                        const SizedBox(height: 6),
                        RichText(
                          text: TextSpan(
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, height: 1.15),
                            children: [
                              TextSpan(text: '$titleMain\n', style: const TextStyle(color: Colors.white)),
                              TextSpan(
                                text: titleLast,
                                style: const TextStyle(
                                  color: Color(0xFF34D399),
                                  fontStyle: FontStyle.italic,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        // Dynamic humorous desc
                        Text(
                          archetype.description,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 11.5,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Personal Motto Section
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 12, 26, 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFD4A843).withValues(alpha: 0.35)),
                ),
                child: Column(
                  children: [
                    const Text(
                      'PERSONAL MOTTO',
                      style: TextStyle(
                        color: Color(0xFFD4A843),
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.0,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '"${archetype.motto}"',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        fontStyle: FontStyle.italic,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Your Vibe Essence Title
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 26),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.star_rounded, color: Color(0xFFD4A843), size: 8),
                  SizedBox(width: 6),
                  Text(
                    'YOUR VIBE ESSENCE',
                    style: TextStyle(color: Colors.white38, fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: 1.0),
                  ),
                  SizedBox(width: 6),
                  Icon(Icons.star_rounded, color: Color(0xFFD4A843), size: 8),
                ],
              ),
            ),

            // Vibe Essence Chips list row
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Center(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: _resolvedCards.map((card) {
                    final cleanLabel = card.label.replaceAll(RegExp(r'[_-]'), ' ').trim();
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_getCategoryIcon(card.category), color: const Color(0xFF34D399), size: 11),
                          const SizedBox(width: 4),
                          Text(
                            cleanLabel,
                            style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Barcode Footer Area
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 12, 26, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 1,
                    width: double.infinity,
                    color: Colors.white.withValues(alpha: 0.15),
                    margin: const EdgeInsets.only(bottom: 16),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MEMBER TICKET',
                            style: TextStyle(color: Colors.white38, fontSize: 8, fontWeight: FontWeight.bold),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'TC-9804-BUDDY',
                            style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      // Aesthetic Barcode
                      Row(
                        children: List.generate(18, (idx) {
                          final widths = [2.0, 4.0, 1.0, 3.0, 5.0, 2.0, 1.0, 4.0, 2.0, 6.0, 1.0, 3.0, 2.0, 4.0, 1.5, 3.0, 1.0, 5.0];
                          return Container(
                            width: widths[idx % widths.length],
                            height: 24,
                            color: idx % 2 == 0 ? Colors.white.withValues(alpha: 0.7) : Colors.transparent,
                            margin: const EdgeInsets.only(left: 1.5),
                          );
                        }),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getArchAssetPath(List<CardInfo> cards, String topTrait) {
    final localAssets = [
      'animal and pet stories.png',
      'anime.png',
      'app tech talk.png',
      'architect.png',
      'artist career.png',
      'astronomy.png',
      'athlete.png',
      'badminton.png',
      'basketball.png',
      'being unstoppable.png',
      'being_seen.jpg',
      'being_the_best.jpg',
      'biggest fears.png',
      'board games.png',
      'book movie recs.png',
      'breaking records.png',
      'building a community.png',
      'building things.png',
      'cars bikes.png',
      'changing the system.png',
      'chasing fame.png',
      'chef.jpg',
      'chess.jpg',
      'climate_planet.jpg',
      'coding.jpg',
      'conspiracy_theories.jpg',
      'content_creator_career.jpg',
      'cooking_baking.jpg',
      'creating_music.jpg',
      'cricket.jpeg',
      'crush_talk.jpg',
      'crypto_web3.jpg',
      'cybersecurity_expert.jpg',
      'dance.jpg',
      'deep_talks.jpg',
      'designer.jpg',
      'designing_the_future.jpg',
      'discovering something.png',
      'doctor.jpg',
      'drama_tea.jpg',
      'drawing_art.jpg',
      'engineer.png',
      'entrepreneur.jpg',
      'environmental_scientist.jpg',
      'exploring_the_world.jpg',
      'expressing_myself.jpg',
      'fashion_designer.jpg',
      'fashion_style.jpg',
      'favourite_shows_movies.jpg',
      'filmmaker_career.jpg',
      'financial_analyst.jpg',
      'finding_my_purpose.jpg',
      'fitness_gym.jpg',
      'food_opinions.jpg',
      'football.jpg',
      'funny_stories.png',
      'future_plans.png',
      'game_developer.png',
      'gaming.jpg',
      'going_places.png',
      'helping_people.png',
      'hiking_camping.jpg',
      'hot_takes.png',
      'hustle_grind.png',
      'influencer.jpg',
      'inspiring_others.png',
      'journalist.png',
      'lawyer.jpg',
      'learning_everything.png',
      'leaving_a_legacy.png',
      'levelling_up.png',
      'life_advice.png',
      'living_on_my_terms.png',
      'local_hidden_gems.png',
      'making_a_difference.png',
      'making_art_that_hits.png',
      'making_people_feel.png',
      'marine_biologist.jpg',
      'martial_arts.jpg',
      'music.jpg',
      'music_artists.jpg',
      'musician_career.jpg',
      'mythology.png',
      'nature_outdoors.png',
      'painting.png',
      'petty_debates.png',
      'photography.jpg',
      'pilot.jpg',
      'podcasts.png',
      'politician.jpg',
      'protecting_animals.png',
      'psychologist.png',
      'reading.png',
      'reality_tv.jpg',
      'researcher.png',
      'robotics.png',
      'saving_the_planet.png',
      'school_situations.png',
      'singing.jpeg',
      'skateboarding.jpeg',
      'software_developer.jpg',
      'speaking_up.png',
      'sports_coach.png',
      'sports_moments.png',
      'starting_something.png',
      'startup_business_ideas.png',
      'swimming.jpg',
      'teacher.jpg',
      'telling_stories.png',
      'tennis.jpg',
      'the_adventurous_one.png',
      'the_ambitious_one.png',
      'the_bold_one.png',
      'the_chill_one.png',
      'the_competitive_one.png',
      'the_creative_one.png',
      'the_curious_one.png',
      'the_dreamer.png',
      'the_empathetic_one.png',
      'the_extrovert.png',
      'the_free_spirit.png',
      'the_funny_one.png',
      'the_grounded_one.png',
      'the_hustler.png',
      'the_idealist.png',
      'the_introvert.png',
      'the_leader.png',
      'the_loyal_one.png',
      'the_minimalist.png',
      'the_nerd.png',
      'the_observer.png',
      'the_organised_one.png',
      'the_overthinker.png',
      'the_peacemaker.png',
      'the_perfectionist.png',
      'the_protector.jpeg',
      'the_quiet_one.jpeg',
      'the_realist.jpeg',
      'the_rebel.jpeg',
      'the_risk_taker.png',
      'the_social_butterfly.png',
      'the_spontaneous_one.png',
      'the_storyteller_p.png',
      'the_witty_one.png',
      'theatre_acting.png',
      'this_or_that.png',
      'throwbacks.png',
      'travel.png',
      'travel_bucket_list.png',
      'unpopular_opinions.png',
      'vibe_arch.png',
      'weird_facts.png',
      'whats_trending.png',
      'would_you_rather.png',
      'writing_my_own_story.png',
      'yoga.png',
    ];

    for (var card in cards) {
      final String cardLabelClean = card.label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      final String cardIdClean = card.cardId.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

      for (var asset in localAssets) {
        final String cleanAssetName = asset.split('.').first.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        if (cleanAssetName == cardLabelClean || cleanAssetName == cardIdClean) {
          return 'assets/images/$asset';
        }
      }
    }

    return 'assets/images/vibe_arch.png';
  }

  Widget _buildArchImage(String topTrait, List<CardInfo> cards) {
    Color tintColor = Colors.transparent;
    IconData overlayIcon = Icons.star_rounded;

    if (topTrait == 'techSavvy') {
      tintColor = const Color(0xFF34D399).withValues(alpha: 0.15); // Neon green tint
      overlayIcon = Icons.code_rounded;
    } else if (topTrait == 'creativity') {
      tintColor = const Color(0xFFD4A843).withValues(alpha: 0.15); // Warm gold tint
      overlayIcon = Icons.palette_rounded;
    } else if (topTrait == 'adventurous') {
      tintColor = const Color(0xFF00C6FF).withValues(alpha: 0.12); // Sky blue tint
      overlayIcon = Icons.explore_rounded;
    } else if (topTrait == 'socialEnergy') {
      tintColor = const Color(0xFFD946EF).withValues(alpha: 0.12); // Pink/purple tint
      overlayIcon = Icons.favorite_rounded;
    }

    final String assetPath = _getArchAssetPath(cards, topTrait);

    return Container(
      width: 100,
      height: 170,
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFD4A843).withValues(alpha: 0.5), width: 1.5),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(100), bottom: Radius.circular(16)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(98), bottom: Radius.circular(14)),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                assetPath,
                fit: BoxFit.cover,
              ),
            ),
            Positioned.fill(
              child: Container(
                color: tintColor,
              ),
            ),
            Positioned(
              bottom: 12,
              right: 12,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.4),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24),
                ),
                child: Icon(
                  overlayIcon,
                  color: const Color(0xFF34D399),
                  size: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'career':
        return Icons.code_rounded;
      case 'interest':
        return Icons.edit_rounded;
      case 'passion':
        return Icons.favorite_border_rounded;
      case 'personality':
        return Icons.brightness_2_outlined; // Moon icon
      case 'conversation_topic':
        return Icons.remove_red_eye_outlined; // Eye icon
      default:
        return Icons.star_border_rounded;
    }
  }

}

// ── CUSTOM DECOR PAINTER FOR CARD ACCENTS ──────────────────

class CardDecorPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFD4A843).withValues(alpha: 0.3) // Gold line border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final double margin = 12.0;
    final rect = Rect.fromLTRB(margin, margin, size.width - margin, size.height - margin);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(20));

    // Outer border
    canvas.drawRRect(rrect, paint);

    // Inner Corner Brackets
    final double l = 12.0;
    final double offset = 18.0;

    final accentPaint = Paint()
      ..color = const Color(0xFFD4A843).withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Top-Left corner accent
    canvas.drawLine(Offset(offset, offset), Offset(offset + l, offset), accentPaint);
    canvas.drawLine(Offset(offset, offset), Offset(offset, offset + l), accentPaint);

    // Top-Right corner accent
    canvas.drawLine(Offset(size.width - offset, offset), Offset(size.width - offset - l, offset), accentPaint);
    canvas.drawLine(Offset(size.width - offset, offset), Offset(size.width - offset, offset + l), accentPaint);

    // Bottom-Left corner accent
    canvas.drawLine(Offset(offset, size.height - offset), Offset(offset + l, size.height - offset), accentPaint);
    canvas.drawLine(Offset(offset, size.height - offset), Offset(offset, size.height - offset - l), accentPaint);

    // Bottom-Right corner accent
    canvas.drawLine(Offset(size.width - offset, size.height - offset), Offset(size.width - offset - l, size.height - offset), accentPaint);
    canvas.drawLine(Offset(size.width - offset, size.height - offset), Offset(size.width - offset, size.height - offset - l), accentPaint);

    // Tiny stars decorations near brackets
    final starPaint = Paint()
      ..color = const Color(0xFFD4A843).withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    _drawStar(canvas, Offset(offset + 3, offset + 3), starPaint);
    _drawStar(canvas, Offset(size.width - offset - 3, offset + 3), starPaint);
    _drawStar(canvas, Offset(offset + 3, size.height - offset - 3), starPaint);
    _drawStar(canvas, Offset(size.width - offset - 3, size.height - offset - 3), starPaint);
  }

  void _drawStar(Canvas canvas, Offset center, Paint paint) {
    canvas.drawLine(Offset(center.dx - 2, center.dy), Offset(center.dx + 2, center.dy), paint);
    canvas.drawLine(Offset(center.dx, center.dy - 2), Offset(center.dx, center.dy + 2), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
