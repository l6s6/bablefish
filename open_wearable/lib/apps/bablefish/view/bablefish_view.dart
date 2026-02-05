import 'package:flutter/material.dart';
import 'package:flutter_platform_widgets/flutter_platform_widgets.dart';
import 'package:open_wearable/apps/bablefish/view/recordings_list_view.dart';
import 'package:open_wearable/apps/bablefish/view/sessions_view.dart';

/// Main view of the Bablefish app with a tabbed interface.
///
/// Provides navigation between two main sections:
/// - Sessions: Displays active or past conversation sessions
/// - Recordings: Shows a list of saved recordings
class BablefishView extends StatefulWidget {
  const BablefishView({super.key});

  @override
  State<BablefishView> createState() => _BablefishViewState();
}

class _BablefishViewState extends State<BablefishView> {
  static const int _kDefaultTab = 0;

  late PlatformTabController _controller;
  late List<Widget> _tabs;

  @override
  void initState() {
    super.initState();
    // Initialize tab controller with Sessions tab selected by default
    _controller = PlatformTabController(initialIndex: _kDefaultTab);
    // Define the two main tabs/pages
    _tabs = [
      SessionsPage(),
      RecordingsListPage(),
    ];
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PlatformTabScaffold(
      tabController: _controller,
      // Use IndexedStack to preserve state of tabs when switching
      bodyBuilder: (context, index) => IndexedStack(
        index: index,
        children: _tabs,
      ),
      // Define bottom navigation items
      items: [
        BottomNavigationBarItem(
          icon: Icon(Icons.people),
          label: "Sessions",
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.chat_bubble_outline),
          label: "Recordings",
        ),
      ],
    );
  }
}
