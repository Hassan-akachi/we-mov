import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:we_mov_mobile/datasource/temp_db.dart';
import 'package:we_mov_mobile/providers/app_data_provider.dart';
import 'package:we_mov_mobile/utils/constants.dart';
import 'package:we_mov_mobile/utils/helper_functions.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String? fromCity, toCity;
  DateTime? departureDate;
  bool _isSearching = false;

  final _formKey = GlobalKey<FormState>();

  late final argList = ModalRoute.of(context)!.settings.arguments as List;
  late final TransportType transportType = argList[0];
  @override
  Widget build(BuildContext context) {
    //final transport = context.watch<AppDataProvider>().selectedTransportString;

    return Scaffold(
      appBar: AppBar(title: Text("Search ")),
      body: Form(
        key: _formKey,
        child: Center(
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.all(8),
            children: [
              Text(
                'Book Your Ride ',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 30),
              ),
              SizedBox(height: 20),
              DropdownButtonFormField<String>(
                initialValue: fromCity,

                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return emptyFieldErrMessage;
                  }
                  return null;
                },
                decoration: InputDecoration(
                  errorStyle: TextStyle(color: Colors.white),
                ),
                hint: Text("From"),
                items: cities
                    .map(
                      (city) => DropdownMenuItem<String>(
                        value: city,
                        child: Text(city),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  fromCity = value;
                },
              ),
              SizedBox(height: 20),

              DropdownButtonFormField<String>(
                initialValue: toCity,

                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return emptyFieldErrMessage;
                  }
                  return null;
                },
                decoration: InputDecoration(
                  errorStyle: TextStyle(color: Colors.white),
                ),
                hint: Text("To"),
                items: cities
                    .map(
                      (city) => DropdownMenuItem<String>(
                        value: city,
                        child: Text(city),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  toCity = value;
                },
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(
                      onPressed: _selectDate,
                      child: Text("Select Departure Date"),
                    ),
                    Text(
                      departureDate == null
                          ? 'No Date Chosen'
                          : getFormattedDate(
                              departureDate!,
                              pattern: 'EEE MMM dd, yyy',
                            ),
                    ),
                  ],
                ),
              ),
              Center(
                child: SizedBox(
                  width: 180,
                  child: ElevatedButton(
                    onPressed: _isSearching ? null : _search,
                    child: _isSearching
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 3),
                          )
                        : const Text('search'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _selectDate() async {
    final selectedDate = await showDatePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 21)),
      initialDate: DateTime.now(),
    );
    if (selectedDate != null) {

      setState(() {
        departureDate = selectedDate;
      });
    }
  }

  void _search() {
    final appProvider = Provider.of<AppDataProvider>(context, listen: false);
    final TransportType? selectedTransport = appProvider.selectedTransport;
    if (departureDate == null) {
      showToastMsg(emptyDateErrMessage, context);
      return;
    }
    if (_formKey.currentState!.validate()) {
      setState(() => _isSearching = true);
      appProvider
          .getRouteByCityFromAndCityTo(fromCity!, toCity!, selectedTransport)
          .then((route) {
        if (!mounted) return;
        setState(() => _isSearching = false);
        if (route != null) {
          Navigator.pushNamed(
            context,
            routeNameSearchResultPage,
            arguments: [route, getFormattedDate(departureDate!)],
          );
        } else {
          // Provide better feedback if the route doesn't exist
          showToastMsg("No routes found for ${selectedTransport?.name} from $fromCity to $toCity", context);
        }
      }).catchError((error) {
        // Timeout or no connection: previously this failed silently
        if (!mounted) return;
        setState(() => _isSearching = false);
        showToastMsg('Could not reach the server. Please try again.', context);
      });
    }
  }
}
