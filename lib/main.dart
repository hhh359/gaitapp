import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:provider/provider.dart';
// ignore: depend_on_referenced_packages
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:vibration/vibration.dart';
import 'dart:convert'; // 确保导入base64编码库

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ChangeNotifierProvider(
      create: (_) => MqttState(prefs),
      child: MyApp(),
    ),
  );
}
class ChatMessage {
  final String content;
  final bool isDoctor;
  final DateTime timestamp;

  ChatMessage({
    required this.content,
    required this.isDoctor,
    required this.timestamp,
  });
}
class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '步态监测系统',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: Colors.grey[100],
      ),
      home: MainNavigation(),
    );
  }
}

class MainNavigation extends StatefulWidget {
  @override
  _MainNavigationState createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;
  
  final List<Widget> _pages = [
    RealTimePage(),
    ChatPage(), // 新增聊天页面
    ActivityLogPage(),
    ConnectionStatusPage(),
    SettingsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('步态监测系统'),
        centerTitle: true,
        elevation: 0,
      ),
      body: _pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.blue[50],
        selectedItemColor: Colors.blue[800],
        unselectedItemColor: Colors.grey[600],
        selectedFontSize: 12,
        unselectedFontSize: 12,
        items: [
          BottomNavigationBarItem(
            icon: Icon(Icons.accessibility),
            label: '实时检测',
          ),
          BottomNavigationBarItem( // 新增聊天导航项
            icon: Icon(Icons.chat),
            label: '医患交流',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment),
            label: '活动日志',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.cloud),
            label: '连接状态',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: '设置',
          ),
        ],
      ),
      // floatingActionButton: _currentIndex == 3 // 连接状态页的索引变为3
      //     ? FloatingActionButton(
      //         onPressed: () => Provider.of<MqttState>(context, listen: false).connect(),
      //         tooltip: '连接',
      //         child: Icon(Icons.cloud),
      //       )
      //     : null,
    );
  }
}

class ChatPage extends StatefulWidget {
  @override
  _ChatPageState createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final mqttState = Provider.of<MqttState>(context);
    final chatMessages = mqttState.chatMessages;
    
    // 当有新消息时滚动到底部
    _scrollToBottom();

    return Scaffold(
      appBar: AppBar(
        title: Text('医患交流'),
        centerTitle: true,
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              itemCount: chatMessages.length,
              itemBuilder: (BuildContext context, int index) {
                final message = chatMessages[index];
                return _buildMessageBubble(message);
              },
            ),
          ),
          _buildInputArea(context),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage message) {
    final isDoctor = message.isDoctor;
    return Padding(
      padding: EdgeInsets.all(10.0),
      child: Row(
        mainAxisAlignment: isDoctor ? MainAxisAlignment.start : MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          if (isDoctor) ...[
            CircleAvatar(
              backgroundColor: Colors.blue,
              child: Text('医', style: TextStyle(color: Colors.white)),
            ),
            SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              decoration: BoxDecoration(
                color: isDoctor ? Colors.blue[50] : Colors.green[50],
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: isDoctor ? Radius.circular(0) : Radius.circular(18),
                  bottomRight: isDoctor ? Radius.circular(18) : Radius.circular(0),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.content,
                    style: TextStyle(fontSize: 16),
                  ),
                  SizedBox(height: 4),
                  Text(
                    DateFormat('HH:mm').format(message.timestamp),
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
          if (!isDoctor) ...[
            SizedBox(width: 8),
            CircleAvatar(
              backgroundColor: Colors.green,
              child: Text('我', style: TextStyle(color: Colors.white)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInputArea(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade300)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: _textController,
              decoration: InputDecoration(
                hintText: '输入消息...',
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 16),
              ),
              onSubmitted: _handleSubmit,
            ),
          ),
          IconButton(
            icon: Icon(Icons.send, color: Colors.blue),
            onPressed: () => _handleSubmit(_textController.text),
          ),
        ],
      ),
    );
  }

  void _handleSubmit(String text) {
    if (text.trim().isNotEmpty) {
      Provider.of<MqttState>(context, listen: false).sendChatMessage(text);
      _textController.clear();
    }
  }
}

class SettingsPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final mqttState = Provider.of<MqttState>(context);
    
    return Scaffold(
      appBar: AppBar(
        title: Text('设置'),
      ),
      body: ListView(
        padding: EdgeInsets.all(16),
        children: [
          // 登录模块
          _buildLoginSection(context),
          SizedBox(height: 20),
          
          // 连接按钮（仅登录后显示）
          if (mqttState.isLoggedIn) ...[
            // 连接状态显示
            _buildConnectionStatus(mqttState),
            SizedBox(height: 16),
            
            // 云连接按钮
            ElevatedButton.icon(
              onPressed: mqttState.isConnected ? mqttState.disconnect : mqttState.connect,
              icon: Icon(mqttState.isConnected ? Icons.cloud_off : Icons.cloud),
              label: Text(mqttState.isConnected ? '断开连接' : '连接设备'),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: 16),
                backgroundColor: mqttState.isConnected ? Colors.grey : Colors.blue,
              ),
            ),
            SizedBox(height: 20),
            
            // 震动开关
            SwitchListTile(
              title: Text('异常步态震动提醒'),
              subtitle: Text('检测到异常步态时手机震动'),
              value: mqttState.vibrationEnabled,
              onChanged: (value) => mqttState.setVibrationEnabled(value),
            ),
            
            // 震动测试按钮
            ListTile(
              title: Text('测试震动'),
              trailing: Icon(Icons.vibration),
              onTap: () async {
                final vibrationService = VibrationService();
                await vibrationService.vibrate();
              },
            ),
            
            // API设置入口
            ListTile(
              title: Text('API设置'),
              subtitle: Text('管理DeepSeek API密钥'),
              trailing: Icon(Icons.key),
              onTap: () => Navigator.push(
                context, 
                MaterialPageRoute(builder: (_) => ApiSettingsPage()),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 构建登录模块
  Widget _buildLoginSection(BuildContext context) {
    final mqttState = Provider.of<MqttState>(context);
    
    if (mqttState.isLoggedIn) {
      return Card(
        color: Colors.green[50],
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green),
              SizedBox(width: 10),
              Text('已登录', style: TextStyle(color: Colors.green)),
              Spacer(),
              TextButton(
                onPressed: () => mqttState.logout(),
                child: Text('退出登录'),
              ),
            ],
          ),
        ),
      );
    }
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('用户登录', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            SizedBox(height: 16),
            TextField(
              controller: mqttState.usernameController,
              decoration: InputDecoration(
                labelText: '用户名',
                prefixIcon: Icon(Icons.person),
                border: OutlineInputBorder(),
              ),
            ),
            SizedBox(height: 16),
            TextField(
              controller: mqttState.passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: '密码',
                prefixIcon: Icon(Icons.lock),
                border: OutlineInputBorder(),
              ),
            ),
            SizedBox(height: 16),
            if (mqttState.loginError != null)
              Text(
                mqttState.loginError!,
                style: TextStyle(color: Colors.red),
              ),
            SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => mqttState.login(),
                child: Text('登录'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 构建连接状态显示
  Widget _buildConnectionStatus(MqttState state) {
    Color statusColor;
    String statusText;
    
    if (state.connectionStatus.contains("成功") || state.connectionStatus.contains("已连接")) {
      statusColor = Colors.green;
      statusText = "已连接";
    } else if (state.connectionStatus.contains("错误") || state.connectionStatus.contains("失败")) {
      statusColor = Colors.red;
      statusText = "连接失败";
    } else {
      statusColor = Colors.orange;
      statusText = "未连接";
    }

    return Row(
      children: [
        Icon(Icons.cloud, color: statusColor),
        SizedBox(width: 10),
        Text("状态: $statusText", style: TextStyle(color: statusColor)),
      ],
    );
  }
}

class VibrationService {
  // 单例模式
  static final VibrationService _instance = VibrationService._internal();
  factory VibrationService() => _instance;
  VibrationService._internal();
  
  // 震动模式：短震动
  static const _shortVibrationPattern = [100, 50, 100, 50];
  
  // 震动模式：长震动（严重异常）
  static const _longVibrationPattern = [200, 100, 200, 100, 200];
  
  // 检查设备是否支持震动
  Future<bool> get hasVibrator async {
    if (await Vibration.hasVibrator() ?? false) {
      return true;
    }
    return false;
  }
  
  // 执行震动
  Future<void> vibrate({bool isSevere = false}) async {
    if (await hasVibrator) {
      if (isSevere) {
        await Vibration.vibrate(
          pattern: _longVibrationPattern,
          intensities: [128, 255, 128, 255, 128],
        );
      } else {
        await Vibration.vibrate(
          pattern: _shortVibrationPattern,
          intensities: [128, 255],
        );
      }
    }
  }
  
  Future<void> customVibrate(List<int> pattern, List<int> intensities) async {
    if (await hasVibrator) {
      await Vibration.vibrate(
        pattern: pattern,
        intensities: intensities,
      );
    }
  }
  
  // 取消震动
  Future<void> cancel() async {
    if (await hasVibrator) {
      await Vibration.cancel();
    }
  }
}

class MqttState with ChangeNotifier {
  String _lastValidGaitStatus = 'normal';
  bool _isLoggedIn = false;
  String? loginError;
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  
  // 登录状态
  bool get isLoggedIn => _isLoggedIn;
  
  // 原有属性
  late MqttServerClient _client;
  String _connectionStatus = "未连接";
  String _subscriptionStatus = "未订阅";
  String _errorLog = "";
  String _receivedJson = "等待数据...";
  final VibrationService _vibrationService = VibrationService();
  bool _vibrationEnabled = true;
  bool get vibrationEnabled => _vibrationEnabled;
  GaitData? _gaitData;
  bool _hasData = false;
  final SharedPreferences prefs;
  List<GaitActivity> activities = [];
  bool _isConnected = false;
  Timer? _requestTimer;

  // 原有getter方法
  String get connectionStatus => _connectionStatus;
  String get subscriptionStatus => _subscriptionStatus;
  String get errorLog => _errorLog;
  String get receivedJson => _receivedJson;
  GaitData? get gaitData => _gaitData;
  bool get hasData => _hasData;
  bool get isConnected => _isConnected;

  // 华为云MQTT参数
  final String server = "656a897f4a.st1.iotda-device.cn-north-4.myhuaweicloud.com";
  final int port = 8883;
  final String clientId = "6867d59c32771f177b48c74d_appdemo_0_0_2025070919";
  final String username = "6867d59c32771f177b48c74d_appdemo";
  final String password = "81692568fa3d8f1d5e0cb7e357d5c757c0b1878e5c7a8e3501751b9e64e4f2f8";
  late final String requestId;
  late final String responseTopic;
  late final String getTopic;

  MqttState(this.prefs) {
    requestId = DateTime.now().millisecondsSinceEpoch.toString();
    responseTopic = r'$oc/devices/6867d59c32771f177b48c74d_appdemo/sys/messages/down';
    getTopic = r'$oc/devices/6867d59c32771f177b48c74d_appdemo/sys/shadow/get/request_id=' + requestId;
    _loadActivities();
    _vibrationEnabled = prefs.getBool('vibration_enabled') ?? true;
    _isLoggedIn = prefs.getBool('is_logged_in') ?? false; // 加载登录状态
  }
  
  // 新增登录方法
  Future<void> login() async {
    final inputUsername = usernameController.text.trim();
    final inputPassword = passwordController.text.trim();
    
    if (inputUsername.isEmpty || inputPassword.isEmpty) {
      loginError = "用户名和密码不能为空";
      notifyListeners();
      return;
    }
    
    if (inputUsername == "123" && inputPassword == "123") {
      _isLoggedIn = true;
      loginError = null;
      await prefs.setBool('is_logged_in', true);
      notifyListeners();
    } else {
      loginError = "用户名或密码错误";
      notifyListeners();
    }
  }
  
  // 新增登出方法
  Future<void> logout() async {
    _isLoggedIn = false;
    usernameController.clear();
    passwordController.clear();
    loginError = null;
    await prefs.setBool('is_logged_in', false);
    
    // 登出时断开连接
    if (isConnected) {
      disconnect();
    }
    
    notifyListeners();
  }
  
  // 步态状态规范化
  String _normalizeGaitStatus(String status) {
    final normalized = status.toLowerCase().trim();
  
  if (normalized.contains('down')) return 'footdown';
  if (normalized.contains('circle')) return 'footcircle';
  if (normalized.contains('still')) return 'still'; // 新增静止状态
  return 'normal';
}
  
  Future<void> setVibrationEnabled(bool enabled) async {
    _vibrationEnabled = enabled;
    await prefs.setBool('vibration_enabled', enabled);
    notifyListeners();
  }

  Future<void> _loadActivities() async {
    final jsonList = prefs.getStringList('activities') ?? [];
    activities = jsonList.map((json) => GaitActivity.fromJson(jsonDecode(json))).toList();
    notifyListeners();
  }

  Future<void> _saveActivities() async {
    final jsonList = activities.map((activity) => jsonEncode(activity.toJson())).toList();
    await prefs.setStringList('activities', jsonList);
  }

  void _addActivity(GaitData data) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    // 查找今天的活动记录
    var todayActivity = activities.firstWhere(
      (activity) => activity.date.isAtSameMomentAs(today),
      orElse: () => GaitActivity(date: today),
    );
    
    // 如果不存在，则添加新记录
    if (!activities.contains(todayActivity)) {
      activities.add(todayActivity);
    }
    
    // 更新活动记录
    todayActivity.addDataPoint(data);
    
    // 保存到本地
    _saveActivities();
    notifyListeners();
  }

  Future<void> connect() async {
    try {
      // 创建客户端
      _client = MqttServerClient(server, clientId);
      _client.port = port;
      _client.logging(on: true);
      _client.keepAlivePeriod = 30;
      _client.onConnected = _onConnected;
      _client.onDisconnected = _onDisconnected;
      _client.onSubscribed = _onSubscribed;

      // 设置连接参数
      final connMessage = MqttConnectMessage()
          .authenticateAs(username, password)
          .withClientIdentifier(clientId)
          .startClean();

      _client.connectionMessage = connMessage;

      // 设置TLS加密
      SecurityContext context = SecurityContext.defaultContext;
      _client.secure = true;
      _client.securityContext = context;

      _connectionStatus = "连接中...";
      _errorLog += "[${DateTime.now()}] 开始连接服务器\n";
      notifyListeners();

      // 尝试连接
      await _client.connect();
    } catch (e) {
      _handleError("连接失败: $e");
    }
  }

  void _onConnected() {
    _connectionStatus = "已连接";
    _isConnected = true;
    _errorLog += "[${DateTime.now()}] 连接成功!\n";
    _client.updates?.listen((List<MqttReceivedMessage<MqttMessage>> messages) {
      final MqttPublishMessage message = messages[0].payload as MqttPublishMessage;
      final payload = MqttPublishPayload.bytesToStringAsString(message.payload.message);
      handleMessage(payload);
    });
    _subscribeToTopic();
    notifyListeners();
  }

  void _onDisconnected() {
    _connectionStatus = "连接断开";
    _isConnected = false;
    _errorLog += "[${DateTime.now()}] 连接断开\n";
    _stopRequestTimer();
    notifyListeners();
  }

  void _onSubscribed(String topic) {
    _subscriptionStatus = "已订阅: $topic";
    _errorLog += "[${DateTime.now()}] 订阅成功: $topic\n";
    
    // 如果订阅的是responseTopic，则开始定时请求数据
    if (topic == responseTopic) {
      //_startRequestTimer();
    }
    
    notifyListeners();
  }

  void _subscribeToTopic() {
    try {
      // 订阅responseTopic用于接收数据
      _client.subscribe(responseTopic, MqttQos.atLeastOnce);
      _subscriptionStatus = "订阅中...";
      _errorLog += "[${DateTime.now()}] 尝试订阅: $responseTopic\n";
      notifyListeners();
    } catch (e) {
      _handleError("订阅失败: $e");
    }
  }
  
  void _startRequestTimer() {
    _stopRequestTimer();
    _requestTimer = Timer.periodic(Duration(seconds: 1), (timer) {
      _requestShadowData();
    });
  }
  
  void _stopRequestTimer() {
    if (_requestTimer != null) {
      _requestTimer!.cancel();
      _requestTimer = null;
    }
  }
  
  void _requestShadowData() {
    try {
      // 向getTopic发送空消息请求影子数据
      final builder = MqttClientPayloadBuilder();
      builder.addString(''); // 空消息体
      
      _client.publishMessage(getTopic, MqttQos.atLeastOnce, builder.payload!);
      _errorLog += "[${DateTime.now()}] 已发送影子数据请求\n";
      notifyListeners();
    } catch (e) {
      _handleError("发送影子请求失败: $e");
    }
  }

  void disconnect() {
    _client.disconnect();
    _connectionStatus = "已断开";
    _isConnected = false;
    _stopRequestTimer();
    notifyListeners();
  }

  void _handleError(String message) {
    _errorLog += "[${DateTime.now()}] ERROR: $message\n";
    _connectionStatus = "连接错误";
    _isConnected = false;
    _stopRequestTimer();
    notifyListeners();
  }
  List<ChatMessage> _chatMessages = [];
  String _chatReportTopic = r'$oc/devices/6867d59c32771f177b48c74d_appdemo/sys/properties/report';

  List<ChatMessage> get chatMessages => _chatMessages;

  // 处理接收到的消息
void handleMessage(String payload) {
    try {
      _receivedJson = _formatJson(payload);
      _errorLog += "[${DateTime.now()}] 收到消息\n";
      
      final jsonMap = json.decode(payload);

      if (jsonMap.containsKey('name') && jsonMap['name'] == 'gait_advice') {
  if (jsonMap.containsKey('content') && jsonMap['content'] is String) {
    final contentString = jsonMap['content'] as String;
    _errorLog += "[${DateTime.now()}] 收到医生消息: $contentString\n"; // 记录原始内容
    
    try {
      // 修复JSON格式并解析
      final fixedContent = contentString.replaceAll("'", '"');
      final contentMap = json.decode(fixedContent) as Map<String, dynamic>;
      
      if (contentMap.containsKey('suggest')) {
        final base64Message = contentMap['suggest'] as String;
        _errorLog += "[${DateTime.now()}] Base64消息: $base64Message\n";
        
        // 解码Base64
        final decodedMessage = utf8.decode(base64Decode(base64Message));
        _errorLog += "[${DateTime.now()}] 解码消息: $decodedMessage\n";
        
        _chatMessages.add(ChatMessage(
          content: decodedMessage,
          isDoctor: true,
          timestamp: DateTime.now(),
        ));
        notifyListeners();
      } else {
        _errorLog += "[${DateTime.now()}] 消息缺少suggest字段\n";
      }
    } catch (e) {
      _errorLog += "[${DateTime.now()}] 解析消息失败: $e\n";
    }
  } else {
    _errorLog += "[${DateTime.now()}] 无效的content字段\n";
  }
}
      
      // 检查是否是 gait_metrics 消息
       else if (jsonMap.containsKey('name') && jsonMap['name'] == 'gait_metrics') {
        // 1. 检查 content 字段是否存在
        if (jsonMap.containsKey('content') && jsonMap['content'] is String) {
          final contentString = jsonMap['content'] as String;
          
          // 2. 修复 JSON 格式：将单引号替换为双引号
          final fixedContent = contentString.replaceAll("'", '"');
          
          try {
            if (jsonMap.containsKey('suggest')) {
        final message = jsonMap['suggest'] as String;
        String decodedMessage = message;
        
        try {
          // 尝试解码Base64消息
          decodedMessage = utf8.decode(base64Decode(message));
        } catch (e) {
          // 解码失败，可能是非Base64格式的消息
          _errorLog += "[${DateTime.now()}] 医生消息解码失败: $e\n";
        }
        
        _chatMessages.add(ChatMessage(
          content: decodedMessage,
          isDoctor: true,
          timestamp: DateTime.now(),
        ));
        _errorLog += "[${DateTime.now()}] 收到医生建议: $decodedMessage\n";
        notifyListeners();
      }
            // 3. 解析 content 字符串为实际的内容对象
            final contentMap = json.decode(fixedContent) as Map<String, dynamic>;
            
            // 4. 提取步态状态
            final gaitStatus = _normalizeGaitStatus(contentMap['gait_status']?.toString() ?? 'normal');
            
            // 更新最后有效的步态状态
            _lastValidGaitStatus = gaitStatus;
            
            // 5. 创建步态数据对象（只包含步态状态，其他传感器数据设为默认值）
            _gaitData = GaitData(
              leftAccel: TripleDouble(x: 0, y: 0, z: 0),
              rightAccel: TripleDouble(x: 0, y: 0, z: 0),
              leftGyro: TripleDouble(x: 0, y: 0, z: 0),
              rightGyro: TripleDouble(x: 0, y: 0, z: 0),
              leftPressure: TripleDouble(x: 0, y: 0, z: 0),
              rightPressure: TripleDouble(x: 0, y: 0, z: 0),
              leftAngle: TripleDouble(x: 0, y: 0, z: 0),
              rightAngle: TripleDouble(x: 0, y: 0, z: 0),
              gaitStatus: gaitStatus,
            );
            
            if (_vibrationEnabled && gaitStatus != 'normal' && gaitStatus != 'still') {
              _triggerVibration(gaitStatus);
            }
    
            // 7. 添加到活动日志（排除静止状态）
            if (gaitStatus != 'still') {
              _addActivity(_gaitData!);
            }
    
            _hasData = true;
            _errorLog += "[${DateTime.now()}] 数据解析成功\n";
          } catch (e) {
            _errorLog += "[${DateTime.now()}] Content 解析失败: $e\n";
          }
        } else {
          _errorLog += "[${DateTime.now()}] 缺少 content 字段或类型不正确\n";
        }
      } else {
        _errorLog += "[${DateTime.now()}] 未识别的消息格式\n";
      }
      
      notifyListeners();
    } catch (e, stackTrace) {
      _errorLog += "[${DateTime.now()}] JSON解析失败: $e\n堆栈跟踪: $stackTrace\n";
      _handleError("JSON解析失败: $e");
    }
    }

    

  String get lastValidGaitStatus => _lastValidGaitStatus;

  // 解析传感器值
  double _parseSensorValue(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    if (value == "None") return 0.0;
    return double.tryParse(value.toString()) ?? 0.0;
  }

  void _triggerVibration(String gaitStatus) async {
    try {
      // 拖步 - 短震动
      if (gaitStatus == 'footdown') {
        await _vibrationService.vibrate();
      } 
      // 画圈步 - 长震动（更严重）
      else if (gaitStatus == 'footcircle') {
        await _vibrationService.vibrate(isSevere: true);
      }
    } catch (e) {
      _errorLog += "[${DateTime.now()}] 震动失败: $e\n";
    }
  }
  
  String _formatJson(String jsonStr) {
    try {
      final parsed = json.decode(jsonStr);
      return JsonEncoder.withIndent('  ').convert(parsed);
    } catch (e) {
      return "无效JSON: $jsonStr";
    }
  }

  void sendChatMessage(String message) {
    if (!_isConnected) {
      _errorLog += "[${DateTime.now()}] 未连接，无法发送消息\n";
      notifyListeners();
      return;
    }

    try {
      // 添加到本地聊天记录
      _chatMessages.add(ChatMessage(
        content: message,
        isDoctor: false,
        timestamp: DateTime.now(),
      ));
      notifyListeners();

      // 将消息内容转换为Base64编码
      final base64Message = base64Encode(utf8.encode(message));
      
      // 构建符合要求的JSON数据
      final data = {
        "services": [
          {
            "service_id": "sensor", // 服务ID
            "properties": {
              "chat": base64Message // Base64编码后的聊天消息
            },
            "event_time": DateTime.now().toUtc().toIso8601String() // UTC时间
          }
        ]
      };

      final builder = MqttClientPayloadBuilder();
      builder.addString(jsonEncode(data));
      
      // 发送到华为云
      _client.publishMessage(_chatReportTopic, MqttQos.atLeastOnce, builder.payload!);
      _errorLog += "[${DateTime.now()}] 已发送聊天消息(Base64编码): $base64Message\n";
      notifyListeners();
    } catch (e) {
      _handleError("发送聊天消息失败: $e");
    }
  }
}

