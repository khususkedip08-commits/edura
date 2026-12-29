import 'package:material_ui/material_ui.dart';
import 'flashcards_screen.dart';
import 'memory_training_screen.dart';

class MemoryHubScreen extends StatelessWidget {
  const MemoryHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Ingatan'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Smart Flashcard'),
              Tab(text: 'Memory Training'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            FlashcardsTabView(),
            MemoryTrainingTabView(),
          ],
        ),
      ),
    );
  }
}
