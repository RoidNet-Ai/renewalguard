# R8 removes constructors it cannot see being called. WorkManager opens its
# database by reflection on this generated class's no-argument constructor, and
# Room's own keep rule keeps the class without keeping its members, so R8 leaves
# the name and drops the constructor: Class.forName() finds the class and
# newInstance() fails.
#
# The app then dies while the process starts, inside
# androidx.startup.InitializationProvider, before any Dart code runs - so nothing
# in Dart can catch it and it looks like "the app opens and closes".
#
# WorkManager arrives through google_mobile_ads (play-services-ads asks for
# androidx.work:work-runtime 2.7.0, which brings Room 2.2.5). Keep exactly the
# constructor Room calls; everything else still shrinks and renames.
-keep class androidx.work.impl.WorkDatabase_Impl { <init>(); }
