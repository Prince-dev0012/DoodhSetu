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
subprojects {
    project.evaluationDependsOn(":app")
}

// Ensure older plugins (like file_picker 8.x) compile against API 36 to match
// flutter_plugin_android_lifecycle on Flutter 3.44+.
subprojects {
    if (project.name != "app") {
        project.afterEvaluate {
            val androidExt = extensions.findByName("android")
            if (androidExt != null) {
                try {
                    val m = androidExt.javaClass.getMethod("setCompileSdk", java.lang.Integer::class.java)
                    m.invoke(androidExt, 36)
                } catch (_: Exception) {
                    try {
                        val m = androidExt.javaClass.getMethod("compileSdkVersion", Int::class.javaPrimitiveType)
                        m.invoke(androidExt, 36)
                    } catch (_: Exception) {
                    }
                }
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