class AIService {
  static Future<String> get _apiKey async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('deepseek_api_key') ?? '';
  }

  // 获取AI生成的康复建议
  static Future<String> getRehabilitationAdvice(
      List<GaitActivity> activities, bool isWeekly) async {
    try {
       final apiKey = await _apiKey;
      if (apiKey.isEmpty) {
        throw Exception('请先在设置中添加API密钥');
      }

      final response = await http.post(
        Uri.parse('https://api.deepseek.com/v1/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $apiKey',
        },
        body: json.encode({
          "model": "deepseek-chat",
          "messages": [
            {
              "role": "system",
              "content": "你是一位专业的康复治疗师，请根据提供的步态数据生成专业、易懂的康复建议报告"
            },
            {
              "role": "user",
              "content": _buildPrompt(activities, isWeekly)
            }
          ],
          "temperature": 0.7,
          "max_tokens": 1000
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['choices'][0]['message']['content'];
      } else {
        throw Exception('API请求失败: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('网络连接错误');
    } catch (e) {
      throw Exception('请求出错: $e');
    }
  }

  // 构建提示词
  static String _buildPrompt(List<GaitActivity> activities, bool isWeekly) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    final relevantActivities = isWeekly
        ? activities.where((a) => a.date.isAfter(today.subtract(Duration(days: 7)))).toList()
        : activities.where((a) => a.date == today).toList();

    if (relevantActivities.isEmpty) {
      return "无${isWeekly ? '本周' : '今日'}活动数据";
    }

    final stats = relevantActivities.map((activity) {
      return '''
日期: ${DateFormat('yyyy-MM-dd').format(activity.date)}
- 正常步态: ${activity.normalCount}次
- 拖步: ${activity.footDownCount}次
- 画圈步: ${activity.footCircleCount}次
- 活动时长: ${activity.activityDuration}''';
    }).join('\n\n');

    return '''
请根据以下${isWeekly ? '周' : '日'}步态数据生成康复建议报告：
$stats

报告要求：
1. 使用中文输出
2. 包含${isWeekly ? '过去一周' : '今日'}的步态分析总结
3. 提供3-5条具体可行的康复训练建议
4. 指出需要特别关注的异常步态模式
5. 给出未来${isWeekly ? '一周' : '一天'}的康复目标''';
  }
}

// 步态数据模型
class GaitData {
  final TripleDouble leftAccel;     // 改为 Double 类型
  final TripleDouble rightAccel;
  final TripleDouble leftGyro;
  final TripleDouble rightGyro;
  final TripleDouble leftPressure;
  final TripleDouble rightPressure;
  final TripleDouble leftAngle;
  final TripleDouble rightAngle;
  final DateTime timestamp;
  final String gaitStatus;

  GaitData({
    required this.leftAccel,
    required this.rightAccel,
    required this.leftGyro,
    required this.rightGyro,
    required this.leftPressure,
    required this.rightPressure,
    required this.leftAngle,
    required this.rightAngle,
    required this.gaitStatus,
  }): timestamp = DateTime.now(); 
}

// 三元浮点数模型
class TripleDouble {
  final double x;
  final double y;
  final double z;

  TripleDouble({required this.x, required this.y, required this.z});
}

// 步态活动日志
class GaitActivity {
  final DateTime date; // 日期
  List<GaitData> dataPoints = []; // 数据点
  
  // 统计信息
  int normalCount = 0;
  int footDownCount = 0;
  int footCircleCount = 0;
  DateTime? firstActivity;
  DateTime? lastActivity;
  
  GaitActivity({required this.date});
  
  int get _totalSeconds {
    if (firstActivity == null || lastActivity == null) {
      return 0;
    }
    return lastActivity!.difference(firstActivity!).inSeconds;
  }
  
  // 活动时长（格式化字符串）
  String get activityDuration {
    final seconds = _totalSeconds;
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainingSeconds = seconds % 60;
    
    if (hours > 0) {
      return '${hours}小时${minutes}分${remainingSeconds}秒';
    } else if (minutes > 0) {
      return '${minutes}分${remainingSeconds}秒';
    } else {
      return '${remainingSeconds}秒';
    }
  }
  
  void addDataPoint(GaitData data) {
    if (data.gaitStatus == 'still') return;
    dataPoints.add(data);
    
    // 使用规范化后的状态
    final status = data.gaitStatus.toLowerCase();
    
    // 更新统计信息
    if (status == 'normal') {
      normalCount++;
    } else if (status == 'footdown') {
      footDownCount++;
    } else if (status == 'footcircle') {
      footCircleCount++;
    }
    
    // 更新活动时间范围
    if (firstActivity == null || data.timestamp.isBefore(firstActivity!)) {
      firstActivity = data.timestamp;
    }
    if (lastActivity == null || data.timestamp.isAfter(lastActivity!)) {
      lastActivity = data.timestamp;
    }
  }
  
  // 康复建议
  String get rehabilitationAdvice {
    final total = normalCount + footDownCount + footCircleCount;
    if (total == 0) return "今日无活动数据";
    
    final normalPercent = (normalCount / total * 100).round();
    final footDownPercent = (footDownCount / total * 100).round();
    final footCirclePercent = (footCircleCount / total * 100).round();
    
    if (normalPercent > 90) {
      return "您的步态非常健康！继续保持当前的活动水平。";
    } else if (normalPercent > 70) {
      return "步态表现良好，但需注意以下方面：\n"
          "- 拖步出现频率: $footDownPercent%\n"
          "- 画圈步出现频率: $footCirclePercent%\n"
          "建议进行针对性的康复训练，每天15分钟。";
    } else {
      return "您的步态需要特别关注：\n"
          "- 拖步出现频率: $footDownPercent%\n"
          "- 画圈步出现频率: $footCirclePercent%\n"
          "强烈建议：\n"
          "1. 每天进行30分钟康复训练\n"
          "2. 咨询专业康复医师\n"
          "3. 使用辅助设备减少步态异常的影响";
    }
  }
  
  Map<String, dynamic> toJson() {
    return {
      'date': date.toIso8601String(),
      'dataPoints': dataPoints.length,
      'normalCount': normalCount,
      'footDownCount': footDownCount,
      'footCircleCount': footCircleCount,
      'firstActivity': firstActivity?.toIso8601String(),
      'lastActivity': lastActivity?.toIso8601String(),
    };
  }
  
  factory GaitActivity.fromJson(Map<String, dynamic> json) {
    final activity = GaitActivity(date: DateTime.parse(json['date']));
    activity.normalCount = json['normalCount'] ?? 0;
    activity.footDownCount = json['footDownCount'] ?? 0;
    activity.footCircleCount = json['footCircleCount'] ?? 0;
    activity.firstActivity = json['firstActivity'] != null 
        ? DateTime.parse(json['firstActivity']) 
        : null;
    activity.lastActivity = json['lastActivity'] != null 
        ? DateTime.parse(json['lastActivity']) 
        : null;
    return activity;
  }
}

// 实时检测页面
class RealTimePage extends StatelessWidget {
  final Map<String, String> gaitDescriptions = {
    'normal': '正常步态',
    'footdown': '拖步',
    'footcircle': '画圈步',
    'still': '静止', // 新增静止状态
  };
  
  Widget _buildGaitImage(String gaitStatus) {
    // 直接根据步态状态选择图片
    String imagePath;
  switch (gaitStatus) {
    case 'normal': imagePath = 'assets/images/normal_gait.png'; break;
    case 'footdown': imagePath = 'assets/images/foot_down.png'; break;
    case 'footcircle': imagePath = 'assets/images/foot_circle.png'; break;
    case 'still': 
      // 使用默认图片或占位符
      return Icon(Icons.accessibility_new, size: 100, color: Colors.grey);
    default: imagePath = 'assets/images/normal_gait.png';
  }

    return Image.asset(
      imagePath,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        debugPrint("图片加载失败: $error");
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error, color: Colors.red, size: 40),
            const SizedBox(height: 8),
            Text('加载图片失败: ${gaitDescriptions[gaitStatus] ?? '未知步态'}',
                style: const TextStyle(fontSize: 12, color: Colors.red)),
          ],
        );
      },
    );
  }

  Color _getGaitColor(String gaitStatus) {
    switch (gaitStatus) {
      case 'normal': return Colors.green;
      case 'footdown': return Colors.orange;
      case 'footcircle': return Colors.red;
      case 'still': return Colors.grey; // 静止状态使用灰色
      default: return Colors.blue;
    }
  }
  
  Widget _buildCorrectionGuide(String gaitStatus) {
    // 步态纠正指导内容
    final Map<String, Map<String, dynamic>> gaitCorrections = {
      'normal': {
        'title': '步态正常',
        'advice': '恭喜！您的步态处于健康状态。继续保持良好的行走姿势和锻炼习惯。',
        'color': Colors.green,
      },
      'footdown': {
        'title': '拖步纠正指导',
        'advice': '1. 踝关节背屈训练：坐姿，缓慢抬起脚背，保持3秒后放松，重复10次\n'
            '2. 跨越障碍练习：使用低矮障碍物（如书本），练习抬脚跨越\n'
            '3. 站立提踵：扶墙站立，缓慢提起脚跟，感受小腿肌肉收缩\n'
            '4. 行走时注意主动抬脚，避免脚尖拖地',
        'color': Colors.orange,
      },
      'footcircle': {
        'title': '画圈步纠正指导',
        'advice': '1. 直线行走练习：沿地板直线行走，注意保持双脚平行\n'
            '2. 髋关节外展训练：侧卧，缓慢抬起上侧腿部，感受臀部肌肉收缩\n'
            '3. 屈髋练习：站立位，交替抬高膝盖至90度\n'
            '4. 步态训练：行走时注意缩小步幅，保持膝盖微屈\n'
            '5. 加强核心肌群训练，如平板支撑',
        'color': Colors.red,
      },
      'still': {  // 新增静止状态指导
        'title': '静止状态',
        'advice': '检测到您当前处于静止状态。建议：\n'
            '• 如需开始行走，请先进行热身活动\n'
            '• 长时间静止后，起身时请扶稳支撑物\n'
            '• 每小时应起身活动5-10分钟',
        'color': Colors.grey,
      },
    };

    final correction = gaitCorrections[gaitStatus] ?? gaitCorrections['normal']!;

    return Container(
      padding: EdgeInsets.all(16),
      margin: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.medical_services, color: correction['color'] as Color),
              SizedBox(width: 10),
              Text(
                correction['title'] as String,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: correction['color'] as Color,
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          Text(
            correction['advice'] as String,
            style: TextStyle(fontSize: 16, height: 1.5),
          ),
          if (gaitStatus != 'normal')
            Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                '提示：每天坚持练习20分钟，2-4周可见改善',
                style: TextStyle(
                  fontSize: 14,
                  fontStyle: FontStyle.italic,
                  color: Colors.grey[600],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mqttState = Provider.of<MqttState>(context);
    final gaitData = mqttState.gaitData;
    final gaitStatus = gaitData?.gaitStatus ?? mqttState.lastValidGaitStatus;

    return SingleChildScrollView(
      child: Column(
        children: [
          // 步态类型展示
          Container(
            padding: EdgeInsets.all(20),
            margin: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 4))
              ],
            ),
            child: Column(
              children: [
                Text(
                  '当前步态',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 16),
                Container(
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _getGaitColor(gaitStatus),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    gaitDescriptions[gaitStatus] ?? '未知步态',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
                SizedBox(height: 20),
                // 模拟图片展示
                Container(
                  height: 200,
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: _buildGaitImage(gaitStatus),
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  '步态示意图',
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
              ],
            ),
          ),
          
          // 数据更新时间
          if (gaitData != null)
            Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                '更新时间: ${DateFormat('HH:mm:ss').format(gaitData.timestamp)}',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          
          // 震动提醒指示器
          if (gaitStatus != 'normal' && gaitStatus != 'still' && mqttState.vibrationEnabled)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.vibration, color: Colors.orange),
                  SizedBox(width: 8),
                  Text(
                    '震动提醒已触发',
                    style: TextStyle(color: Colors.orange),
                  ),
                ],
              ),
            ),
          _buildCorrectionGuide(gaitStatus),
        ],
      ),
    );
  }
}

