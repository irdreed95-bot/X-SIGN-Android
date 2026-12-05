plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}
android {
    namespace = "com.xsign.android"
    compileSdk = 35
    defaultConfig {
        applicationId = "com.xsign.android"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "1.0"
    }
    buildFeatures { buildConfig = true }
    val subscriptionApi = providers.gradleProperty("SUBSCRIPTION_API_BASE_URL").orElse("").get()
    defaultConfig {
        buildConfigField("String", "SUBSCRIPTION_API_BASE_URL", "\\"$subscriptionApi\\"")
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}
kotlin {
    jvmToolchain(17)
}
