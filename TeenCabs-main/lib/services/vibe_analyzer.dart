class VibeArchetype {
  final String title;
  final String description;
  final String motto;
  final int creativity;
  final int techSavvy;
  final int socialEnergy;
  final int adventurous;
  final int starLevel;
  final String starTitle;

  VibeArchetype({
    required this.title,
    required this.description,
    required this.motto,
    required this.creativity,
    required this.techSavvy,
    required this.socialEnergy,
    required this.adventurous,
    required this.starLevel,
    required this.starTitle,
  });
}

class CardInfo {
  final String cardId;
  final String label;
  final String category;
  final Map<String, double> traits;

  CardInfo({
    required this.cardId,
    required this.label,
    required this.category,
    required this.traits,
  });
}

class VibeAnalyzer {
  static VibeArchetype analyze(List<CardInfo> cards) {
    // 1. Trait aggregation - average traits per dimension
    double sumCreativity = 0.0;
    double sumTechSavvy = 0.0;
    double sumSocialEnergy = 0.0;
    double sumAdventurous = 0.0;

    for (var card in cards) {
      sumCreativity += card.traits['creativity'] ?? 0.5;
      sumTechSavvy += card.traits['techSavvy'] ?? 0.5;
      sumSocialEnergy += card.traits['socialEnergy'] ?? 0.5;
      sumAdventurous += card.traits['adventurous'] ?? 0.5;
    }

    final int creativity = (100 * (sumCreativity / 5.0)).round();
    final int techSavvy = (100 * (sumTechSavvy / 5.0)).round();
    final int socialEnergy = (100 * (sumSocialEnergy / 5.0)).round();
    final int adventurous = (100 * (sumAdventurous / 5.0)).round();

    // 2. Archetype naming - descending rank: "The " + adjective(2nd) + " " + noun(1st)
    final List<MapEntry<String, int>> sortedStats = [
      MapEntry('creativity', creativity),
      MapEntry('techSavvy', techSavvy),
      MapEntry('socialEnergy', socialEnergy),
      MapEntry('adventurous', adventurous),
    ]..sort((a, b) => b.value.compareTo(a.value));

    final nouns = {
      'creativity': ['Creator', 'Visionary', 'Alchemist', 'Stylist', 'Artist', 'Aesthete', 'Designer'],
      'techSavvy': ['Builder', 'Developer', 'Hacker', 'Architect', 'Engineer', 'Optimizer', 'Coder'],
      'socialEnergy': ['Connector', 'Influencer', 'Yapper', 'Vibe-balancer', 'Catalyst', 'Connoisseur'],
      'adventurous': ['Explorer', 'Pioneer', 'Nomad', 'Seeker', 'Roamer', 'Pathfinder', 'Trailblazer'],
    };

    final adjectives = {
      'creativity': ['Creative', 'Aesthetic', 'Expressive', 'Artsy', 'Avant-garde', 'Vibrant', 'Dreamy'],
      'techSavvy': ['Analytical', 'Tech-coded', 'Optimized', 'Algorithmic', 'Caffeine-fueled', 'Highkey-smart'],
      'socialEnergy': ['Social', 'Empathetic', 'High-energy', 'Magnetic', 'Charismatic', 'Outgoing', 'Vocal'],
      'adventurous': ['Adventurous', 'Daring', 'Spontaneous', 'Chaotic', 'Untamed', 'Daring', 'Unstoppable'],
    };

    final String firstKey = sortedStats[0].key;
    final String secondKey = sortedStats[1].key;

    final int seed = cards.map((c) => c.label.hashCode).reduce((a, b) => a ^ b).abs();
    final nounList = nouns[firstKey] ?? ['Explorer'];
    final adjList = adjectives[secondKey] ?? ['Adventurous'];
    final String noun = nounList[seed % nounList.length];
    final String adjective = adjList[seed % adjList.length];
    final String title = 'The $adjective $noun';

    // 3. Star level - average of top-2 stats mapped to 5-tier scale
    final int top2Average = ((sortedStats[0].value + sortedStats[1].value) / 2.0).round();
    int starLevel = 3;
    String starTitle = 'Chill Vibes';

    if (top2Average >= 85) {
      starLevel = 5;
      starTitle = 'Exceptional Vibes';
    } else if (top2Average >= 70) {
      starLevel = 4;
      starTitle = 'Good Vibes';
    } else if (top2Average >= 55) {
      starLevel = 3;
      starTitle = 'Chill Vibes';
    } else if (top2Average >= 40) {
      starLevel = 2;
      starTitle = 'Unique Vibes';
    } else {
      starLevel = 1;
      starTitle = 'Wild Vibes';
    }

    // 4. Generate dynamic 1-sentence description referencing selected interests
    final Map<String, String> resolvedLabels = {};
    for (var card in cards) {
      resolvedLabels[card.category] = card.label;
    }

    final String interest = resolvedLabels['interest'] ?? 'Chess';
    final String passion = resolvedLabels['passion'] ?? 'Coding';
    final String career = resolvedLabels['career'] ?? 'App Developer';
    final String personality = resolvedLabels['personality'] ?? 'The Curious One';
    final String conversation = resolvedLabels['conversation_topic'] ?? 'Deep Talks';

    String cleanText(String text) {
      String s = text.replaceAll(RegExp(r'^.*:\s*'), ''); // Strip prefixes like "Taste in music:"
      s = s.replaceAll(RegExp(r'[_-]'), ' ').trim();
      return s;
    }

    final cleanInterest = cleanText(interest);
    final cleanPassion = cleanText(passion);
    final cleanCareer = cleanText(career);
    final cleanPersonality = cleanText(personality);
    final cleanConversation = cleanText(conversation);

    final String description = 'Driven by $cleanPassion with a highkey love for $cleanInterest, you are always down for late-night talks about $cleanConversation, lowkey manifesting a career as a $cleanCareer while keeping it absolutely $cleanPersonality.';

    final Map<String, List<String>> mottoPool = {
      'techSavvy': [
        "Build first. Doubt later.",
        "Curiosity beats comfort.",
        "Logic over noise, always.",
        "Debugging life one day at a time.",
        "Future-proofed and caffeine-fueled.",
      ],
      'creativity': [
        "Every day deserves a new story.",
        "Creating things that actually hit.",
        "Main character energy, zero script.",
        "Aesthetic eyes, unfiltered mind.",
        "Turning chaos into masterpieces.",
      ],
      'adventurous': [
        "Chasing horizons, not opinions.",
        "Spontaneous moves over planned routines.",
        "Collect moments, skip the filler.",
        "Wild hearts make clean paths.",
        "Outdoors hit different.",
      ],
      'socialEnergy': [
        "Good vibes are non-negotiable.",
        "Talk deep or don't talk at all.",
        "Match my energy or watch me float.",
        "Real connections only.",
        "Making every room feel like home.",
      ],
    };
    final mottos = mottoPool[firstKey] ?? ["Curiosity beats comfort."];
    final String motto = mottos[seed % mottos.length];

    return VibeArchetype(
      title: title,
      description: description,
      motto: motto,
      creativity: creativity,
      techSavvy: techSavvy,
      socialEnergy: socialEnergy,
      adventurous: adventurous,
      starLevel: starLevel,
      starTitle: starTitle,
    );
  }

