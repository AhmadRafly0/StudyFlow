allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Some Linux setups encrypt the home directory with ecryptfs, which limits
// file names to 143 characters. D8 generates longer names for some plugins
// (for example cloud_firestore), so keep the build directory on a regular
// filesystem in that case. STUDYFLOW_BUILD_DIR can override the location.
// The link is re-created on every Gradle run because `flutter clean` removes it.
val projectRootDir: File = rootProject.projectDir.parentFile
val encryptedHome: Boolean = runCatching {
    java.nio.file.Files.getFileStore(projectRootDir.toPath()).type().equals("ecryptfs", ignoreCase = true)
}.getOrDefault(false)

val externalBuildDir: String? = System.getenv("STUDYFLOW_BUILD_DIR")?.takeIf { it.isNotBlank() }
    ?: if (encryptedHome) File(System.getProperty("java.io.tmpdir"), "studyflow-build").absolutePath else null

if (externalBuildDir != null) {
    val buildLink = projectRootDir.toPath().resolve("build")
    if (!java.nio.file.Files.exists(buildLink)) {
        java.nio.file.Files.createDirectories(File(externalBuildDir).toPath())
        if (java.nio.file.Files.isSymbolicLink(buildLink)) {
            java.nio.file.Files.delete(buildLink)
        }
        java.nio.file.Files.createSymbolicLink(buildLink, File(externalBuildDir).toPath())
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

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