// 活动日志页面
class ActivityLogPage extends StatefulWidget {
  @override
  _ActivityLogPageState createState() => _ActivityLogPageState();
}

class _ActivityLogPageState extends State<ActivityLogPage> {
  String? _dailySummary;
  String? _weeklySummary;
  String _currentSummary = '请点击按钮生成总结';
  bool _isLoading = false;
  String? _error;
  DateTime? _lastRequestTime;

  // 获取AI生成的总结
  Future<void> _fetchSummary(bool isWeekly) async {
    // 节流控制：10秒内不能重复请求
    final now = DateTime.now();
    if (_lastRequestTime != null && 
        now.difference(_lastRequestTime!) < Duration(seconds: 10)) {
      setState(() {
        _error = '操作过于频繁，请稍后再试';
      });
      return;
    }
    
    setState(() {
      _isLoading = true;
      _error = null;
      _lastRequestTime = now;
    });

    try {
      final mqttState = Provider.of<MqttState>(context, listen: false);
      
      // 检查是否有数据
      if (mqttState.activities.isEmpty) {
        throw Exception('没有可用的活动数据');
      }
      
      final summary = await AIService.getRehabilitationAdvice(
          mqttState.activities, isWeekly);

      setState(() {
        if (isWeekly) {
          _weeklySummary = summary;
        } else {
          _dailySummary = summary;
        }
        _currentSummary = summary;
      });
    } catch (e) {
      setState(() {
        _error = '获取总结失败: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

@override
Widget build(BuildContext context) {
  final mqttState = Provider.of<MqttState>(context);
  final activities = mqttState.activities;
  
  if (activities.isEmpty) {
    return Center(
      child: Text('暂无活动数据', style: TextStyle(fontSize: 18)),
    );
  }
  
  // 获取最近7天的活动（从今天往前推7天）
  final now = DateTime.now();
  final sevenDaysAgo = now.subtract(Duration(days: 6)); // 包括今天共7天
  final recentActivities = activities.where((activity) {
    return activity.date.isAfter(sevenDaysAgo.subtract(Duration(days: 1))) && 
           activity.date.isBefore(now.add(Duration(days: 1)));
  }).toList();
  
  // 按日期排序（从早到晚）
  recentActivities.sort((a, b) => a.date.compareTo(b.date));
  
  return SingleChildScrollView(
    padding: EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 综合统计摘要（使用最近7天数据）
        _buildStatsSummary(recentActivities),
        SizedBox(height: 16),
        
        // 步态分布饼图（使用最近7天数据）
        _buildGaitDistributionPieChart(recentActivities),
        SizedBox(height: 16),
        
        // 健康评分卡（使用最近7天数据）
        _buildHealthScoreCard(recentActivities),
        SizedBox(height: 16),
        
        // 活动时长热力图（使用最近7天数据）
        _buildActivityHeatmap(recentActivities),
        SizedBox(height: 16),
        
        // 异常步态发生率趋势图（使用最近7天数据）
        _buildAbnormalGaitChart(recentActivities),
        SizedBox(height: 16),
        
        // 活动时段分布雷达图（使用最近7天数据）
        _buildActivityTimeRadarChart(recentActivities),
        SizedBox(height: 16),
        
        // AI总结部分
        _buildSummarySection(),
      ],
    ),
  );
}

  // 构建总结模块
  Widget _buildSummarySection() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'AI康复分析报告',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16),
            
            // 按钮区域
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                ElevatedButton(
                  onPressed: () => _fetchSummary(false),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[700],
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.calendar_today, color: Colors.white),
                      SizedBox(width: 8),
                      Text('每日总结', style: TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: () => _fetchSummary(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[700],
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.calendar_view_week, color: Colors.white),
                      SizedBox(width: 8),
                      Text('每周总结', style: TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 20),
            
            // 加载状态
            if (_isLoading)
              Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 10),
                    Text('AI分析中...', style: TextStyle(color: Colors.grey)),
                  ],
                ),
              ),
            
            // 错误信息
            if (_error != null)
              Container(
                padding: EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _error!,
                  style: TextStyle(color: Colors.red[800]),
                  textAlign: TextAlign.center,
                ),
              ),
            
            // 总结内容
            if (!_isLoading && _error == null)
              Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _currentSummary,
                  style: TextStyle(fontSize: 16, height: 1.6),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // 构建活动时间段
  Widget _buildActivityPeriods(List<GaitActivity> activities) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '活动时间段',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16),
            ...activities.reversed.map((activity) {
              final dateStr = DateFormat('MM/dd').format(activity.date);
              final duration = activity.activityDuration;
              
              return Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Text(dateStr, style: TextStyle(fontWeight: FontWeight.bold)),
                    SizedBox(width: 20),
                    Expanded(
                      child: Text('活动时长', style: TextStyle(color: Colors.blue)),
                    ),
                    Text(duration, style: TextStyle(color: Colors.green)),
                  ],
                ),
              );
            }).toList(),
          ],
        ),
      ),
    );
  }

