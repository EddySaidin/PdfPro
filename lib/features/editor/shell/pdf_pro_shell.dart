import 'package:flutter/material.dart';

class PdfProShell extends StatelessWidget {
  const PdfProShell({
    super.key,
    required this.ribbon,
    required this.center,
    this.leftSidebar,
    this.rightSidebar,
    this.bottomPanel,
    this.statusBar,
  });

  final Widget ribbon;
  final Widget center;
  final Widget? leftSidebar;
  final Widget? rightSidebar;
  final Widget? bottomPanel;
  final Widget? statusBar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          ribbon,
          const Divider(height: 1),
          Expanded(
            child: Row(
              children: [
                if (leftSidebar != null) ...[
                  leftSidebar!,
                  const VerticalDivider(width: 1),
                ],
                Expanded(child: center),
                if (rightSidebar != null) ...[
                  const VerticalDivider(width: 1),
                  rightSidebar!,
                ],
              ],
            ),
          ),
          if (bottomPanel != null) ...[
            const Divider(height: 1),
            bottomPanel!,
          ],
          if (statusBar != null) ...[
            const Divider(height: 1),
            statusBar!,
          ],
        ],
      ),
    );
  }
}
