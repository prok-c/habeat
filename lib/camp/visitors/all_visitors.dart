import 'firefly.dart';
import 'fox.dart';
import 'hedgehog.dart';
import 'owl.dart';
import 'rabbit.dart';
import 'squirrel.dart';
import 'stag.dart';
import 'visitor.dart';

/// Every visitor there is, in the same order as the game's `visitors`.
const allVisitors = <Visitor>[
  Rabbit(),
  Firefly(),
  Fox(),
  Hedgehog(),
  Owl(),
  Squirrel(),
  Stag(),
];