// 构建异常步态折线图
// 修改异常步态折线图，确保只统计最近7天
Widget _buildAbnormalGaitChart(List<GaitActivity> activities) {
  // 确保活动列表按日期排序
  activities.sort((a, b) => a.date.compareTo(b.date));
  
  // 准备拖步数据点
  final footDownSpots = activities.asMap().entries.map((entry) {
    final index = entry.key;
    final activity = entry.value;
    final total = activity.normalCount + activity.footDownCount + activity.footCircleCount;
    final percent = total > 0 ? (activity.footDownCount / total * 100) : 0;
    return FlSpot(index.toDouble(), percent.toDouble());
  }).toList();

  // 准备画圈步数据点
  final footCircleSpots = activities.asMap().entries.map((entry) {
    final index = entry.key;
    final activity = entry.value;
    final total = activity.normalCount + activity.footDownCount + activity.footCircleCount;
    final percent = total > 0 ? (activity.footCircleCount / total * 100) : 0;
    return FlSpot(index.toDouble(), percent.toDouble());
  }).toList();

  // 计算Y轴最大值（加10%缓冲）
  double maxYValue = 0;
  for (var spot in [...footDownSpots, ...footCircleSpots]) {
    if (spot.y > maxYValue) maxYValue = spot.y;
  }
  final maxY = maxYValue * 1.1;

  // 创建两条折线
  final footDownLine = LineChartBarData(
    spots: footDownSpots,
    isCurved: true,
    color: Colors.orange,
    barWidth: 4,
    isStrokeCapRound: true,
    belowBarData: BarAreaData(show: false),
    dotData: FlDotData(show: true),
    preventCurveOverShooting: true,
    preventCurveOvershootingThreshold: 0.5,
  );

  final footCircleLine = LineChartBarData(
    spots: footCircleSpots,
    isCurved: true,
    color: Colors.red,
    barWidth: 4,
    isStrokeCapRound: true,
    belowBarData: BarAreaData(show: false),
    dotData: FlDotData(show: true),
    preventCurveOverShooting: true,
    preventCurveOvershootingThreshold: 0.5,
  );

  return Card(
    elevation: 4,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '最近7天异常步态发生率趋势',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 16),
          Container(
            height: 200,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(show: true),
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        if (value.toInt() < activities.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(
                              DateFormat('d').format(activities[value.toInt()].date),
                              style: TextStyle(fontSize: 12),
                            ),
                          );
                        }
                        return Text('');
                      },
                      reservedSize: 30,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: maxY > 20 ? 20 : 5,
                      reservedSize: 40,
                      getTitlesWidget: (value, meta) {
                        return Text('${value.toInt()}%');
                      },
                    ),
                  ),
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: true),
                lineBarsData: [footDownLine, footCircleLine],
                minX: 0,
                maxX: (activities.length - 1).toDouble(),
                minY: 0,
                maxY: maxY,
                clipData: FlClipData.all(),
              ),
            ),
          ),
          SizedBox(height: 10),
          Center(
            child: Text(
              '${DateFormat('yyyy年M月').format(activities.first.date)}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.grey[700],
              ),
            ),
          ),
          SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildLegendItem(Colors.orange, '拖步'),
              _buildLegendItem(Colors.red, '画圈步'),
            ],
          ),
        ],
      ),
    ),
  );
}



