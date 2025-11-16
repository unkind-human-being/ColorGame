import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game_over_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final List<String> colorPool = [
    'Red', 'Green', 'Blue', 'Black', 'Purple', 'Orange',
    'Pink', 'Skyblue', 'Gray', 'Yellow', 'Brown'
  ];

  final Map<String, Color> colorMap = {
    'Red': Colors.red,
    'Green': Colors.green,
    'Blue': Colors.blue,
    'Black': Colors.black,
    'Purple': Colors.purple,
    'Orange': Color.fromARGB(255, 255, 165, 0),
    'Pink': Color(0xFFFF69B4),
    'Skyblue': Color(0xFF87CEEB),
    'Gray': Colors.grey,
    'Yellow': Color(0xFFFFD700),
    'Brown': Color(0xFF8B4513),
  };

  int score = 0;
  int highScore = 0;
  int timeLeft = 15;
  String lastColor = "";
  Timer? _timer;

  int currentCircleCount = 2;
  List<Map<String, dynamic>> buttons = [];

  BannerAd? _bannerAd;
  bool _isAdLoaded = false;

  @override
  void initState() {
    super.initState();
    loadHighScore();
    startNewRound();
    startTimer();

    // Initialize and load Banner Ad
    _bannerAd = BannerAd(
      size: AdSize.banner,
      adUnitId: 'ca-app-pub-9672752770727370/4595914570', // <-- Your real AdMob Banner Ad Unit ID
      listener: BannerAdListener(
        onAdLoaded: (ad) => setState(() => _isAdLoaded = true),
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          setState(() => _isAdLoaded = false);
        },
      ),
      request: AdRequest(),
    )..load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _bannerAd?.dispose();
    super.dispose();
  }

  Future<void> loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      highScore = prefs.getInt('highScore') ?? 0;
    });
  }

  Future<void> saveHighScore(int newScore) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('highScore', newScore);
  }

  void startNewRound() {
    _timer?.cancel();
    setState(() {
      if (score >= 70) {
        currentCircleCount = 9;
      } else if (score >= 60) {
        currentCircleCount = 8;
      } else if (score >= 50) {
        currentCircleCount = 7;
      } else if (score >= 40) {
        currentCircleCount = 6;
      } else if (score >= 30) {
        currentCircleCount = 5;
      } else if (score >= 20) {
        currentCircleCount = 4;
      } else if (score >= 10) {
        currentCircleCount = 3;
      } else {
        currentCircleCount = 2;
      }

      buttons.clear();

      final colors = colorPool.toList()..shuffle();
      final usedColors = colors.take(currentCircleCount).toList();

      List<String> labels;
      if (lastColor.isEmpty) {
        labels = colorPool.toList()..shuffle();
        labels = labels.take(currentCircleCount).toList();
      } else {
        final incorrectLabels = colorPool.where((c) => c != lastColor).toList()..shuffle();
        labels = incorrectLabels.take(currentCircleCount - 1).toList();
        final insertIndex = Random().nextInt(currentCircleCount);
        labels.insert(insertIndex, lastColor);
      }

      for (int i = 0; i < currentCircleCount; i++) {
        buttons.add({
          'color': usedColors[i],
          'label': labels[i],
        });
      }
    });
    startTimer();
  }


  void startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(seconds: 1), (timer) {
      setState(() {
        if (timeLeft <= 0) {
          gameOver("⏱️ Time's up!");
          _timer?.cancel();
        } else {
          timeLeft--;
        }
      });
    });
  }

  void handleChoice(String label, String actualColor) {
    if (lastColor.isEmpty || label == lastColor) {
      setState(() {
        lastColor = actualColor;
        score++;
        timeLeft += 3;
      });
      startNewRound();
    } else {
      gameOver("❌ Wrong match!");
    }
  }

  // ----------- IMPROVED GAME OVER (Highscore & Firestore) -----------
  void gameOver(String reason) async {
    _timer?.cancel();

    // Update local high score if beaten
    if (score > highScore) {
      await saveHighScore(score);
      setState(() {
        highScore = score;
      });
    }

    // Prevent further actions if widget is not mounted
    if (!mounted) return;

    // Immediately navigate to the GameOver screen
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => GameOverScreen(
          reason: reason,
          score: score,
        ),
      ),
    );

    // Save the score to Firestore only if user is signed in (online)
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final scoreData = {
          'uid': user.uid,
          'email': user.email,
          'score': score,
          'timestamp': Timestamp.now(),
        };
        FirebaseFirestore.instance.collection('highscores').add(scoreData)
            .catchError((error) {
          print("Failed to save score: $error");
        });
      }
    } catch (e) {
      print("Error during gameOver Firebase: $e");
    }
  }
  // ----------- END GAME OVER -----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text(
          'Color Memory Match',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.lightBlueAccent,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // ---------- Top Section (Score/Timer/Highscore) ----------
            Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Score: $score',
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                        Text('High Score: $highScore',
                            style: TextStyle(fontSize: 16, color: Colors.orange, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    Text('⏳ $timeLeft s',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  ],
                ),
                SizedBox(height: 20),
              ],
            ),

            // ---------- Middle Section (Game Grid) ----------
            Expanded(
              child: GridView.count(
                crossAxisCount: currentCircleCount > 3 ? 3 : currentCircleCount,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                children: buttons.map((btn) {
                  return ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colorMap[btn['color']],
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      elevation: 6,
                    ),
                    onPressed: () => handleChoice(btn['label'], btn['color']),
                    child: Text(
                      btn['label'],
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                    ),
                  );
                }).toList(),
              ),
            ),

            // ---------- Instructional Text ----------
            const Padding(
              padding: EdgeInsets.only(top: 20, bottom: 12),
              child: Text(
                "Tap the color that matches the previous round's name.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.black54),
              ),
            ),

            // ---------- Bottom: Ad Banner ----------
            _isAdLoaded && _bannerAd != null
                ? SizedBox(
              height: _bannerAd!.size.height.toDouble(),
              width: _bannerAd!.size.width.toDouble(),
              child: AdWidget(ad: _bannerAd!),
            )
                : SizedBox(height: 56),
          ],
        ),
      ),
    );
  }
}

