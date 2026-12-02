import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'vibe_card_screen.dart';

// ── DESIGN TOKENS ──────────────────────────────────────────
const Color kGreen      = Color(0xFF024425);
const Color kWhite      = Color(0xFFFFFFFF);
const Color kOffWhite   = Color(0xFFF7F9F7);
const Color kLightGrey  = Color(0xFFF2F4F2);
const Color kTextGrey   = Color(0xFF8A8A8A);
const Color kLightGreen = Color(0xFFE8F5E9);
const Color kGold       = Color(0xFFD4A843);
const Color kPickGreen  = Color(0xFF2ECC71);
const Color kSkipRed    = Color(0xFFE74C3C);

const List<String> kCategories = [
  'interest',
  'passion',
  'career',
  'personality',
  'conversation_topic',
];

const Map<String, String> kQuestions = {
  'interest':           'What are you into?',
  'passion':            'What drives you?',
  'career':             'Where are you headed?',
  'personality':        'Which one is you?',
  'conversation_topic': 'What do you love talking about?',
};

// Returns a still-life/object specific Unsplash keyword search term related to card topic
String getKeywordsForCard(String label) {
  final clean = label.toLowerCase();
  if (clean.contains('chess') || clean.contains('strategy')) return 'chessboard,chess';
  if (clean.contains('music') || clean.contains('song') || clean.contains('singing') || clean.contains('guitar') || clean.contains('band')) return 'guitar,music,vinyl';
  if (clean.contains('synthesizer') || clean.contains('dj') || clean.contains('beat') || clean.contains('production')) return 'synthesizer,dj-mixer';
  if (clean.contains('writer') || clean.contains('writing') || clean.contains('poetry') || clean.contains('story')) return 'fountain-pen,notebook,letters';
  if (clean.contains('hiking') || clean.contains('camping') || clean.contains('outdoor') || clean.contains('nature')) return 'forest,campfire,backpack';
  if (clean.contains('read') || clean.contains('book') || clean.contains('literature')) return 'bookshelf,book,coffee';
  if (clean.contains('photo') || clean.contains('camera')) return 'vintage-camera,lens';
  if (clean.contains('travel') || clean.contains('explore') || clean.contains('destination')) return 'passport,compass,map';
  if (clean.contains('code') || clean.contains('developer') || clean.contains('program') || clean.contains('software')) return 'keyboard,code,desk-setup';
  if (clean.contains('art') || clean.contains('paint') || clean.contains('draw')) return 'paintbrushes,palette,easel';
  if (clean.contains('cook') || clean.contains('food') || clean.contains('chef') || clean.contains('baking')) return 'cooking,ingredients,baking';
  if (clean.contains('sport') || clean.contains('tennis') || clean.contains('swim') || clean.contains('skate') || clean.contains('run') || clean.contains('fitness')) return 'tennis-racket,skateboard,sneakers';
  if (clean.contains('startup') || clean.contains('business') || clean.contains('finance') || clean.contains('hustle')) return 'notebook,desk,office-still-life';
  if (clean.contains('movie') || clean.contains('cinema') || clean.contains('film')) return 'popcorn,cinema-projector';
  if (clean.contains('law') || clean.contains('court') || clean.contains('justice')) return 'gavel,books-still-life';
  if (clean.contains('animal') || clean.contains('dog') || clean.contains('cat') || clean.contains('pet')) return 'pet-toys,collar';
  if (clean.contains('garden') || clean.contains('plant') || clean.contains('flower')) return 'houseplants,succulents';
  if (clean.contains('yoga') || clean.contains('mindful') || clean.contains('mental') || clean.contains('meditate')) return 'yoga-mat,stones,candles';
  if (clean.contains('fashion') || clean.contains('outfit') || clean.contains('style')) return 'clothes-hanger,sneakers';
  
  // General fallback using word extraction
  final words = clean.replaceAll(RegExp(r'[^a-zA-Z\s]'), '').split(' ');
  final longWords = words.where((w) => w.length > 3).toList();
  if (longWords.isNotEmpty) {
    return '${longWords.join(",")},still-life';
  }
  return 'abstract-still-life,gold-green';
}

