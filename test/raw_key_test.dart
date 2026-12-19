import 'raw_key_support.dart';

/// One language per file, on purpose. On Flutter 3.50.3 the second widget test
/// in a file never finishes - the same file hangs on an untouched repo - and CI
/// runs every test file in the directory, so two languages in one file means
/// the Arabic walk times out on a runner while both pass when run alone. The
/// walk itself lives in raw_key_support.dart. Do not merge these back.
void main() => rawKeyWalk('en');
