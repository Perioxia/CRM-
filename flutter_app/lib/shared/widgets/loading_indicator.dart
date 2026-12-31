import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';

class AppLoadingIndicator extends StatelessWidget {
  final double size;

  const AppLoadingIndicator({super.key, this.size = 28});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: size,
        height: size,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          color: context.desk.accent,
        ),
      ),
    );
  }
}
