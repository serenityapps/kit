compileSdk = %%android.compile_sdk%%
ndkVersion = "%%android.ndk%%"

compileOptions {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
    %%#desugaring%%
    // serenity_notify (flutter_local_notifications) needs it; the app adds
    // coreLibraryDesugaring(...) to its own dependencies {} block (SE-116).
    isCoreLibraryDesugaringEnabled = true
    %%/desugaring%%
}

defaultConfig {
    minSdk = %%android.min_sdk%%
    targetSdk = %%android.target_sdk%%
}
