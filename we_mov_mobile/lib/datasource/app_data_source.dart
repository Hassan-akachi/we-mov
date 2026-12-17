import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/app_user.dart';
import '../models/auth_response_model.dart';
import '../models/bus_model.dart';
import '../models/bus_reservation.dart';
import '../models/bus_route.dart';
import '../models/bus_schedule.dart';
import '../models/error_details_model.dart';
import '../models/response_model.dart';
import '../utils/constants.dart';
import '../utils/helper_functions.dart';
import 'data_source.dart';

// Applies a timeout to every request, so a sleeping or unreachable server
// produces an error instead of a screen that waits forever.
class _TimeoutClient extends http.BaseClient {
  static const timeout = Duration(seconds: 90);
  final http.Client _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _inner.send(request).timeout(timeout);
}

class AppDataSource extends DataSource {
  final http.Client _client = _TimeoutClient();

  // Backend address. Override at build time, e.g.:
  //   flutter build apk --release --dart-define=API_BASE_URL=http://203.0.113.10:8080/api/
  // 10.0.2.2 is the host machine as seen from the Android emulator.
  final String baseUrl = const String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api/',
  );

  Map<String, String> get header => {'Content-Type': 'application/json'};

  // The free server sleeps when idle and takes up to a minute to wake.
  // Any cheap public request wakes it; true once it answers.
  @override
  Future<bool> wakeUpServer() async {
    try {
      final response = await _client.get(Uri.parse('${baseUrl}bus/all'));
      return response.statusCode == 200;
    } catch (error) {
      print("Wake-up failed: $error");
      return false;
    }
  }

  Future<Map<String, String>> get authHeader async => {
    'Content-Type': 'application/json',
    HttpHeaders.authorizationHeader: 'Bearer ${await getToken()}',
  };

  @override
  Future<AuthResponseModel?> login(AppUser user) async {
    final url = '$baseUrl${'auth/login'}';
    try {
      final response = await _client.post(
        Uri.parse(url),
        headers: header,
        body: json.encode(user.toJson()),
      );
      final map = json.decode(response.body);
      print(map);
      final authResponseModel = AuthResponseModel.fromJson(map);
      return authResponseModel;
    } catch (error) {
      print(error.toString());
      return null;
    }
  }

  @override
  Future<ResponseModel> addBus(Bus bus) async {
    final url = '$baseUrl${'bus/add'}';
    try {
      final response = await _client.post(
        Uri.parse(url),
        headers: await authHeader,
        body: json.encode(bus.toJson()),
      );
      return await _getResponseModel(response);
    } catch (error) {
      print(error.toString());
      rethrow;
    }
  }

  @override
  Future<ResponseModel> addReservation(BusReservation reservation) async {
    final url = '$baseUrl${'reservation/add'}';
    print("$url");
    try {
      final response = await _client.post(
        Uri.parse(url),
        headers: await authHeader,
        body: json.encode(reservation.toJson()),
      );
      return await _getResponseModel(response);
    } catch (error) {
      print("Errortttttttttttttttttttttttttttt: $error");
      rethrow;

    }
  }

  @override
  Future<ResponseModel> addRoute(BusRoute busRoute) async {
    final url = '$baseUrl${'route/add'}';
    try {
      final response = await _client.post(
        Uri.parse(url),
        headers: await authHeader,
        body: json.encode(busRoute.toJson()),
      );
      return await _getResponseModel(response);
    } catch (error) {
      print(error.toString());
      rethrow;
    }
  }

  @override
  Future<ResponseModel> addSchedule(BusSchedule busSchedule) async {
    final url = '$baseUrl${'schedule/add'}';
    try {
      final response = await _client.post(
        Uri.parse(url),
        headers: await authHeader,
        body: json.encode(busSchedule.toJson()),
      );
      return await _getResponseModel(response);
    } catch (error) {
      print(error.toString());
      rethrow;
    }
  }

  @override
  Future<List<Bus>> getAllBus() async {
    final url = '$baseUrl${'bus/all'}';
    try {
      final response = await _client.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final mapList = json.decode(response.body) as List;
        return List.generate(
          mapList.length,
          (index) => Bus.fromJson(mapList[index]),
        );
      }
      return [];
    } catch (error) {
      rethrow;
    }
  }

  @override
  Future<List<BusReservation>> getAllReservation() async {
    final url = '$baseUrl${'reservation/all'}';
    try {
      // Admin only: reservations include customer contact details
      final response = await _client.get(Uri.parse(url), headers: await authHeader);
      if (response.statusCode == 200) {
        final mapList = json.decode(response.body) as List;
        return List.generate(
          mapList.length,
          (index) => BusReservation.fromJson(mapList[index]),
        );
      }
      return [];
    } catch (error) {
      rethrow;
    }
  }

  @override
  Future<List<BusRoute>> getAllRoutes() async {
    final url = '$baseUrl${'route/all'}';
    try {
      final response = await _client.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final mapList = json.decode(response.body) as List;
        return List.generate(
          mapList.length,
          (index) => BusRoute.fromJson(mapList[index]),
        );
      }
      return [];
    } catch (error) {
      rethrow;
    }
  }

  @override
  Future<List<BusSchedule>> getAllSchedules() {
    // TODO: implement getAllSchedules
    throw UnimplementedError();
  }

  @override
  Future<List<BusReservation>> getReservationsByMobile(String mobile) async {
    final url = '$baseUrl${'reservation/mobile/${Uri.encodeComponent(mobile)}'}';
    try {
      // Admin only: reservations include customer contact details
      final response = await _client.get(Uri.parse(url), headers: await authHeader);
      if (response.statusCode == 200) {
        final mapList = json.decode(response.body) as List;
        return List.generate(
          mapList.length,
          (index) => BusReservation.fromJson(mapList[index]),
        );
      }
      return [];
    } catch (error) {
      return [];
    }
  }

  // @override
  // Future<List<BusReservation>> getReservationsByScheduleAndDepartureDate(
  //   int scheduleId,
  //   String departureDate,
  // ) async {
  //   final url =
  //       '$baseUrl${'reservation/query?scheduleId=$scheduleId&departuredate=$departureDate'}';
  //   try {
  //     final response = await _client.get(Uri.parse(url));
  //     if (response.statusCode == 200) {
  //       final mapList = json.decode(response.body) as List;
  //       return List.generate(
  //         mapList.length,
  //         (index) => BusReservation.fromJson(mapList[index]),
  //       );
  //     }
  //     return [];
  //   } catch (error) {
  //     return [];
  //   }
  // }



  @override
  Future<List<BusReservation>> getReservationsByScheduleAndDepartureDate(
      int scheduleId,
      String departureDate,
      ) async {
    // 1. Ensure the parameter name matches the Java Controller (@RequestParam)
    // 2. Ensure the date string is encoded for the URL
    final encodedDate = Uri.encodeComponent(departureDate);
    final url = '$baseUrl${"reservation/query?scheduleId=$scheduleId&departureDate=$encodedDate"}';

    try {
      print("Requesting Reservations: $url");
      final response = await _client.get(Uri.parse(url), headers: await authHeader);

      if (response.statusCode == 200) {
        final List mapList = json.decode(response.body);
        return mapList.map((json) => BusReservation.fromJson(json)).toList();
      }
      return [];
    } catch (error) {
      print("Reservation Fetch Error: $error");
      return [];
    }
  }


  // Public endpoint: only seat numbers, no customer data
  @override
  Future<List<String>> getBookedSeats(int scheduleId, String departureDate) async {
    final encodedDate = Uri.encodeComponent(departureDate);
    final url = '$baseUrl${"reservation/booked-seats?scheduleId=$scheduleId&departureDate=$encodedDate"}';
    try {
      final response = await _client.get(Uri.parse(url));
      if (response.statusCode == 200) {
        return List<String>.from(json.decode(response.body));
      }
      return [];
    } catch (error) {
      print("Booked seats fetch error: $error");
      return [];
    }
  }

  // @override
  // Future<BusRoute?> getRouteByCityFromAndCityTo(
  //   String cityFrom,
  //   String cityTo,
  //   TransportType? selectedTransport,
  // ) async {
  //   final url = '$baseUrl${'route/query?cityFrom=$cityFrom&cityTo=$cityTo&transportType=$TransportType'}';
  //   try {
  //     final response = await _client.get(Uri.parse(url));
  //     if (response.statusCode == 200) {
  //       final map = json.decode(response.body);
  //       return BusRoute.fromJson(map);
  //     }
  //     return null;
  //   } catch (error) {
  //     rethrow;
  //   }
  // }



  @override
  Future<BusRoute?> getRouteByCityFromAndCityTo(
      String cityFrom,
      String cityTo,
      TransportType? selectedTransport,
      ) async {
    // Use .name to send "BUS", "CAR", etc.
    final type = selectedTransport?.name ?? 'BUS';
    final url = '$baseUrl${'route/query?cityFrom=$cityFrom&cityTo=$cityTo&transportType=$type'}';

    try {
      final response = await _client.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final map = json.decode(response.body);
        // Ensure you handle the case where the backend might return null even with a 200
        if (map == null) return null;
        return BusRoute.fromJson(map);
      }
      return null;
    } catch (error) {
      rethrow;
    }
  }



  @override
  Future<BusRoute?> getRouteByRouteName(String routeName) {
    // TODO: implement getRouteByRouteName
    throw UnimplementedError();
  }

  //this is for path variable
  // @override
  // Future<List<BusSchedule>> getSchedulesByRouteName(String routeName, TransportType transportType) async {
  //   final url = '$baseUrl${'schedule/$routeName'}';
  //   try {
  //     final response = await _client.get(Uri.parse(url));
  //     if (response.statusCode == 200) {
  //       final mapList = json.decode(response.body) as List;
  //       return List.generate(
  //         mapList.length,
  //         (index) => BusSchedule.fromJson(mapList[index]),
  //       );
  //     }
  //     return [];
  //   } catch (error) {
  //     return [];
  //   }
  // }

