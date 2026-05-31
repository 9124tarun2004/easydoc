import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../utils/connectivity_helper.dart';

/// A slim banner that appears at the top of the screen when offline.
/// Wrap any Scaffold body with this widget.
class NetworkAwareBanner extends StatefulWidget {
  final Widget child;
  const NetworkAwareBanner({super.key, required this.child});

  @override
  State<NetworkAwareBanner> createState() => _NetworkAwareBannerState();
}

class _NetworkAwareBannerState extends State<NetworkAwareBanner>
    with SingleTickerProviderStateMixin {
  bool _isOnline = true;
  late AnimationController _animController;
  late Animation<double> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _slideAnim = Tween<double>(begin: -1, end: 0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );

    // Check initial state
    ConnectivityHelper.isConnected().then((online) {
      if (mounted) {
        setState(() => _isOnline = online);
        if (!online) _animController.forward();
      }
    });

    // Listen for changes
    ConnectivityHelper.onConnectivityChanged.listen((online) {
      if (!mounted) return;
      setState(() => _isOnline = online);
      if (!online) {
        _animController.forward();
      } else {
        _animController.reverse();
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AnimatedBuilder(
          animation: _slideAnim,
          builder: (_, child) => Transform.translate(
            offset: Offset(0, _slideAnim.value * 40),
            child: child,
          ),
          child: _isOnline
              ? const SizedBox.shrink()
              : Container(
                  width: double.infinity,
                  color: AppColors.error,
                  padding: const EdgeInsets.symmetric(
                      vertical: 6, horizontal: 16),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.wifi_off_rounded,
                          color: Colors.white, size: 14),
                      SizedBox(width: 6),
                      Text(
                        'No internet connection',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        Expanded(child: widget.child),
      ],
    );
  }
}
