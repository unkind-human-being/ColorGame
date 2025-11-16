import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class RankLeaderboardScreen extends StatefulWidget {
  const RankLeaderboardScreen({super.key});

  @override
  State<RankLeaderboardScreen> createState() => _RankLeaderboardScreenState();
}

class _RankLeaderboardScreenState extends State<RankLeaderboardScreen> {
  List<String> leaderboardEntries = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchTopScores();
  }

  Future<void> fetchTopScores() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('rankhighscore') // <-- Different collection!
          .orderBy('score', descending: true)
          .limit(10)
          .get();

      List<Future<String>> tasks = snapshot.docs.map((doc) async {
        final uid = doc.get('uid') ?? '';
        final score = doc.get('score') ?? 0;

        try {
          final userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
          final name = userDoc.data()?['name'] ?? 'Unknown';
          return "$name||$score";
        } catch (_) {
          return "Unknown||$score";
        }
      }).toList();

      final results = await Future.wait(tasks);

      setState(() {
        leaderboardEntries = results;
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Failed to load leaderboard: ${e.toString()}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🏅 Rank Mode Leaderboard'),
        centerTitle: true,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : leaderboardEntries.isEmpty
          ? const Center(child: Text('No scores yet.'))
          : Padding(
        padding: const EdgeInsets.all(16),
        child: ListView.separated(
          itemCount: leaderboardEntries.length,
          separatorBuilder: (context, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final parts = leaderboardEntries[index].split("||");
            final name = parts[0];
            final score = parts[1];
            final rank = index + 1;

            // 🎖 Highlight top 3
            final isTop3 = index < 3;
            final color = isTop3 ? Colors.green[100] : Colors.white;

            return Container(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 4,
                    offset: Offset(2, 2),
                  ),
                ],
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: isTop3 ? Colors.green : Colors.grey.shade300,
                  child: Text(
                    '$rank',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                title: Text(
                  name,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                ),
                trailing: Text(
                  '🎯 $score',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
