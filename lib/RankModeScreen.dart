import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RankModeScreen extends StatefulWidget {
  const RankModeScreen({super.key});

  @override
  State<RankModeScreen> createState() => _RankModeScreenState();
}

class _RankModeScreenState extends State<RankModeScreen> {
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
  int timeLeft = 6;
  String lastColor = "";
  Timer? _timer;
  final int currentCircleCount = 9;
  List<Map<String, dynamic>> buttons = [];
  bool isGameOver = false;

  BannerAd? _bannerAd;
  bool _isAdLoaded = false;

  // THIS IS THE CORRECT SUBSCRIPTION TYPE
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  @override
  void initState() {
    super.initState();
    _checkOnlineAndListen();
    loadHighScore();
    startNewRound();
    startTimer();

    _bannerAd = BannerAd(
      size: AdSize.banner,
      adUnitId: 'ca-app-pub-9672752770727370/4595914570',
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

  Future<void> loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      highScore = prefs.getInt('rankHighScore') ?? 0;
    });
  }

  Future<void> saveHighScore(int newScore) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('rankHighScore', newScore);
  }

  Future<void> _checkOnlineAndListen() async {
    final result = await Connectivity().checkConnectivity();
    if (result == ConnectivityResult.none && mounted) {
      _showOfflineAndPop();
    }
    // SUBSCRIBE TO THE NEW API STREAM
    _connectivitySubscription =
        Connectivity().onConnectivityChanged.listen((results) {
          // results is List<ConnectivityResult>
          if (results.contains(ConnectivityResult.none) && mounted) {
            _showOfflineAndPop();
          }
        });
  }

  void _showOfflineAndPop() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Internet Required"),
        content: const Text("Internet connection is required to play Rank Mode."),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
            child: const Text("OK"),
          )
        ],
      ),
      barrierDismissible: false,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _bannerAd?.dispose();
    _connectivitySubscription?.cancel();
    super.dispose();
  }

  void startNewRound() {
    _timer?.cancel();
    setState(() {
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
      timeLeft = 6;
      isGameOver = false;
    });
    startTimer();
  }

  void startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        if (timeLeft <= 1) {
          timer.cancel();
          isGameOver = true;
          gameOver();
        } else {
          timeLeft--;
        }
      });
    });
  }

  void handleChoice(String label, String actualColor) {
    if (isGameOver) return;
    if (lastColor.isEmpty || label == lastColor) {
      setState(() {
        score += timeLeft;
        lastColor = actualColor;
      });
      startNewRound();
    } else {
      setState(() {
        isGameOver = true;
      });
      _timer?.cancel();
      gameOver();
    }
  }

  void restartGame() {
    setState(() {
      score = 0;
      timeLeft = 6;
      lastColor = "";
      isGameOver = false;
    });
    startNewRound();
  }

  void gameOver() async {
    _timer?.cancel();

    // Update local high score if beaten
    if (score > highScore) {
      await saveHighScore(score);
      setState(() {
        highScore = score;
      });
    }

    // Save to Firestore
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final scoreData = {
          'uid': user.uid,
          'email': user.email,
          'score': score,
          'timestamp': FieldValue.serverTimestamp(),
        };
        await FirebaseFirestore.instance
            .collection('rankhighscore')
            .add(scoreData);
      }
    } catch (e) {
      print("Failed to save rank mode score: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rank Mode'),
        backgroundColor: Colors.green,
      ),
      backgroundColor: Colors.grey[100],
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Top section (Score/Highscore/Timer)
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
            const SizedBox(height: 20),

            // Game grid
            Expanded(
              child: GridView.count(
                crossAxisCount: 3,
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
                    onPressed: isGameOver
                        ? null
                        : () => handleChoice(btn['label'], btn['color']),
                    child: Text(
                      btn['label'],
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                    ),
                  );
                }).toList(),
              ),
            ),




            // Game instructions or Game Over
            isGameOver
                ? Column(
              children: [
                const Text(
                  "Game Over!",
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.red),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: restartGame,
                  child: const Text('Restart'),
                )
              ],
            )
                : const Padding(
              padding: EdgeInsets.only(top: 20, bottom: 12),
              child: Text(
                "Tap the color that matches the previous round's name.\nScore = Seconds left when you answer!",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.black54),
              ),
            ),

            const SizedBox(height: 10),

            // ------------- BANNER AD AT BOTTOM -------------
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