//this is for parameter query
  @override
  Future<List<BusSchedule>> getSchedulesByRouteName(String routeName, TransportType transportType) async {
    final encodedRouteName = Uri.encodeComponent(routeName);

    // FIX: Remove the leading slash if your baseUrl already has one
    // Check if your baseUrl is "http://...:8080/api/"
    // If yes, use 'schedule/getBusScheduleByRouteName'
    final url = '$baseUrl${'schedule/getBusScheduleByRouteName?routeName=$encodedRouteName'}';

    try {
      print("Cleaned URL: $url");
      final response = await _client.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final List mapList = json.decode(response.body);
        return mapList.map((json) => BusSchedule.fromJson(json)).toList();
      } else {
        print("Server Error: ${response.statusCode} - ${response.body}");
        return [];
      }
    } catch (error) {
      print("Connection Error: $error");
      return [];
    }
  }



  Future<ResponseModel> _getResponseModel(http.Response response) async {
    ResponseStatus status = ResponseStatus.NONE;
    ResponseModel responseModel = ResponseModel();
    if (response.statusCode == 200) {
      status = ResponseStatus.SAVED;
      responseModel = ResponseModel.fromJson(jsonDecode(response.body));
      responseModel.responseStatus = status;
    } else if (response.statusCode == 401 || response.statusCode == 403) {
      if (await hasTokenExpired()) {
        status = ResponseStatus.EXPIRED;
      } else {
        status = ResponseStatus.UNAUTHORIZED;
      }
      responseModel = ResponseModel(
        responseStatus: status,
        statusCode: 401,
        message: 'Access denied. Please login as Admin',
      );
    } else {
      // 400 bad input, 404 not found, 409 seat taken / duplicate, 500 server error
      String? message;
      try {
        message = ErrorDetails.fromJson(jsonDecode(response.body)).errorMessage;
      } catch (_) {
        message = 'Request failed (${response.statusCode})';
      }
      status = ResponseStatus.FAILED;
      responseModel = ResponseModel(
        responseStatus: status,
        statusCode: response.statusCode,
        message: message,
      );
    }
    return responseModel;
  }
}