  static Map<String, double> getFallbackTraits(String category, String label) {
    final String c = category.toLowerCase();
    final String l = label.toLowerCase();

    double creativity = 0.5;
    double techSavvy = 0.5;
    double socialEnergy = 0.5;
    double adventurous = 0.5;

    // ── CREATIVITY SIGNALS ──
    if (l.contains('art') || l.contains('paint') || l.contains('draw') || l.contains('sketch') ||
        l.contains('music') || l.contains('song') || l.contains('guitar') || l.contains('dance') ||
        l.contains('write') || l.contains('poetry') || l.contains('design') || l.contains('fashion') ||
        l.contains('photo') || l.contains('film') || l.contains('creative') || l.contains('craft')) {
      creativity += 0.35;
      socialEnergy += 0.1;
    }

    // ── TECH SAVVY SIGNALS ──
    if (l.contains('code') || l.contains('develop') || l.contains('engineer') || l.contains('tech') ||
        l.contains('robot') || l.contains('gadget') || l.contains('cyber') || l.contains('software') ||
        l.contains('program') || l.contains('data') || l.contains('ai') || l.contains('math') ||
        l.contains('science') || l.contains('game') || l.contains('web')) {
      techSavvy += 0.4;
      socialEnergy -= 0.1;
    }

    // ── ADVENTUROUS SIGNALS ──
    if (l.contains('hike') || l.contains('trek') || l.contains('travel') || l.contains('explore') ||
        l.contains('nature') || l.contains('camp') || l.contains('sport') || l.contains('ride') ||
        l.contains('outdoor') || l.contains('adventure') || l.contains('wild') || l.contains('mountain') ||
        l.contains('forest') || l.contains('beach') || l.contains('world')) {
      adventurous += 0.4;
      creativity += 0.1;
    }

    // ── SOCIAL ENERGY SIGNALS ──
    if (l.contains('community') || l.contains('social') || l.contains('people') || l.contains('talk') ||
        l.contains('chat') || l.contains('yap') || l.contains('group') || l.contains('party') ||
        l.contains('friend') || l.contains('volunteer') || l.contains('club') || l.contains('share') ||
        l.contains('connect') || l.contains('empath') || l.contains('leader')) {
      socialEnergy += 0.35;
      adventurous += 0.1;
    }

    // ── INTROVERT / QUIET SIGNALS ──
    if (l.contains('introvert') || l.contains('quiet') || l.contains('reserved') || l.contains('read') ||
        l.contains('book') || l.contains('lone') || l.contains('solitude') || l.contains('meditate') ||
        l.contains('think') || l.contains('thought') || l.contains('mind')) {
      socialEnergy -= 0.3;
      creativity += 0.15;
    }

    // Category-based baseline biases
    if (c == 'career') {
      techSavvy += 0.1;
    } else if (c == 'interest') {
      creativity += 0.1;
    } else if (c == 'passion') {
      adventurous += 0.1;
    }

    return {
      'creativity': creativity.clamp(0.1, 0.99),
      'techSavvy': techSavvy.clamp(0.1, 0.99),
      'socialEnergy': socialEnergy.clamp(0.1, 0.99),
      'adventurous': adventurous.clamp(0.1, 0.99),
    };
  }
}
