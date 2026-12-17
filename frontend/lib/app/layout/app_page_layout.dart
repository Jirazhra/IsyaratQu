import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';

class AppPageLayout extends StatelessWidget {
  const AppPageLayout({
    super.key,
    required this.header,
    required this.profileControl,
    required this.child,
    this.isAdmin = false,
  });

  final Widget header;
  final Widget profileControl;
  final Widget child;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.extraLarge + AppSpacing.small,
          isAdmin ? AppSpacing.medium : AppSpacing.extraLarge,
          AppSpacing.large,
          AppSpacing.large,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 720) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth,
                          ),
                          child: profileControl,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.medium),
                      header,
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: header),
                    const SizedBox(width: AppSpacing.medium),
                    Flexible(child: profileControl),
                  ],
                );
              },
            ),
            SizedBox(height: isAdmin ? AppSpacing.medium : AppSpacing.section),
            child,
          ],
        ),
      ),
    );
  }
}
