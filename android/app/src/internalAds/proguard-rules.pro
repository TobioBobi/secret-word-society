# Room creates the WorkManager database through reflection at SDK startup.
-keepclassmembers class androidx.work.impl.WorkDatabase_Impl {
    public <init>();
}
