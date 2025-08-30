import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

class PageTransitions {
  // Shared axis transition
  static Route<T> sharedAxis<T>(Widget page, [SharedAxisTransitionType type = SharedAxisTransitionType.horizontal]) {
    return PageRouteBuilder<T>(
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return SharedAxisTransition(
          animation: animation,
          secondaryAnimation: secondaryAnimation,
          transitionType: type,
          child: child,
        );
      },
      pageBuilder: (context, animation, secondaryAnimation) => page,
    );
  }

  // Fade through transition
  static Route<T> fadeThrough<T>(Widget page) {
    return PageRouteBuilder<T>(
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeThroughTransition(
          animation: animation,
          secondaryAnimation: secondaryAnimation,
          child: child,
        );
      },
      pageBuilder: (context, animation, secondaryAnimation) => page,
    );
  }

  // Container transform (hero-like)
  static Route<T> openContainer<T>({
    required Widget fromPage,
    required Widget toPage,
    Color? color,
  }) {
    return PageRouteBuilder<T>(
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOut,
          ),
          child: child,
        );
      },
      pageBuilder: (context, animation, secondaryAnimation) => toPage,
    );
  }
}