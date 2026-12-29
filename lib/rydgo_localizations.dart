import 'package:flutter/material.dart';

class RydgoLocalizations {
  final Locale locale;
  const RydgoLocalizations(this.locale);

  static const supportedLocales = [
    Locale('en'), Locale('te'), Locale('hi'),
  ];

  static const _values = {
    'en': {
      'welcome': 'Welcome to RYDGO',
      'pickup': 'Pickup location',
      'destination': 'Destination',
      'findRide': 'Find a ride',
      'rider': 'Rider',
      'driver': 'Driver',
      'chooseRide': 'Choose your ride',
      'login': 'Sign in',
      'register': 'Create account',
    },
    'te': {
      'welcome': 'RYDGO కి స్వాగతం',
      'pickup': 'పికప్ స్థలం',
      'destination': 'గమ్యస్థానం',
      'findRide': 'రైడ్ వెతకండి',
      'rider': 'ప్రయాణికుడు',
      'driver': 'డ్రైవర్',
      'chooseRide': 'మీ రైడ్ ఎంచుకోండి',
      'login': 'లాగిన్',
      'register': 'ఖాతా సృష్టించండి',
    },
    'hi': {
      'welcome': 'RYDGO में आपका स्वागत है',
      'pickup': 'पिकअप स्थान',
      'destination': 'गंतव्य',
      'findRide': 'राइड खोजें',
      'rider': 'यात्री',
      'driver': 'ड्राइवर',
      'chooseRide': 'अपनी राइड चुनें',
      'login': 'साइन इन',
      'register': 'खाता बनाएं',
    },
  };

  String text(String key) =>
      _values[locale.languageCode]?[key] ?? _values['en']![key] ?? key;
}
