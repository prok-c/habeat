import 'fox.dart';
import 'owl.dart';
import 'stag.dart';
import 'visitor.dart';

/// Every visitor there is, in the order in which they arrive.
const allVisitors = <Visitor>[Fox(), Owl(), Stag()];
