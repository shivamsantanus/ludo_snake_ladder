allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
// Force every Android plugin subproject to compile against API 36. Some plugins
// (e.g. vibration/device_info_plus) pull in AndroidX libraries that require
// compileSdk 36, but the plugins themselves default to Flutter's 33. Reflection
// avoids needing the Android Gradle Plugin types on the root classpath.
// Registered BEFORE the evaluationDependsOn block below, so afterEvaluate is set
// up before that block forces evaluation (otherwise Gradle throws "already
// evaluated").
subprojects {
    afterEvaluate {
        val android = project.extensions.findByName("android")
        if (android != null) {
            val method = android.javaClass.methods.firstOrNull {
                it.name == "compileSdkVersion" &&
                    it.parameterCount == 1 &&
                    it.parameterTypes[0] == Int::class.javaPrimitiveType
            }
            method?.invoke(android, 36)
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
