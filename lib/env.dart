import 'package:envied/envied.dart';

part 'env.g.dart';

@Envied(path: '.env')
abstract class Env {
  @EnviedField(varName: 'API_URL')
  static const String apiUrl = _Env.apiUrl;
  
  @EnviedField(varName: 'LOGIN_ENDPOINT')
  static const String loginEndpoint = _Env.loginEndpoint;
  
  @EnviedField(varName: 'WS_URL')
  static const String wsUrl = _Env.wsUrl;

  @EnviedField(varName: 'WS_SERVICE_URL')
  static const String wsServiceUrl = _Env.wsServiceUrl;
  
  @EnviedField(varName: 'APP_KEY')
  static const String appKey = _Env.appKey;
} 