// services/network_service.dart
import 'dart:io';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart';

class NetworkService {
  static const List<String> commonPorts = ['5000', '3000', '8000', '8080', '3001'];
  
  // Enhanced server discovery with better IP detection
  static Future<String?> discoverServer() async {
    print('🔍 Starting enhanced server discovery...');
    
    // Strategy 1: Try common localhost addresses first (fastest)
    final localhostServer = await _tryLocalhost();
    if (localhostServer != null) return localhostServer;
    
    // Strategy 2: Get actual device IP and scan that subnet
    final deviceIPServer = await _discoverViaDeviceIP();
    if (deviceIPServer != null) return deviceIPServer;
    
    // Strategy 3: Broad network scan
    final networkServer = await _broadNetworkScan();
    if (networkServer != null) return networkServer;
    
    print('❌ Server auto-discovery failed');
    return null;
  }
  
  // Try localhost addresses
  static Future<String?> _tryLocalhost() async {
    const localhostAddresses = [
      'http://localhost:5000',
      'http://127.0.0.1:5000',
      'http://10.0.2.2:5000', // Android emulator
      'http://10.0.3.2:5000', // Genymotion
    ];
    
    for (final address in localhostAddresses) {
      print('   Trying localhost: $address');
      final result = await _testServerConnection(address);
      if (result != null) {
        print('✅ Found server at: $address');
        return result;
      }
    }
    return null;
  }
  
  // Discover using device's actual IP address
  static Future<String?> _discoverViaDeviceIP() async {
    try {
      // Get device's IP address
      final deviceIP = await _getDeviceIP();
      if (deviceIP == null) return null;
      
      print('📱 Device IP: $deviceIP');
      
      // Extract subnet (first 3 parts of IP)
      final parts = deviceIP.split('.');
      if (parts.length == 4) {
        final subnet = '${parts[0]}.${parts[1]}.${parts[2]}';
        
        // Scan common IPs in the same subnet
        for (int i = 1; i <= 50; i++) {
          final ip = '$subnet.$i';
          for (final port in commonPorts) {
            final url = 'http://$ip:$port';
            print('   Scanning: $url');
            final result = await _testServerConnection(url);
            if (result != null) {
              print('✅ Found server at: $url');
              return result;
            }
          }
        }
      }
    } catch (e) {
      print('❌ Error in device IP discovery: $e');
    }
    return null;
  }
  
  // Broad network scan for common router IPs
  static Future<String?> _broadNetworkScan() async {
    const commonSubnets = [
      '192.168.0', '192.168.1', '192.168.2', '192.168.100',
      '10.0.0', '10.0.1', '10.1.1', '10.1.10',
      '172.16.0', '172.16.1', '172.17.0', '172.18.0',
    ];
    
    const commonRouterIPs = ['.1', '.100', '.254', '.2', '.50'];
    
    // Try common router IPs first (servers often run on routers)
    for (final subnet in commonSubnets) {
      for (final routerIP in commonRouterIPs) {
        final ip = '$subnet$routerIP';
        for (final port in commonPorts) {
          final url = 'http://$ip:$port';
          print('   Scanning router: $url');
          final result = await _testServerConnection(url);
          if (result != null) {
            print('✅ Found server at: $url');
            return result;
          }
        }
      }
    }
    
    // Broader scan
    for (final subnet in commonSubnets) {
      for (int i = 1; i <= 20; i++) {
        final ip = '$subnet.$i';
        for (final port in commonPorts) {
          final url = 'http://$ip:$port';
          final result = await _testServerConnection(url);
          if (result != null) return result;
        }
      }
    }
    
    return null;
  }
  
  // Get device's actual IP address
  static Future<String?> _getDeviceIP() async {
    try {
      final interfaces = await NetworkInterface.list();
      
      for (final interface in interfaces) {
        // Skip virtual interfaces
        if (interface.name.toLowerCase().contains('docker') ||
            interface.name.toLowerCase().contains('virtual') ||
            interface.name.toLowerCase().contains('vmnet') ||
            interface.name.toLowerCase().contains('loopback')) {
          continue;
        }
        
        for (final addr in interface.addresses) {
          if (addr.type == InternetAddressType.IPv4 && 
              !addr.isLoopback &&
              !addr.address.startsWith('169.254.') && // Link-local
              addr.address != '127.0.0.1') {
            
            print('📡 Found network interface: ${interface.name} - ${addr.address}');
            return addr.address;
          }
        }
      }
    } catch (e) {
      print('❌ Error getting device IP: $e');
    }
    return null;
  }
  
  // Test if server is reachable
  static Future<String?> _testServerConnection(String baseUrl) async {
    try {
      final healthUrl = '$baseUrl/api/health';
      print('   Testing: $healthUrl');
      
      final response = await http.get(
        Uri.parse(healthUrl),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        print('   ✅ Server responded successfully');
        return baseUrl;
      } else {
        print('   ❌ Server responded with ${response.statusCode}');
      }
    } on TimeoutException {
      print('   ⏰ Connection timeout');
    } catch (e) {
      // Silently fail - expected for most IPs
    }
    return null;
  }
  
  // ADD THIS MISSING METHOD:
  // Get network information for debugging
  static Future<Map<String, dynamic>> getNetworkInfo() async {
    try {
      final interfaces = await NetworkInterface.list();
      final networkInfo = <String, dynamic>{};
      final ipList = <String>[];
      
      for (final interface in interfaces) {
        for (final addr in interface.addresses) {
          if (addr.type == InternetAddressType.IPv4 && !addr.isLoopback) {
            ipList.add('${interface.name}: ${addr.address}');
          }
        }
      }
      
      final connectivity = await Connectivity().checkConnectivity();
      
      networkInfo['connectivity'] = connectivity.toString();
      networkInfo['interfaces'] = ipList;
      networkInfo['timestamp'] = DateTime.now().toIso8601String();
      
      return networkInfo;
    } catch (e) {
      print('❌ Error getting network info: $e');
      return {
        'connectivity': 'unknown',
        'interfaces': [],
        'timestamp': DateTime.now().toIso8601String(),
        'error': e.toString()
      };
    }
  }
}