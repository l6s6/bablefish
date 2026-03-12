import 'package:flutter/material.dart';
import 'package:flutter_platform_widgets/flutter_platform_widgets.dart';
import 'package:open_wearable/apps/bablefish/view/recordings_list_view.dart';
import 'package:open_wearable/apps/bablefish/view/sessions_view.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/gesture_view_model.dart';
import 'package:provider/provider.dart';

/// Main view of the Bablefish app with a tabbed interface.
///
/// Provides navigation between two main sections:
/// - Sessions: Displays active or past conversation sessions
/// - Recordings: Shows a list of saved recordings
///
/// Manages gesture lifecycle:
/// - Enables gestures when view is initialized
/// - Disables gestures when back button is pressed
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
      const SessionsPage(),
      const RecordingsListPage(),
    ];

    // Enable gestures when BablefishView is initialized
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<GestureViewModel>().setEnabled(true);
        debugPrint('BablefishView: Gestures enabled');
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) {
          // Disable gestures when back button is pressed
          context.read<GestureViewModel>().setEnabled(false);
          debugPrint('BablefishView: Back button pressed, gestures disabled');
        }
      },
      child: PlatformTabScaffold(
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
      ),
    );
  }
}
