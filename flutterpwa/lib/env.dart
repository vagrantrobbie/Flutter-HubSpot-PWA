import 'package:envied/envied.dart';
part "env.g.dart";

@envied
abstract class Env {
  @EnviedField(varName: "ENVIRONMENT_NAME")
  static const String environmentName = _Env.environmentName;
}