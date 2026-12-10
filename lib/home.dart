import 'package:crypto/colors/appColors.dart';
import 'package:material_ui/material_ui.dart';

class Home extends StatefulWidget {
  const new({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Center(
          child: Text(
            'Welcome to Crypto App',
            style: TextStyle(fontSize: 24, color: Appcolors.appTheme),
          ),
        ),
      )
      );
  }
}