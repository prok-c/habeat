import 'package:flutter/services.dart' show appFlavor;

/// Whether this is the test app, built with `--flavor uat`.
const isUat = appFlavor == 'uat';

const appName = isUat ? 'Habeat UAT' : 'Habeat';