// 修改健康评分卡，确保只统计最近7天
Widget _buildHealthScoreCard(List<GaitActivity> activities) {
  if (activities.isEmpty) {
    return const SizedBox.shrink();
  }
  
  // 计算每日健康评分 (0-100)
  final scores = activities.map((activity) {
    final total = activity.normalCount + activity.footDownCount + activity.footCircleCount;
    if (total == 0) return 0.0;
    return (activity.normalCount / total * 100);
  }).toList();
  
  // 计算平均分
  final averageScore = scores.reduce((a, b) => a + b) / scores.length;
  
  return Card(
    elevation: 4,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '最近7天步态健康评分',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              // 平均分展示
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _getScoreColor(averageScore),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        averageScore.toStringAsFixed(0),
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const Text(
                        '平均分',
                        style: TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // 每日评分趋势
              Expanded(
                child: Container(
                  height: 80,
                  child: BarChart(
                    BarChartData(
                      barGroups: scores.asMap().entries.map((entry) {
                        final index = entry.key;
                        final score = entry.value;
                        return BarChartGroupData(
                          x: index,
                          barRods: [
                            BarChartRodData(
                              toY: score,
                              color: _getScoreColor(score),
                              width: 12,
                            ),
                          ],
                        );
                      }).toList(),
                      titlesData: FlTitlesData(
                        bottomTitles: AxisTitles(
                          axisNameWidget: const Text(''),
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, meta) {
                              if (value.toInt() < activities.length) {
                                return Padding(
                                  padding: const EdgeInsets.only(top: 4.0),
                                  child: Text(
                                    DateFormat('d').format(activities[value.toInt()].date),
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                );
                              }
                              return const Text('');
                            },
                            reservedSize: 20,
                          ),
                        ),
                        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      ),
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      alignment: BarChartAlignment.spaceBetween,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            '评分说明:',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const Text('90-100: 优秀 | 70-89: 良好 | 50-69: 一般 | 0-49: 需关注',
            style: TextStyle(fontSize: 12, color: Colors.grey)),
        ],
      ),
    ),
  );
}

Color _getScoreColor(double score) {
  if (score >= 90) return Colors.green;
  if (score >= 70) return Colors.lightGreen;
  if (score >= 50) return Colors.orange;
  return Colors.red;
}

// 活动时段分布雷达图
Widget _buildActivityTimeRadarChart(List<GaitActivity> activities) {
  // 初始化24小时数据桶
  final hourlyActivity = List<double>.filled(24, 0);
  
  // 填充数据
  for (var activity in activities) {
    for (var dataPoint in activity.dataPoints) {
      final hour = dataPoint.timestamp.hour;
      hourlyActivity[hour] += 1;
    }
  }
  
  // 找到最大值用于缩放
  final maxValue = hourlyActivity.reduce((a, b) => a > b ? a : b);
  
  return Card(
    elevation: 4,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '活动时段分布',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 16),
          Container(
            height: 250,
            child: RadarChart(
              RadarChartData(
                dataSets: [
                  RadarDataSet(
                    dataEntries: hourlyActivity.asMap().entries.map((e) {
                      return RadarEntry(value: maxValue > 0 ? e.value / maxValue * 100 : 0);
                    }).toList(),
                    fillColor: Colors.blue.withOpacity(0.3),
                    borderColor: Colors.blue,
                    borderWidth: 2,
                  ),
                ],
                radarShape: RadarShape.polygon,
                radarBorderData: BorderSide(color: Colors.grey, width: 1),
                getTitle: (index, angle) {
                  return RadarChartTitle(
                    text: '$index',
                    angle: angle,
                    positionPercentageOffset: 0.1,
                  );
                },
                titleTextStyle: TextStyle(fontSize: 10, color: Colors.grey),
                gridBorderData: BorderSide(color: Colors.grey, width: 1),
                tickCount: 5,
                ticksTextStyle: TextStyle(fontSize: 8, color: Colors.transparent),
              ),
            ),
          ),
          SizedBox(height: 10),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              children: [
                _buildLegendItem(Colors.blue, '活动频率'),
                _buildLegendItem(Colors.grey, '时间点'),
              ],
            ),
          ),
          SizedBox(height: 10),
          Text(
            '峰值时段: ${_findPeakHours(hourlyActivity)}',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    ),
  );
}