/// Premium mapping that guarantees every card in the database has a classy, Gen Z description, title and custom illustration.
Map<String, dynamic> getCardDisplayDetails(String cardId, String defaultLabel) {
  // Format clean title
  String cleanTitle = defaultLabel.replaceAll(RegExp(r'[_-]'), ' ').trim();
  if (cleanTitle.length > 25) {
    cleanTitle = '${cleanTitle.substring(0, 22)}...';
  }
  cleanTitle = cleanTitle.split(' ').map((word) {
    if (word.isEmpty) return '';
    return word[0].toUpperCase() + word.substring(1).toLowerCase();
  }).join(' ');

  // ----------------------------------------------------------------------
  // 📍 MANUAL CONFIGURATION MAP:
  // Add or modify images and descriptions for any card in this map!
  // Key: Lowercase card label or card ID (without spaces or underscores).
  // ----------------------------------------------------------------------
  final Map<String, Map<String, String>> manualCards = {
    'astronomy': {
      'image': 'assets/images/astronomy.png',
      'description': "From nebulae to black holes, let's talk about the universe, star-gazing spots, and the mysteries of deep space.",
    },
    'athlete': {
      'image': 'assets/images/athlete.png',
      'description': "Chasing personal records and staying active. Whether it's training schedules, track sessions, or fitness tips, let's connect.",
    },
    'badminton': {
      'image': 'assets/images/badminton.png',
      'description': "Fast rallies, sharp smashes, and court coverage. Looking for a buddy to play some weekend singles or discuss technique.",
    },
    'basketball': {
      'image': 'assets/images/basketball.png',
      'description': "Nothing beats the sound of a clean swish. Let's talk favorite players, pick-up games, or shoot some hoops together.",
    },
    'beingseen': {
      'image': 'assets/images/being_seen.jpg',
      'description': "Embracing authenticity, self-expression, and standing out. Let's exchange thoughts on art, identity, and finding your spotlight.",
    },
    'beingunstoppable': {
      'image': 'assets/images/being unstoppable.png',
      'description': "Refusing to back down, breaking boundaries, and pushing limits. Let's talk drive, ambition, and making things happen.",
    },
    'beingthebest': {
      'image': 'assets/images/being_the_best.jpg',
      'description': "Pushing limits and striving for excellence. Let's swap goals, discuss focus strategies, and inspire each other.",
    },
    'biggestfears': {
      'image': 'assets/images/biggest fears.png',
      'description': "From public speaking to the unknown, sharing what scares us helps us grow. What's your absolute biggest fear?",
    },
    'boardgames': {
      'image': 'assets/images/board games.png',
      'description': "Strategizing, rolling dice, and friendly rivalries. Let's discuss favorite board games, Catan, or plan a game night.",
    },
    'bookmovierecs': {
      'image': 'assets/images/book movie recs.png',
      'description': "Exchanging top picks for reads and screens. Let's trade bookmarks, debate movie endings, and find our next obsession.",
    },
    'breakingrecords': {
      'image': 'assets/images/breaking records.png',
      'description': "Pushing past personal limits and setting new benchmarks. Let's share stories of milestones, challenges, and triumph.",
    },
    'buildingacommunity': {
      'image': 'assets/images/building a community.png',
      'description': "Connecting people, organizing events, and building safe spaces. Let's discuss fostering inclusivity and collaboration.",
    },
    'buildingthings': {
      'image': 'assets/images/building things.png',
      'description': "Creating hands-on structures, mechanics, and physical designs. Let's share blueprints, woodworking, or maker projects.",
    },
    'carsbikes': {
      'image': 'assets/images/cars bikes.png',
      'description': "Cruising roads, engineering machinery, and detailing vehicles. Let's talk engines, dream rides, and scenic road trips.",
    },
    'changingthesystem': {
      'image': 'assets/images/changing the system.png',
      'description': "Advocating for reform, environmental action, and positive social changes. Let's swap ideas on activism and clean energy.",
    },
    'chasingfame': {
      'image': 'assets/images/chasing fame.png',
      'description': "Standing in the spotlight, building a personal brand, and being heard. Let's connect on content creation, media, and staging.",
    },
    'chef': {
      'image': 'assets/images/chef.jpg',
      'description': "Creating culinary art, masterfully mixing flavors, and running a kitchen. Let's discuss recipes, baking hacks, and favorite foods.",
    },
    'chess': {
      'image': 'assets/images/chess.jpg',
      'description': "Deep strategy, planning moves ahead, and mental battles. Let's play a chess game, discuss openings, or share favorite chess content.",
    },
    'climateplanet': {
      'image': 'assets/images/climate_planet.jpg',
      'description': "Protecting our home, discussing climate science, and sustainability. Let's talk about eco-habits, conservation, and nature.",
    },
    'coding': {
      'image': 'assets/images/coding.jpg',
      'description': "Writing elegant code, debugging complex scripts, and building apps. Let's collaborate on projects, share setups, or talk tech.",
    },
    'conspiracytheories': {
      'image': 'assets/images/conspiracy_theories.jpg',
      'description': "Diving down rabbit holes, uncovering mysteries, and questioning everything. Let's swap theories on aliens, history, and secret lore.",
    },
    'anime': {
      'image': 'assets/images/anime.png',
      'description': "Discussing manga storylines, favorite character arcs, and dynamic animation styles. Let's chat recommendations.",
    },
    'architect': {
      'image': 'assets/images/architect.png',
      'description': "Drafting physical structures, designing user flows, and balancing form and function. Let's share blueprints.",
    },
    'artistcareer': {
      'image': 'assets/images/artist career.png',
      'description': "Navigating creative industries, showcasing portfolios, and manifesting artistic expression. Let's share sketches.",
    },
    'apptechtalk': {
      'image': 'assets/images/app tech talk.png',
      'description': "Discussing tech innovations, app design trends, and hardware setups. Let's talk about the future of tech.",
    },
    'animalandpet': {
      'image': 'assets/images/animal and pet stories.png',
      'description': "Sharing stories of animal companions, pet training tips, and rescue work. Let's swap photos of our favorite pets.",
    },
    'animalandpetstories': {
      'image': 'assets/images/animal and pet stories.png',
      'description': "Sharing stories of animal companions, pet training tips, and rescue work. Let's swap photos of our favorite pets.",
    },
    'goalsanddreams': {
      'image': 'assets/images/future_plans.png',
      'description': "Setting vision boards, mapping long-term dreams, and leveling up. Let's talk goals.",
    },
    'thisorthat': {
      'image': 'assets/images/this_or_that.png',
      'description': "Impossible dilemmas, quick decisions, and fun debates. Up for a game?",
    },
    'contentcreatorcareer': {
      'image': 'assets/images/content_creator_career.jpg',
      'description': "Designing content calendars, video editing setups, and building visual presence. Let's swap creation hacks.",
    },
    'cookingbaking': {
      'image': 'assets/images/cooking_baking.jpg',
      'description': "Whipping up sweet desserts, experimental dinners, and kitchen creations. Let's talk baking formulas.",
    },
    'creatingmusic': {
      'image': 'assets/images/creating_music.jpg',
      'description': "Mixing soundscapes, composing tracks, and playing musical instruments. Let's talk chords and beat production.",
    },
    'cricket': {
      'image': 'assets/images/cricket.jpeg',
      'description': "Following live matches, talking player stats, or playing some street cricket on weekends.",
    },
    'crushtalk': {
      'image': 'assets/images/crush_talk.jpg',
      'description': "Sharing relationship advice, text analyses, and stories of crushes. Let's talk romance and dating.",
    },
    'cryptoweb3': {
      'image': 'assets/images/crypto_web3.jpg',
      'description': "Unpacking block protocol, decentralization, web3 apps, and market trends. Let's talk tech stacks.",
    },
    'cybersecurityexpert': {
      'image': 'assets/images/cybersecurity_expert.jpg',
      'description': "Securing data packets, studying network architecture, and testing system vulnerabilities.",
    },
    'dance': {
      'image': 'assets/images/dance.jpg',
      'description': "Choreographing routines, practicing street styles, and exploring movement to beats.",
    },
    'deeptalks': {
      'image': 'assets/images/deep_talks.jpg',
      'description': "Diving into late-night philosophy, meaningful life questions, and exploring core values.",
    },
    'designer': {
      'image': 'assets/images/designer.jpg',
      'description': "Designing interfaces, graphics, typefaces, and layout patterns. Let's look at style guidelines.",
    },
    'designingthefuture': {
      'image': 'assets/images/designing_the_future.jpg',
      'description': "Discussing future concepts, AI interfaces, and positive ecological design ideas.",
    },
    'discoveringsomething': {
      'image': 'assets/images/discovering something.png',
      'description': "Investigating new facts, researching history, and deep-diving into interesting topics.",
    },
    'doctor': {
      'image': 'assets/images/doctor.jpg',
      'description': "Learning life sciences, medical diagnostics, and sharing wellness and physiology facts.",
    },
    'dramatea': {
      'image': 'assets/images/drama_tea.jpg',
      'description': "Exchanging internet tea, trending commentary, and analyzing pop culture moments.",
    },
    'drawingart': {
      'image': 'assets/images/drawing_art.jpg',
      'description': "Sketching, ink work, painting canvas, and exploring color schemes. Let's talk styles.",
    },
    'engineer': {
      'image': 'assets/images/engineer.png',
      'description': "Solving technical problems, hardware mechanisms, and system optimization rules.",
    },
    'entrepreneur': {
      'image': 'assets/images/entrepreneur.jpg',
      'description': "Launching business ideas, pitch proposals, marketing strategies, and startup growth.",
    },
    'environmentalscientist': {
      'image': 'assets/images/environmental_scientist.jpg',
      'description': "Studying ecological biology, soil metrics, clean water, and planetary green science.",
    },
    'exploringtheworld': {
      'image': 'assets/images/exploring_the_world.jpg',
      'description': "Checking off travel lists, packing backpacks, and discovering foreign cities.",
    },
    'expressingmyself': {
      'image': 'assets/images/expressing_myself.jpg',
      'description': "Being raw, authentic, and unfiltered. Let's talk self-expression, style, and living out loud.",
    },
    'fashiondesigner': {
      'image': 'assets/images/fashion_designer.jpg',
      'description': "Sketching patterns, draping fabrics, and crafting lookbooks. Let's connect on design and style concepts.",
    },
    'fashionstyle': {
      'image': 'assets/images/fashion_style.jpg',
      'description': "Curating the perfect aesthetic, styling trends, and thrift finds. Let's talk fits and aesthetic boards.",
    },
    'favouriteshowsmovies': {
      'image': 'assets/images/favourite_shows_movies.jpg',
      'description': "Binging series, reviewing movies, and analyzing plots. Let's trade watchlist recommendations.",
    },
    'filmmakercareer': {
      'image': 'assets/images/filmmaker_career.jpg',
      'description': "Directing, screenwriting, and cinematic lighting. Let's swap ideas for visual storytelling and screenplays.",
    },
    'financialanalyst': {
      'image': 'assets/images/financial_analyst.jpg',
      'description': "Analyzing market charts, investing strategies, and financial models. Let's talk future economics.",
    },
    'findingmypurpose': {
      'image': 'assets/images/finding_my_purpose.jpg',
      'description': "Self-discovery, exploring life paths, and mapping personal goals. Let's connect on a deeper level.",
    },
    'fitnessgym': {
      'image': 'assets/images/fitness_gym.jpg',
      'description': "Hitting PRs, consistency in routines, and physical wellness. Let's share training tips and workouts.",
    },
    'foodopinions': {
      'image': 'assets/images/food_opinions.jpg',
      'description': "Debating hot food takes, rating local eateries, and reviewing dishes. Let's share top dining spots.",
    },
    'football': {
      'image': 'assets/images/football.jpg',
      'description': "Clean strikes, tactical plays, and matchday energy. Let's talk teams, players, and peak moments.",
    },
    'funnystories': {
      'image': 'assets/images/funny_stories.png',
      'description': "Sharing hilarious situations, meme material, and chaotic life stories. Let's swap laugh-out-loud moments.",
    },
    'futureplans': {
      'image': 'assets/images/future_plans.png',
      'description': "Setting vision boards, mapping long-term dreams, and leveling up. Let's talk goals and execution.",
    },
    'gamedeveloper': {
      'image': 'assets/images/game_developer.png',
      'description': "Designing levels, logic mechanics, and coding gameplay systems. Let's swap game projects and concepts.",
    },
    'gaming': {
      'image': 'assets/images/gaming.jpg',
      'description': "Deep lore, fast-paced lobbies, and competitive matches. Let's connect on favorite releases and setups.",
    },
    'goingplaces': {
      'image': 'assets/images/going_places.png',
      'description': "Always on the move, chasing new experiences, and expanding horizons. Let's talk travel plans.",
    },
    'helpingpeople': {
      'image': 'assets/images/helping_people.png',
      'description': "Volunteering, community service, and showing up for others. Let's talk empathy and making an impact.",
    },
    'hikingcamping': {
      'image': 'assets/images/hiking_camping.jpg',
      'description': "Discovering trails, sleeping under starry skies, and outdoor gear. Let's plan a hiking trip.",
    },
    'hottakes': {
      'image': 'assets/images/hot_takes.png',
      'description': "Unfiltered opinions, debate-sparking thoughts, and hot commentary. Let's talk about the unspeakable.",
    },
    'hustlegrind': {
      'image': 'assets/images/hustle_grind.png',
      'description': "Staying productive, building side projects, and manifesting success. Let's talk about the grind.",
    },
    'influencer': {
      'image': 'assets/images/influencer.jpg',
      'description': "Creating trends, visual aesthetic styling, and engaging communities. Let's swap curation tricks.",
    },
    'inspiringothers': {
      'image': 'assets/images/inspiring_others.png',
      'description': "Sharing motivation, supporting dreams, and lifting spirits. Let's connect and build a positive space.",
    },
    'journalist': {
      'image': 'assets/images/journalist.png',
      'description': "Investigating stories, writing reports, and chasing headlines. Let's talk news and truth.",
    },
    'lawyer': {
      'image': 'assets/images/lawyer.jpg',
      'description': "Debating case law, legal structure logic, and public policy rules. Let's discuss courts and justice.",
    },
    'learningeverything': {
      'image': 'assets/images/learning_everything.png',
      'description': "Deep research, endless curiosity, and reading Wikipedia tabs at 2 AM. Let's share random facts.",
    },
    'leavingalegacy': {
      'image': 'assets/images/leaving_a_legacy.png',
      'description': "Building things that endure, mentoring others, and crafting a meaningful path. Let's discuss values.",
    },
    'levellingup': {
      'image': 'assets/images/levelling_up.png',
      'description': "Always working on personal growth, self-improvement, and acquiring skills. Let's level up together.",
    },
    'lifeadvice': {
      'image': 'assets/images/life_advice.png',
      'description': "Exchanging perspective, discussing lessons, and sharing wisdom. Let's support each other's path.",
    },
    'livingonmyterms': {
      'image': 'assets/images/living_on_my_terms.png',
      'description': "Embracing freedom, making original decisions, and defying expectations. Let's share independent vibes.",
    },
    'localhiddengems': {
      'image': 'assets/images/local_hidden_gems.png',
      'description': "Finding the best spots that aren't on social media. Let's swap coordinates for secret spots.",
    },
    'makingadifference': {
      'image': 'assets/images/making_a_difference.png',
      'description': "Working for positive shifts, green environmental changes, and social equity. Let's take action.",
    },
    'makingartthathits': {
      'image': 'assets/images/making_art_that_hits.png',
      'description': "Creating expressive pieces, bold strokes, and art with emotional weight. Let's share portfolios.",
    },
    'makingpeoplefeel': {
      'image': 'assets/images/making_people_feel.png',
      'description': "Creating empathy, telling deep stories, and connecting on a human level. Let's talk values.",
    },
    'marinebiologist': {
      'image': 'assets/images/marine_biologist.jpg',
      'description': "Studying sea ecosystems, marine life behaviors, and ocean preservation. Let's talk deep sea.",
    },
    'martialarts': {
      'image': 'assets/images/martial_arts.jpg',
      'description': "Discipline, technique mastery, and self-defense forms. Let's discuss schedules and training.",
    },
    'music': {
      'image': 'assets/images/music.jpg',
      'description': "Listening to albums on repeat, discussing genres, and discovering tracks. Let's trade playlists.",
    },
    'musicartists': {
      'image': 'assets/images/music_artists.jpg',
      'description': "Chasing live gigs, studying lyrics, and ranking album discographies. Let's talk favorites.",
    },
    'musiciancareer': {
      'image': 'assets/images/musician_career.jpg',
      'description': "Writing melodies, playing gigs, and practicing instruments. Let's discuss sound projects.",
    },
    'mythology': {
      'image': 'assets/images/mythology.png',
      'description': "Exploring ancient gods, legendary folklore, and historical epics. Let's talk deep lore.",
    },
    'natureoutdoors': {
      'image': 'assets/images/nature_outdoors.png',
      'description': "Replacing screen time with green time. Hidden trails, clean air, and planetary beauty.",
    },
    'painting': {
      'image': 'assets/images/painting.png',
      'description': "Working with brushes, acrylic colors, watercolor washes, and palettes. Let's share drafts.",
    },
    'pettydebates': {
      'image': 'assets/images/petty_debates.png',
      'description': "Playfully arguing trivial questions. Let's debate cereal status, pizza toppings, or minor topics.",
    },
    'photography': {
      'image': 'assets/images/photography.jpg',
      'description': "Catching lighting grids, clean focal lenses, and freezing frames. Let's share captures.",
    },
    'pilot': {
      'image': 'assets/images/pilot.jpg',
      'description': "Aviation science, flight simulators, and navigating skies. Let's talk planes and geography.",
    },
    'podcasts': {
      'image': 'assets/images/podcasts.png',
      'description': "Listening to audio talk, chat shows, history summaries, and commentaries. Let's share recommendations.",
    },
    'politician': {
      'image': 'assets/images/politician.jpg',
      'description': "Public leadership, government systems, policy ideas, and debate rules. Let's talk future reforms.",
    },
    'protectinganimals': {
      'image': 'assets/images/protecting_animals.png',
      'description': "Caring for species, rescue updates, animal shelter support, and wildlife care. Let's talk pets.",
    },
    'psychologist': {
      'image': 'assets/images/psychologist.png',
      'description': "Understanding human patterns, emotional intelligence, and cognitive behaviors. Let's chat.",
    },
    'reading': {
      'image': 'assets/images/reading.png',
      'description': "Losing yourself in print books, fiction scripts, and deep novels. Let's share bookmarks.",
    },
    'realitytv': {
      'image': 'assets/images/reality_tv.jpg',
      'description': "Unwinding with reality drama, pop trends, and commentary yapping. Let's swap show takes.",
    },
    'researcher': {
      'image': 'assets/images/researcher.png',
      'description': "Data checking, checking archives, publishing studies, and searching facts. Let's talk insights.",
    },
    'robotics': {
      'image': 'assets/images/robotics.png',
      'description': "Building circuitry, microprocessors, mechanical logic, and sensors. Let's talk projects.",
    },
    'savingtheplanet': {
      'image': 'assets/images/saving_the_planet.png',
      'description': "Eco-habits, recycling protocols, carbon footprints, and global green science.",
    },
    'schoolsituations': {
      'image': 'assets/images/school_situations.png',
      'description': "Surviving exams, funny classroom banter, study groups, and campus highlights. Let's talk.",
    },
    'singing': {
      'image': 'assets/images/singing.jpeg',
      'description': "Vocal lines, performance stages, pitch scales, and cover tracks. Let's share clips.",
    },
    'skateboarding': {
      'image': 'assets/images/skateboarding.jpeg',
      'description': "Kickflips, street spots, and park sessions. Let's talk boards, tricks, and favorite skate culture.",
    },
    'softwaredeveloper': {
      'image': 'assets/images/software_developer.jpg',
      'description': "Writing clean code, architecture patterns, and building applications. Let's talk tech stacks.",
    },
    'speakingup': {
      'image': 'assets/images/speaking_up.png',
      'description': "Voice for truth, standing firm on core principles, and advocating for what matters.",
    },
    'sportscoach': {
      'image': 'assets/images/sports_coach.png',
      'description': "Drills, team leadership, strategic playbook design, and player growth. Let's talk sports.",
    },
    'sportsmoments': {
      'image': 'assets/images/sports_moments.png',
      'description': "Buzzer-beaters, clutch plays, and legendary comeback stories. What's your iconic moment?",
    },
    'startingsomething': {
      'image': 'assets/images/starting_something.png',
      'description': "Taking step one, launching fresh projects, and turning vision into reality.",
    },
    'startupbusinessideas': {
      'image': 'assets/images/startup_business_ideas.png',
      'description': "Pitch decks, market gaps, product design, and early traction. Let's talk business ideas.",
    },
    'swimming': {
      'image': 'assets/images/swimming.jpg',
      'description': "Early morning laps, stroke mechanics, and water endurance. Let's talk pool training.",
    },
    'teacher': {
      'image': 'assets/images/teacher.jpg',
      'description': "Guiding minds, simplifying complex concepts, and encouraging curiosity.",
    },
    'tellingstories': {
      'image': 'assets/images/telling_stories.png',
      'description': "Crafting narratives, engaging plots, and captivating delivery. What's your best story?",
    },
    'tennis': {
      'image': 'assets/images/tennis.jpg',
      'description': "Grand slams, topspin groundstrokes, and match tactics. Let's hit some balls.",
    },
    'theadventurousone': {
      'image': 'assets/images/the_adventurous_one.png',
      'description': "Thriving on adrenaline, unexplored paths, and spontaneous trips. Ready for the next ride?",
    },
    'theambitiousone': {
      'image': 'assets/images/the_ambitious_one.png',
      'description': "High goals, relentless focus, and constant execution. Let's level up together.",
    },
    'theboldone': {
      'image': 'assets/images/the_bold_one.png',
      'description': "Making unapologetic moves, taking chances, and standing out from the crowd.",
    },
    'thechillone': {
      'image': 'assets/images/the_chill_one.png',
      'description': "Unwinding, low-stress vibes, and enjoying the present moment. Keeping it relaxed.",
    },
    'thecompetitiveone': {
      'image': 'assets/images/the_competitive_one.png',
      'description': "Loves winning, game nights, and pushing performance limits. Up for a challenge?",
    },
    'thecreativeone': {
      'image': 'assets/images/the_creative_one.png',
      'description': "Thinking outside the box, visual arts, and inventive ideas. Let's trade inspiration.",
    },
    'thecuriousone': {
      'image': 'assets/images/the_curious_one.png',
      'description': "Asking why, rabbit hole topics, and constant discovery. What are you exploring?",
    },
    'thedreamer': {
      'image': 'assets/images/the_dreamer.png',
      'description': "Big visions, starry skies, and imagining what's possible. Let's share moonshot ideas.",
    },
    'theempatheticone': {
      'image': 'assets/images/the_empathetic_one.png',
      'description': "Deep listening, understanding feelings, and supportive energy. Always here for you.",
    },
    'theextrovert': {
      'image': 'assets/images/the_extrovert.png',
      'description': "Energized by crowds, meeting new people, and vibrant social events. Let me hear your vibe.",
    },
    'thefreespirit': {
      'image': 'assets/images/the_free_spirit.png',
      'description': "Unbound by rigid rules, going with the flow, and embracing freedom. Living unscripted.",
    },
    'thefunnyone': {
      'image': 'assets/images/the_funny_one.png',
      'description': "Quick wit, jokes, and keeping the energy light and hilarious. What's your funniest memory?",
    },
    'thegroundedone': {
      'image': 'assets/images/the_grounded_one.png',
      'description': "Calm presence, practical wisdom, and steady perspective. Keeping it real always.",
    },
    'thehustler': {
      'image': 'assets/images/the_hustler.png',
      'description': "Early mornings, side projects, and constant momentum. Let's talk grind and goals.",
    },
    'theidealist': {
      'image': 'assets/images/the_idealist.png',
      'description': "Believing in a better world, high values, and positive change. Let me hear your vision.",
    },
    'theintrovert': {
      'image': 'assets/images/the_introvert.png',
      'description': "Recharging in quiet spaces, deep 1-on-1 chats, and rich inner worlds.",
    },
    'theleader': {
      'image': 'assets/images/the_leader.png',
      'description': "Setting direction, inspiring teams, and taking accountability. Leading by example.",
    },
    'theloyalone': {
      'image': 'assets/images/the_loyal_one.png',
      'description': "Sticking by friends, trustworthy energy, and reliable presence. Real connection matters.",
    },
    'theminimalist': {
      'image': 'assets/images/the_minimalist.png',
      'description': "Less clutter, intentional choices, and prioritizing experiences over things.",
    },
    'thenerd': {
      'image': 'assets/images/the_nerd.png',
      'description': "Proudly geeky about deep topics, tech, sci-fi, and specialized lore. What are you geeking out on?",
    },
    'theobserver': {
      'image': 'assets/images/the_observer.png',
      'description': "Noticing small details, quiet analysis, and insightful awareness. Seeing what others miss.",
    },
    'theorganisedone': {
      'image': 'assets/images/the_organised_one.png',
      'description': "Color-coded plans, structured routines, and efficient systems. Clean execution.",
    },
    'theoverthinker': {
      'image': 'assets/images/the_overthinker.png',
      'description': "Analyzing every scenario, 2 AM thoughts, and deep reflection. Let's unravel details.",
    },
    'thepeacemaker': {
      'image': 'assets/images/the_peacemaker.png',
      'description': "Resolving conflicts, bringing harmony, and gentle diplomacy. Keeping the vibe balanced.",
    },
    'theperfectionist': {
      'image': 'assets/images/the_perfectionist.png',
      'description': "Precision in execution, high standards, and attention to detail. Quality first.",
    },
    'theprotector': {
      'image': 'assets/images/the_protector.jpeg',
      'description': "Standing up for friends, safe spaces, and guarding what matters most. Always got your back.",
    },
    'thequietone': {
      'image': 'assets/images/the_quiet_one.jpeg',
      'description': "Quiet water runs deep. Meaningful presence, peaceful energy, and thoughtful chats.",
    },
    'therealist': {
      'image': 'assets/images/the_realist.jpeg',
      'description': "Clear facts, practical outcomes, and grounded expectations. Telling it like it really is.",
    },
    'therebel': {
      'image': 'assets/images/the_rebel.jpeg',
      'description': "Challenging status quo rules, independent paths, and breaking traditions.",
    },
    'therisktaker': {
      'image': 'assets/images/the_risk_taker.png',
      'description': "Leaping before looking, high stakes, and high rewards. Fortune favors the brave.",
    },
    'thesocialbutterfly': {
      'image': 'assets/images/the_social_butterfly.png',
      'description': "Flitting between groups, making instant connections, and bringing people together.",
    },
    'thespontaneousone': {
      'image': 'assets/images/the_spontaneous_one.png',
      'description': "Last-minute plans, unscripted adventures, and zero hesitation. Ready to go!",
    },
    'thestoryteller': {
      'image': 'assets/images/the_storyteller_p.png',
      'description': "Painting vivid scenes, holding attention, and passing down tales. Let's swap stories.",
    },
    'thestorytellerp': {
      'image': 'assets/images/the_storyteller_p.png',
      'description': "Painting vivid scenes, holding attention, and passing down tales. Let's swap stories.",
    },
    'thewittyone': {
      'image': 'assets/images/the_witty_one.png',
      'description': "Fast comebacks, clever wordplay, and sharp humor. Keeping the banter alive.",
    },
    'theatreacting': {
      'image': 'assets/images/theatre_acting.png',
      'description': "Stage presence, monologue prep, character study, and dramatic arts. Let's talk theater.",
    },
    'throwbacks': {
      'image': 'assets/images/throwbacks.png',
      'description': "Nostalgia, classic tunes, retro aesthetic memory lanes, and early 2000s vibes.",
    },
    'travel': {
      'image': 'assets/images/travel.png',
      'description': "Passports, new cities, flight tickets, and cultural immersion. What's your next spot?",
    },
    'travelbucketlist': {
      'image': 'assets/images/travel_bucket_list.png',
      'description': "Must-visit places, dream itineraries, and world landmarks. Let's trade bucket list spots.",
    },
    'unpopularopinions': {
      'image': 'assets/images/unpopular_opinions.png',
      'description': "Spilling spicy takes that break consensus. What's your most controversial non-political take?",
    },
    'weirdfacts': {
      'image': 'assets/images/weird_facts.png',
      'description': "Bizarre trivia, odd history, and mind-bending science facts. Tell me something weird!",
    },
    'whatstrending': {
      'image': 'assets/images/whats_trending.png',
      'description': "Viral memes, current internet lore, and pop trends. What's taking over your feed?",
    },
    'wouldyourather': {
      'image': 'assets/images/would_you_rather.png',
      'description': "Impossible dilemmas, tough hypothetical choices, and fun debates. Up for a game?",
    },
    'writingmyownstory': {
      'image': 'assets/images/writing_my_own_story.png',
      'description': "Crafting my own narrative, taking ownership, and defining my legacy.",
    },
    'yoga': {
      'image': 'assets/images/yoga.png',
      'description': "Flexibility, breathwork flow, mindful movement, and mat routines. Let's talk wellness.",
    },
  };

  // Default fallback values
  String description = 'Sharing a mutual appreciation for $cleanTitle. Looking forward to discussing this and exchanging unique vibes during our ride.';
  String imagePath = 'https://images.unsplash.com/photo-1599586120429-48286b5f4eea?w=600&auto=format&fit=crop&q=60'; // fallback tennis rackets

  // Match lookup key (lowercase, letters and numbers only)
  final String labelLookupKey = defaultLabel.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  final String idLookupKey = cardId.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  // 1. Try to find direct match in the configuration map
  Map<String, String>? matchedConfig = manualCards[labelLookupKey] ?? manualCards[idLookupKey];

  // 2. If not found, try fuzzy match (if map key is a substring of the card ID or title)
  if (matchedConfig == null) {
    for (var entry in manualCards.entries) {
      if (labelLookupKey.contains(entry.key) || idLookupKey.contains(entry.key)) {
        matchedConfig = entry.value;
        break;
      }
    }
  }

  // 3. Apply configurations if found, or fall back to general category keywords
  if (matchedConfig != null) {
    if (matchedConfig['description'] != null) {
      description = matchedConfig['description']!;
    }
    if (matchedConfig['image'] != null) {
      imagePath = matchedConfig['image']!;
    }
  } else {
    // Dynamic Unsplash fallback categories based on keyword matching
    String categoryId = '1599586120429-48286b5f4eea';
    final query = cleanTitle.toLowerCase();
    if (query.contains('music') || query.contains('beat')) categoryId = '1511671782779-c97d3d27a1d4';
    if (query.contains('code') || query.contains('tech') || query.contains('program') || query.contains('web')) categoryId = '1555066931-4365d14bab8c';
    if (query.contains('read') || query.contains('book')) categoryId = '1544947950-fa07a98d237f';
    if (query.contains('nature') || query.contains('hiking') || query.contains('camp') || query.contains('outdoor')) categoryId = '1441974231531-c6227db76b6e';
    if (query.contains('cook') || query.contains('bake') || query.contains('chef') || query.contains('food')) categoryId = '1556910103-1c02745aae4d';
    if (query.contains('travel') || query.contains('explore') || query.contains('trip') || query.contains('go')) categoryId = '1469854523086-cc02fe5d8800';
    if (query.contains('art') || query.contains('paint') || query.contains('draw') || query.contains('artist')) categoryId = '1460661419201-fd4cebc8f8b5';
    if (query.contains('anime') || query.contains('cartoon') || query.contains('game')) categoryId = '1607604276583-eef5d076aa5f';
    if (query.contains('gardening') || query.contains('plant') || query.contains('flower')) categoryId = '1485955900006-10f4377b841e';
    if (query.contains('yoga') || query.contains('mindful') || query.contains('meditat')) categoryId = '1506126613408-eca07ce68773';
    if (query.contains('fashion') || query.contains('style') || query.contains('outfit')) categoryId = '1489987707025-afb232f7ea0f';
    
    imagePath = 'https://images.unsplash.com/photo-$categoryId?w=600&auto=format&fit=crop&q=60';
  }

  return {
    'title': cleanTitle,
    'imagePath': imagePath,
    'description': description,
  };
}

