import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/failures/failure.dart';
import '../../../core/failures/failure_messages.dart';
import '../../../core/l10n/generated/app_localizations.dart';

/// The shell's loading, failure, and loaded states, in one place.
///
/// Every perceptible operation in the application renders through this rather
/// than each screen growing its own spinner and its own error text.
///
/// The case worth naming: when the operation fails while the loading state is
/// showing, the spinner is *replaced* by the message and a retry. It is never
/// left spinning, and it is never dismissed into an unchanged screen with
/// nothing said.
class AsyncStateView<T> extends StatelessWidget {
  /// Creates a view over [value].
  const AsyncStateView({
    required this.value,
    required this.onRetry,
    required this.builder,
    this.emptyBuilder,
    this.isEmpty,
    super.key,
  });

  /// The operation being presented.
  final AsyncValue<T> value;

  /// Runs the operation again, from the failure state.
  final VoidCallback onRetry;

  /// Builds the loaded state.
  final Widget Function(BuildContext context, T data) builder;

  /// Builds the empty state, when the screen has one.
  ///
  /// Kept separate from [builder] so the empty state is a distinct thing on
  /// screen rather than an empty list.
  final Widget Function(BuildContext context)? emptyBuilder;

  /// Whether [T] counts as empty. Required alongside [emptyBuilder].
  final bool Function(T data)? isEmpty;

  @override
  Widget build(BuildContext context) => switch (value) {
    // An error that is not a [Failure] has no family to name, so none is
    // invented for it: it falls through to the unexpected-failure message,
    // which is what an error the application does not know reads as anyway.
    AsyncError(:final error) => ShellFailureView(
      failure: error is Failure ? error : null,
      onRetry: onRetry,
    ),
    // Checked after the error so a refresh that fails reports the failure
    // rather than sitting on a spinner: AsyncValue keeps `isLoading` true
    // while it re-runs, and the loading state gives way.
    AsyncLoading() => const ShellLoadingView(),
    AsyncData(:final value) =>
      emptyBuilder != null && (isEmpty?.call(value) ?? false)
          ? emptyBuilder!(context)
          : builder(context, value),
  };
}

/// The loading state every operation shows while it runs.
///
/// Bifrost's loading state, with no label of its own on screen: the state
/// is announced as "Loading", as it always was, and not written under the
/// indicator.
class ShellLoadingView extends StatelessWidget {
  /// Creates the loading state.
  const ShellLoadingView({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).loading,
    child: const BifrostLoadingState(),
  );
}

/// The failure state, with a retry.
///
/// The app's own rather than Bifrost's error state: what it has to say is a
/// sentence with no title, which Bifrost's state would have to promote to a
/// heading. It is drawn from the same tokens, spaced as Bifrost's states
/// are, and scrolls where it is taller than its room. Every view that failed
/// as a whole uses it, a pushed page's as much as the shell's: a screen that
/// says its own words passes them as [message], and its own label for the
/// retry as [retryLabel].
class ShellFailureView extends StatelessWidget {
  /// Creates the failure state for [failure], or saying [message].
  const ShellFailureView({
    required this.onRetry,
    this.failure,
    this.message,
    this.retryLabel,
    this.focusesRetry = true,
    super.key,
  });

  /// What went wrong, when it was a typed failure.
  ///
  /// `null` when the operation threw something outside the failure model — a
  /// bug rather than a condition — which reads as the unexpected-failure
  /// message. Either way the owner gets a sentence and a retry, never a stack
  /// trace.
  final Failure? failure;

  /// What it says, where the screen says it in its own words rather than
  /// by [failure]'s family.
  final String? message;

  /// The retry's label, where the screen has its own; "Retry" otherwise.
  final String? retryLabel;

  /// Whether the retry takes the focus when the state appears, as the
  /// shell's views' always has. A page whose failure never took it (the
  /// autofill page's) passes false: where focus lands is behaviour, and the
  /// sentence is then what a screen reader reads first.
  final bool focusesRetry;

  /// Runs the operation again.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return ShellStateScroll(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: BifrostSizes.formMax),
        child: Padding(
          padding: const EdgeInsets.all(BifrostSpace.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.error_outline,
                  color: BifrostColors.of(context).error,
                ),
              ),
              const SizedBox(height: BifrostSpace.s12),
              Text(
                message ??
                    failure?.localizedMessage(l10n) ??
                    l10n.failureUnexpected,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: BifrostSpace.s16),
              // Autofocused unless the caller says otherwise: on a failure
              // state the retry *is* the screen's primary action, and it has
              // to be reachable without a pointer (see [focusesRetry]).
              FilledButton.icon(
                autofocus: focusesRetry,
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: Text(retryLabel ?? l10n.retry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A state view centred in its room, and scrolling where it is taller.
///
/// Bifrost's state views are a centred column that does not scroll: on a
/// small phone with large text the column is taller than the room the
/// controls above it leave, and would overflow.
class ShellStateScroll extends StatelessWidget {
  /// Creates the room for [child].
  const ShellStateScroll({required this.child, super.key});

  /// The state view.
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) => SingleChildScrollView(
      // Never the screen's primary scroll: the list it stands in for is.
      primary: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: room.hasBoundedWidth ? room.maxWidth : 0,
          minHeight: room.hasBoundedHeight ? room.maxHeight : 0,
        ),
        child: Center(child: child),
      ),
    ),
  );
}