String _findPeakHours(List<double> hourlyActivity) {
  if (hourlyActivity.isEmpty) return "无数据";
  
  double maxValue = 0;
  int peakHour = -1;
  
  for (int i = 0; i < hourlyActivity.length; i++) {
    if (hourlyActivity[i] > maxValue) {
      maxValue = hourlyActivity[i];
      peakHour = i;
    }
  }
  
  if (peakHour == -1) return "无活动记录";
  
  return "$peakHour:00 - ${peakHour + 1}:00";
}

Widget _buildStatsSummary(List<GaitActivity> activities) {
  int totalDays = activities.length;
  int totalAbnormal = 0;
  double totalHours = 0;
  
  for (var activity in activities) {
    totalAbnormal += activity.footDownCount + activity.footCircleCount;
    totalHours += activity._totalSeconds / 3600;
  }
  
  final abnormalRate = activities.fold(0.0, (sum, activity) {
    final total = activity.normalCount + activity.footDownCount + activity.footCircleCount;
    return total > 0 ? sum + (activity.footDownCount + activity.footCircleCount) / total : sum;
  }) / (activities.isNotEmpty ? activities.length : 1) * 100;
  
  return Card(
    elevation: 4,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        children: [
          Text(
            '最近7天统计摘要',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            alignment: WrapAlignment.spaceEvenly,
            children: [
              _buildStatCard('记录天数', '$totalDays 天', Icons.calendar_today, Colors.blue),
              _buildStatCard('异常步态率', '${abnormalRate.toStringAsFixed(1)}%', Icons.warning, Colors.orange),
              _buildStatCard('总活动时长', '${totalHours.toStringAsFixed(1)} 小时', Icons.timer, Colors.purple),
            ],
          ),
        ],
      ),
    ),
  );
}

Widget _buildStatCard(String title, String value, IconData icon, Color color) {
  return Container(
    width: 140,
    padding: EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.withOpacity(0.1),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withOpacity(0.3)),
    ),
    child: Column(
      children: [
        Icon(icon, size: 30, color: color),
        SizedBox(height: 8),
        Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        SizedBox(height: 4),
        Text(title, style: TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    ),
  );
}

// 修改步态分布饼图，确保只统计最近7天
Widget _buildGaitDistributionPieChart(List<GaitActivity> activities) {
  int totalNormal = 0;
  int totalFootDown = 0;
  int totalFootCircle = 0;
  
  for (var activity in activities) {
    totalNormal += activity.normalCount;
    totalFootDown += activity.footDownCount;
    totalFootCircle += activity.footCircleCount;
  }
  
  final total = totalNormal + totalFootDown + totalFootCircle;
  if (total == 0) {
    return Center(child: Text("无步态数据可用", style: TextStyle(color: Colors.grey)));
  }
  
  return Card(
    elevation: 4,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        children: [
          Text(
            '最近7天步态类型分布',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 16),
          Container(
            height: 200,
            child: PieChart(
              PieChartData(
                sections: [
                  PieChartSectionData(
                    value: totalNormal.toDouble(),
                    color: Colors.green,
                    title: '${(totalNormal/total*100).toStringAsFixed(1)}%',
                    titleStyle: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    radius: 60,
                  ),
                  PieChartSectionData(
                    value: totalFootDown.toDouble(),
                    color: Colors.orange,
                    title: '${(totalFootDown/total*100).toStringAsFixed(1)}%',
                    titleStyle: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    radius: 60,
                  ),
                  PieChartSectionData(
                    value: totalFootCircle.toDouble(),
                    color: Colors.red,
                    title: '${(totalFootCircle/total*100).toStringAsFixed(1)}%',
                    titleStyle: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    radius: 60,
                  ),
                ],
                centerSpaceRadius: 40,
                sectionsSpace: 2,
              ),
            ),
          ),
          SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildLegendItem(Colors.green, '正常步态'),
              _buildLegendItem(Colors.orange, '拖步'),
              _buildLegendItem(Colors.red, '画圈步'),
            ],
          ),
          SizedBox(height: 10),
          Text(
            '总计: $total 次步态记录',
            style: TextStyle(fontSize: 14, color: Colors.grey),
          ),
        ],
      ),
    ),
  );
}