class SwipeScreen extends StatefulWidget {
  const SwipeScreen({super.key});
  @override
  State<SwipeScreen> createState() => _SwipeScreenState();
}

class _SwipeScreenState extends State<SwipeScreen>
    with SingleTickerProviderStateMixin {

  final FirebaseFirestore _db   = FirebaseFirestore.instance;
  final FirebaseAuth      _auth = FirebaseAuth.instance;

  int  _catIndex  = 0;
  int  _cardIndex = 0;
  List<Map<String, dynamic>> _cards = [];
  bool _loading   = true;
  bool _animating = false;
  final Map<String, Map<String, String>> _chosenCards = {};

  double _dx = 0;
  double _dy = 0;

  late AnimationController _ac;

  @override
  void initState() {
    super.initState();
    _ac = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _fetchCards();
  }

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  // ── FETCH CARDS (RESOLVES NULL CARDID ISSUES) ──────────────

  final Set<String> _seenCardsInCategory = {};

  Future<void> _fetchCards() async {
    setState(() {
      _loading   = true;
      _cards     = [];
      _cardIndex = 0;
      _dx        = 0;
      _dy        = 0;
      _seenCardsInCategory.clear();
    });

    try {
      final snap = await _db
          .collection('interest_cards')
          .where('category', isEqualTo: kCategories[_catIndex])
          .get();

      final seenKeys = <String>{};
      final List<Map<String, dynamic>> list = [];

      for (var d in snap.docs) {
        final map = d.data();
        map['cardId'] = d.id; // Inject card document ID to prevent null swipe references!
        if (map['active'] != true) continue;

        final key = (map['label'] ?? d.id)
            .toString()
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]'), '');

        if (!seenKeys.contains(key)) {
          seenKeys.add(key);
          list.add(map);
        }
      }

      list.shuffle();

      if (list.isNotEmpty) {
        final firstKey = (list[0]['label'] ?? list[0]['cardId'])
            .toString()
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]'), '');
        _seenCardsInCategory.add(firstKey);
      }

      if (mounted) setState(() { _cards = list; _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── ANIMATION ─────────────────────────────────────────────

  Future<void> _animateOff(int direction) async {
    if (_animating) return;
    setState(() => _animating = true);

    final double startX = _dx;
    final double startY = _dy;
    final double endX   = direction * 600.0;

    _ac.reset();

    void listener() {
      final t = Curves.easeIn.transform(_ac.value);
      setState(() {
        _dx = startX + (endX - startX) * t;
        _dy = startY * (1 - t);
      });
    }

    _ac.addListener(listener);
    await _ac.forward();
    _ac.removeListener(listener);

    setState(() { _dx = 0; _dy = 0; _animating = false; });
  }

  Future<void> _snapBack() async {
    if (_animating) return;
    setState(() => _animating = true);

    final double startX = _dx;
    final double startY = _dy;

    _ac.reset();

    void listener() {
      final t = Curves.elasticOut.transform(_ac.value);
      setState(() {
        _dx = startX * (1 - t);
        _dy = startY * (1 - t);
      });
    }

    _ac.addListener(listener);
    await _ac.forward();
    _ac.removeListener(listener);

    setState(() { _dx = 0; _dy = 0; _animating = false; });
  }

  // ── PICK ──────────────────────────────────────────────────

  Future<void> _pick() async {
    if (_animating || _cards.isEmpty) return;

    final card     = _cards[_cardIndex];
    final uid      = _auth.currentUser?.uid ?? 'mock_teen_user';
    final category = kCategories[_catIndex];

    _chosenCards[category] = {
      'cardId': card['cardId'].toString(),
      'label': card['label'].toString(),
    };

    await _animateOff(1);

    final isLast = _catIndex == kCategories.length - 1;

    try {
      await _db
          .collection('users')
          .doc(uid)
          .collection('swipes')
          .add({
        'userId':    uid,
        'cardId':    card['cardId'],
        'label':     card['label'],
        'category':  category,
        'direction': 'right',
        'sessionId': 'onboarding',
        'timestamp': FieldValue.serverTimestamp(),
      });

      await _db.collection('user_profiles').doc(uid).set({
        'categoryScores.$category': {
          'cardId': card['cardId'],
          'label':  card['label'],
        },
        'completedCategories':  FieldValue.arrayUnion([category]),
        'lastUpdatedAt':        FieldValue.serverTimestamp(),
        if (isLast) 'onboardingCompleted': true,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('pick save error: $e');
    }

    if (!mounted) return;

    if (isLast) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => VibeCardScreen(
            uid: uid,
            initialChoices: _chosenCards,
          ),
        ),
      );
    } else {
      setState(() => _catIndex++);
      await _fetchCards();
    }
  }

  // ── SKIP ──────────────────────────────────────────────────

  Future<void> _skip() async {
    if (_animating || _cards.isEmpty) return;

    final card = _cards[_cardIndex];
    final uid  = _auth.currentUser?.uid ?? 'mock_teen_user';

    await _animateOff(-1);

    setState(() {
      // Mark current card as seen
      final currentKey = (card['label'] ?? card['cardId'])
          .toString()
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]'), '');
      _seenCardsInCategory.add(currentKey);

      // Check if user has completed ALL unique cards in this category
      if (_seenCardsInCategory.length >= _cards.length) {
        // ONLY repeat/reshuffle once EVERY card in this category has been seen!
        _seenCardsInCategory.clear();
        _cards.shuffle();
        _cardIndex = 0;
        if (_cards.isNotEmpty) {
          final newKey = (_cards[0]['label'] ?? _cards[0]['cardId'])
              .toString()
              .toLowerCase()
              .replaceAll(RegExp(r'[^a-z0-9]'), '');
          _seenCardsInCategory.add(newKey);
        }
      } else {
        // Advance to next unseen card in the deck
        _cardIndex++;
        if (_cardIndex >= _cards.length) {
          _cardIndex = 0;
        }
      }
    });

    _db.collection('users').doc(uid).collection('swipes').add({
      'userId':    uid,
      'cardId':    card['cardId'],
      'label':     card['label'],
      'category':  kCategories[_catIndex],
      'direction': 'left',
      'sessionId': 'onboarding',
      'timestamp': FieldValue.serverTimestamp(),
    }).ignore();
  }

  // ── PAN ───────────────────────────────────────────────────

  void _onPanStart(DragStartDetails d) {
    if (_animating) return;
    setState(() { _dx = 0; _dy = 0; });
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_animating) return;
    setState(() { _dx += d.delta.dx; _dy += d.delta.dy; });
  }

  void _onPanEnd(DragEndDetails d) {
    if (_animating) return;
    final vx = d.velocity.pixelsPerSecond.dx;
    if (_dx > 80 || vx > 500) {
      _pick();
    } else if (_dx < -80 || vx < -500) {
      _skip();
    } else {
      _snapBack();
    }
  }

  // ── BUILD ─────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: kWhite,
      body: SafeArea(
        child: Column(
          children: [
            _brandingHeader(),
            const Divider(height: 1, color: Color(0xFFEEEEEE)),
            _currentSessionBar(),
            const SizedBox(height: 16),
            _instructionBanner(),
            const SizedBox(height: 18),
            _taglineHeader(),
            const SizedBox(height: 12),
            Expanded(child: _cardStack(size)),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ── BRANDING HEADER ────────────────────────────────────────

  Widget _brandingHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/logo.png',
                width: 42,
                height: 42,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 42,
                  height: 42,
                  color: kGreen,
                  child: const Center(
                    child: Icon(Icons.airport_shuttle_rounded, color: kGold, size: 24),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TEENCABS',
                  style: TextStyle(
                    color: Color(0xFF1D211D),
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome,
                      color: kGreen,
                      size: 11,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      'BUDDYGO',
                      style: TextStyle(
                        color: kGreen.withValues(alpha: 0.8),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),

      ],
    ),
  );

  // ── CURRENT SESSION STATUS BAR ─────────────────────────────

  Widget _currentSessionBar() => Container(
    color: const Color(0xFFFAF9F6),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.circle,
                  color: Color(0xFFE05C5C),
                  size: 8,
                ),
                SizedBox(width: 6),
                Text(
                  'CURRENT SESSION',
                  style: TextStyle(
                    color: Color(0xFFE05C5C),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
            SizedBox(height: 4),
            Text(
              'Discovering your ride vibe...',
              style: TextStyle(
                color: Color(0xFF4A4A4A),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Text(
              'MATCHES',
              style: TextStyle(
                color: kTextGrey,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              '$_catIndex/5',
              style: const TextStyle(
                color: Color(0xFF1D211D),
                fontSize: 22,
                fontWeight: FontWeight.w900,
                height: 1.1,
              ),
            ),
          ],
        ),
      ],
    ),
  );

  // ── INSTRUCTION BANNER ─────────────────────────────────────

  Widget _instructionBanner() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F5F2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: kGreen,
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Icon(
                Icons.bolt_rounded,
                color: kWhite,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Swipe Right to Vibe',
                  style: TextStyle(
                    color: Color(0xFF1D211D),
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Find your perfect travel buddy',
                  style: TextStyle(
                    color: Color(0xFF6E726E),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  // ── CENTERED DYNAMIC TAGLINE HEADER ────────────────────────

  Widget _taglineHeader() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Center(
      child: Text(
        kQuestions[kCategories[_catIndex]] ?? 'Discovering your ride vibe...',
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Color(0xFF1D211D),
          fontSize: 21,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.3,
        ),
      ),
    ),
  );

  // ── CARD STACK ────────────────────────────────────────────

  Widget _cardStack(Size size) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: kGreen, strokeWidth: 2));
    }
    if (_cards.isEmpty) {
      return const Center(
        child: Text('No cards found.', style: TextStyle(color: kTextGrey)));
    }

    final swipePct = (_dx.abs() / 100).clamp(0.0, 1.0);
    final goRight  = _dx > 0;

    return Stack(
      alignment: Alignment.center,
      children: [
        if (_cardIndex + 1 < _cards.length)
          Transform.scale(
            scale: 0.94 + (swipePct * 0.06),
            child: Transform.translate(
              offset: Offset(0, 10 - swipePct * 10),
              child: _buildCard(size, _cards[_cardIndex + 1], false),
            ),
          ),

        GestureDetector(
          onPanStart:  _onPanStart,
          onPanUpdate: _onPanUpdate,
          onPanEnd:    _onPanEnd,
          child: Transform.translate(
            offset: Offset(_dx, _dy),
            child: Transform.rotate(
              angle: _dx / 1200,
              child: Stack(
                children: [
                  _buildCard(size, _cards[_cardIndex], true),
                  if (swipePct > 0.15)
                    Positioned(
                      top: 32,
                      left:  goRight ? 32 : null,
                      right: goRight ? null : 32,
                      child: Opacity(
                        opacity: swipePct,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 8),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: goRight ? kPickGreen : kSkipRed,
                              width: 3.0,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            goRight ? 'VIBE' : 'SKIP',
                            style: TextStyle(
                              color: goRight ? kPickGreen : kSkipRed,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── CARD BUILDER ──────────────────────────────────────────

  Widget _buildCard(Size size, Map<String, dynamic> card, bool isTop) {
    final rawLabel = card['label'] as String? ?? '';
    final cardId   = card['cardId'] as String? ?? '';
    final details  = getCardDisplayDetails(cardId, rawLabel);
    
    final title       = details['title'] as String;
    final imagePath   = details['imagePath'] as String;
    final description = details['description'] as String;

    return Container(
      width:  size.width * 0.85,
      height: size.height * 0.52,
      decoration: BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFEBEBEB), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isTop ? 0.05 : 0.02),
            blurRadius: isTop ? 28 : 12,
            offset: Offset(0, isTop ? 10 : 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. High Quality Image Asset / Network Area
          Expanded(
            flex: 5,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(23)),
              child: _buildCardImage(imagePath),
            ),
          ),
          
          const Divider(height: 1, color: Color(0xFFF0F0F0)),
          
          // 2. Info Area
          Expanded(
            flex: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF0F1E16),
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF6E726E),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper widget to render both static assets and dynamic high-quality Unsplash source photos
  Widget _buildCardImage(String path) {
    if (path.startsWith('http')) {
      return Image.network(
        path,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            color: const Color(0xFFFAFAFA),
            child: const Center(
              child: CircularProgressIndicator(color: kGreen, strokeWidth: 2),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) => Container(
          color: const Color(0xFFFAFAFA),
          child: const Center(
            child: Icon(Icons.image_outlined, color: kTextGrey, size: 40),
          ),
        ),
      );
    } else {
      return Image.asset(
        path,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          color: const Color(0xFFFAFAFA),
          child: const Center(
            child: Icon(Icons.image_outlined, color: kTextGrey, size: 40),
          ),
        ),
      );
    }
  }
}