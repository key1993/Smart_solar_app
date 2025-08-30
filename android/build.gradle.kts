// android/build.gradle.kts (Project Level)

buildscript {
    val kotlinVersion = "1.9.23" // Define your desired Kotlin version here
    // Make kotlinVersion available to subprojects (like app/build.gradle)
    extra.set("kotlin_version", kotlinVersion) 

    repositories {
        google()
        mavenCentral()
    }
    dependencies {
        classpath("com.android.tools.build:gradle:8.2.2") // Or your AGP version
        classpath(kotlin("gradle-plugin", version = kotlinVersion)) // Kotlin Gradle Plugin
        classpath("com.google.gms:google-services:4.4.1") // Or your google-services version
        // classpath("dev.flutter.flutter-gradle-plugin:dev.flutter.flutter-gradle-plugin.gradle.plugin:1.0.0") // Flutter plugin, might be handled by settings.gradle.kts
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: org.gradle.api.file.Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.set(newBuildDir) // Use .set() for Property

subprojects {
    val newSubprojectBuildDir: org.gradle.api.file.Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.set(newSubprojectBuildDir) // Use .set() for Property
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}