import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:socket_test_app/env.dart';

// Function to get user input securely
String getInput(String prompt) {
  stdout.write(prompt);
  return stdin.readLineSync() ?? '';
}

// Login function to get auth token
Future<String?> login(String userdata, String password) async {
  try {
    final loginUrl = '${Env.apiUrl}${Env.loginEndpoint}';
    final response = await http.post(
      Uri.parse(loginUrl),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'userdata': userdata,
        'password': password,
      }),
    );

    if (response.statusCode == 200) {
      final body = jsonDecode(response.body);
      return body['data']['access_token'] ?? body['data']['access_token'];
    } else {
      print('❌ Login failed: ${response.body}');
      return null;
    }
  } catch (e) {
    print('❌ Login error: $e');
    return null;
  }
}

// WebSocket connection handler
class ChatConnection {
  WebSocket? _socket;
  final String authToken;
  final String channelId;
  final String sender = 'Bv736iGWSfgCaQOE'; // Add sender ID
  
  // Endpoint used by Laravel to authorize private / presence channels
  final String _authEndpoint = '/broadcasting/auth';

  ChatConnection({required this.authToken, required this.channelId});

  Future<void> connect() async {
    final wsUrl = '${Env.wsUrl}/ws/app/${Env.appKey}';
    
    try {
      _socket = await WebSocket.connect(
        wsUrl,
        headers: {
          'Authorization': '$authToken',
        },
      );

      print('✅ Connected to WebSocket server');
      
      // Listen for messages coming from the Pusher server
      _socket?.listen(
        (data) {
          final decodedData = jsonDecode(data.toString());
          print('📡 Received: $decodedData');

          // When we first connect, Pusher sends "pusher:connection_established"
          if (decodedData['event'] == 'pusher:connection_established') {
            final connectionData = jsonDecode(decodedData['data']);
            final String socketId = connectionData['socket_id'];
            _authorizeAndSubscribe(socketId);
            return; // No further processing needed for this event
          }

          // Handle custom events
          if (decodedData['event'] == 'MessageSent') {
            print('💬 New message: ${decodedData['data']['message']}');
          }
        },
        onError: (error) {
          print('❌ WebSocket error: $error');
        },
        onDone: () {
          print('🔌 WebSocket connection closed');
        },
      );

      // We no longer subscribe immediately. We wait until we receive the
      // socket_id from the "pusher:connection_established" event, after which
      // we will authorize via our backend and finally subscribe.
      
    } catch (e) {
      print('❌ Connection failed: $e');
    }
  }

  // Handles authorization with the backend and sends the subscribe message
  Future<void> _authorizeAndSubscribe(String socketId) async {
    final authUrl = '${Env.wsServiceUrl}$_authEndpoint';

    try {
      final response = await http.post(
        Uri.parse(authUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': '$authToken',
        },
        body: jsonEncode({
          'socket_id': socketId,
          'channel_name': 'private-chat.$channelId',
        }),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final channelAuth = body['auth'];

        if (channelAuth == null) {
          print('❌ Auth response missing "auth" field');
          return;
        }

        _subscribeToChannel(channelAuth);
      } else {
        print('❌ Channel authorization failed: ${response.body}');
      }
    } catch (e) {
      print('❌ Authorization error: $e');
    }
  }

  void _subscribeToChannel(String auth) {
    if (_socket == null) return;

    final subscribeMessage = {
      'event': 'pusher:subscribe',
      'data': {
        'channel': 'private-chat.$channelId',
        'auth': auth,
      },
    };

    _socket?.add(jsonEncode(subscribeMessage));
    print('📨 Subscribed to channel: private-chat.$channelId');
  }

  void sendMessage(String message) {
    if (_socket == null) {
      print('❌ Not connected to WebSocket server');
      return;
    }

    final messageData = {
      'event': 'MessageSent',
      'channel': 'private-chat.$channelId',
      'data': {
        'sender': sender,
        'recipient': channelId,
        'message': message,
        'tempId': '1234567890'
      }
    };

    _socket?.add(jsonEncode(messageData));
    print('📤 Sent message: $message');
  }

  void disconnect() {
    _socket?.close();
    print('🔌 Disconnected from WebSocket server');
  }
}

void main() async {
  print('👋 Welcome to the Chat Test App!\n');
  
  // Get user credentials
  final userdata = getInput('Enter your email or username: ');
  final password = getInput('Enter your password: ');
  
  print('\n🔄 Attempting to login...');
  
  // First, get the auth token
  final authToken = await login(userdata, password);
  
  if (authToken == null) {
    print('❌ Failed to get authentication token');
    return;
  }

  print('✅ Successfully logged in');

  // Create chat connection with the channel ID
  final chat = ChatConnection(
    authToken: authToken,
    channelId: 'ywqdYRKlD0anZuOm', // Your channel ID
  );

  // Connect to WebSocket server
  await chat.connect();

  // Example: Send a test message after 2 seconds
  await Future.delayed(Duration(seconds: 2));
  chat.sendMessage('Hello from Dart client! 👋');

  // Keep the program running to maintain the WebSocket connection
  print('🔄 Listening for messages... (Press Ctrl+C to exit)');
}