// 活动时长热力图
// 优化活动时长热力图为更直观的柱状图
Widget _buildActivityHeatmap(List<GaitActivity> activities) {
  final now = DateTime.now();
  final weekDays = ['一', '二', '三', '四', '五', '六', '日'];
  
  // 获取最近7天的日期（从今天开始倒序）
  final List<DateTime> last7Days = [];
  for (int i = 6; i >= 0; i--) {
    last7Days.add(now.subtract(Duration(days: i)));
  }
  
  // 初始化每天的活动时长为0
  final Map<String, double> dailyActivity = {};
  for (var date in last7Days) {
    final dateKey = DateFormat('yyyy-MM-dd').format(date);
    dailyActivity[dateKey] = 0.0;
  }
  
  // 填充实际活动数据
  for (var activity in activities) {
    final dateKey = DateFormat('yyyy-MM-dd').format(activity.date);
    if (dailyActivity.containsKey(dateKey)) {
      dailyActivity[dateKey] = (activity._totalSeconds / 3600).toDouble();
    }
  }
  
  // 找到最大活动时长用于颜色映射
  final maxHours = dailyActivity.values.fold(0.0, (max, hours) => hours > max ? hours : max);
  // 设置Y轴最大值（向上取整，最小为1小时）
  final double maxY = maxHours < 1 ? 1 : (maxHours.ceilToDouble());
  
  return Card(
    elevation: 4,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '每日活动时长',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 16),
          Container(
            height: 200,
            child: BarChart(
              BarChartData(
                minY: 0.0, // 修复1: 明确使用double类型
                maxY: maxY, // 修复2: maxY已经是double
                barGroups: last7Days.asMap().entries.map((entry) {
                  final int index = entry.key; // 使用int类型索引
                  final date = entry.value;
                  final dateKey = DateFormat('yyyy-MM-dd').format(date);
                  final hours = dailyActivity[dateKey]!;
                  final intensity = maxY > 0 ? (hours / maxY) : 0.0;
                  
                  final color = Color.lerp(Colors.blue[100]!, Colors.blue[800]!, intensity) ?? Colors.blue;
                  
                  return BarChartGroupData(
                    x: index, // 修复3: 使用int类型索引
                    barRods: [
                      BarChartRodData(
                        toY: hours,
                        color: color,
                        width: 20,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(4),
                          topRight: Radius.circular(4),
                        ),
                      ),
                    ],
                  );
                }).toList(),
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index >= 0 && index < last7Days.length) {
                          final date = last7Days[index];
                          final dayOfWeek = weekDays[date.weekday - 1];
                          return Padding(
                            padding: const EdgeInsets.only(top: 4.0),
                            child: Text(
                              '${date.day}/${date.month}\n$dayOfWeek',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 10),
                            ),
                          );
                        }
                        return Text('');
                      },
                      reservedSize: 36,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: maxY > 5 ? 1 : 0.5, // 动态间隔
                      reservedSize: 40,
                      getTitlesWidget: (value, meta) {
                        // 只显示整数或半小数
                        if (value == value.toInt() || (value * 2).toInt() % 2 == 1) {
                          return Text('${value.toStringAsFixed(value == value.toInt() ? 0 : 1)}h');
                        }
                        return Text('');
                      },
                    ),
                  ),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (value) {
                    return FlLine(
                      color: Colors.grey[200]!,
                      strokeWidth: 1,
                    );
                  },
                ),
                borderData: FlBorderData(
                  show: true,
                  border: Border(
                    bottom: BorderSide(color: Colors.grey),
                    left: BorderSide(color: Colors.grey),
                  ),
                ),
                alignment: BarChartAlignment.spaceAround,
              ),
            ),
          ),
          SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('低活动量', style: TextStyle(fontSize: 12)),
              Container(
                height: 10,
                width: 150,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.blue[100]!, Colors.blue[800]!],
                  ),
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              Text('高活动量', style: TextStyle(fontSize: 12)),
            ],
          ),
        ],
      ),
    ),
  );
}

  Widget _buildLegendItem(Color color, String text) {
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          color: color,
        ),
        SizedBox(width: 8),
        Text(text),
      ],
    );
  }
}

// 连接状态页面
class ConnectionStatusPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final mqttState = Provider.of<MqttState>(context);

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 连接状态卡片
          _buildStatusCard(mqttState),
          SizedBox(height: 20),
          
          // JSON数据显示区域
          Expanded(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: SingleChildScrollView(
                  child: Text(
                    mqttState.receivedJson,
                    style: TextStyle(fontFamily: 'monospace'),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: 20),
          
          // 日志显示区域
          Expanded(
            child: Card(
              color: Colors.grey[100],
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: SingleChildScrollView(
                  reverse: true,
                  child: Text(mqttState.errorLog),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard(MqttState state) {
    Color statusColor;
    if (state.connectionStatus.contains("成功") || state.connectionStatus.contains("已连接")) {
      statusColor = Colors.green;
    } else if (state.connectionStatus.contains("错误") || state.connectionStatus.contains("失败")) {
      statusColor = Colors.red;
    } else {
      statusColor = Colors.orange;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.cloud, color: statusColor),
                SizedBox(width: 10),
                Text("连接状态: ", style: TextStyle(fontWeight: FontWeight.bold)),
                Text(
                  state.connectionStatus,
                  style: TextStyle(color: statusColor, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            SizedBox(height: 10),
            Text("订阅状态: ${state.subscriptionStatus}"),
            SizedBox(height: 10),
            if (state.hasData) Text("最后更新时间: ${DateFormat('HH:mm:ss').format(state.gaitData!.timestamp)}", style: TextStyle(color: Colors.blue)),
          ],
        ),
      ),
    );
  }
}

class ApiSettingsPage extends StatefulWidget {
  @override
  _ApiSettingsPageState createState() => _ApiSettingsPageState();
}

class _ApiSettingsPageState extends State<ApiSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _apiKeyController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadApiKey();
  }

  Future<void> _loadApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _apiKeyController = TextEditingController(
        text: prefs.getString('deepseek_api_key') ?? '',
      );
    });
  }

  Future<void> _saveApiKey() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() => _isSaving = true);
    
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('deepseek_api_key', _apiKeyController.text);
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('API密钥已保存')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('保存失败: $e')),
      );
    } finally {
      setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('API设置')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'DeepSeek API设置',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              SizedBox(height: 20),
              TextFormField(
                controller: _apiKeyController,
                decoration: InputDecoration(
                  labelText: 'API密钥',
                  border: OutlineInputBorder(),
                  hintText: '输入您的DeepSeek API密钥',
                  prefixIcon: Icon(Icons.key),
                ),
                obscureText: true,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return '请输入API密钥';
                  }
                  if (!value.startsWith('sk-')) {
                    return '密钥格式不正确';
                  }
                  return null;
                },
              ),
              SizedBox(height: 20),
              Text(
                '如何获取API密钥:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text('1. 访问 DeepSeek 官方网站'),
              Text('2. 注册/登录您的账户'),
              Text('3. 在控制台创建API密钥'),
              SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _saveApiKey,
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: _isSaving
                      ? CircularProgressIndicator()
                      : Text('保存设置'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}