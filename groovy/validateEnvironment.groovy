// validateEnvironment.groovy
// Pre-validates environment before running bash installer
// Binding provides: props (Properties), env (Map), basedir (String), propsFile (String)

def log = { msg -> println "[VALIDATE] ${msg}" }

log "="*70
log "Environment Pre-Validation"
log "="*70

// Helper: check if command exists
boolean isCmdAvailable(String cmd) {
    try {
        def proc = ["bash", "-lc", "command -v ${cmd} > /dev/null 2>&1"].execute()
        proc.waitFor()
        return proc.exitValue() == 0
    } catch (Exception e) {
        log "Error checking command '${cmd}': ${e.message}"
        return false
    }
}

// Helper: get command version
String getCmdVersion(String cmd, String versionFlag = "--version") {
    try {
        def proc = ["bash", "-lc", "${cmd} ${versionFlag}"].execute()
        proc.waitFor()
        if (proc.exitValue() == 0) {
            return proc.in.text.trim().split('\n')[0]
        }
    } catch (Exception e) {
        // Silent fail for version check
    }
    return "unknown"
}

// Helper: check if directory exists
boolean dirExists(String path) {
    return new File(path).exists() && new File(path).isDirectory()
}

// Validation results
def checks = [:]
def recommendations = []

//==============================================================================
// Check Homebrew
//==============================================================================
log ""
log "Checking Homebrew..."
checks['homebrew'] = isCmdAvailable('brew')
if (!checks['homebrew']) {
    log "  ❌ Homebrew NOT found - will install"
    recommendations << "Homebrew will be installed"
} else {
    def version = getCmdVersion('brew', '--version')
    log "  ✅ Homebrew found: ${version}"
}

//==============================================================================
// Check Java
//==============================================================================
log ""
log "Checking Java..."
def javaVersion = props.getProperty('JAVA_VERSION', '17')
def javaPath = "/opt/homebrew/opt/openjdk@${javaVersion}"

checks['java'] = dirExists(javaPath)
if (!checks['java']) {
    log "  ❌ Java OpenJDK ${javaVersion} NOT found at ${javaPath}"
    
    // Check if any Java is installed
    if (isCmdAvailable('java')) {
        def currentVersion = getCmdVersion('java', '-version')
        log "  ⚠️  Found different Java: ${currentVersion}"
        recommendations << "Java OpenJDK ${javaVersion} will be installed"
    } else {
        log "  ❌ No Java installation found"
        recommendations << "Java OpenJDK ${javaVersion} will be installed"
    }
} else {
    log "  ✅ Java OpenJDK ${javaVersion} found"
    
    // Check JAVA_HOME
    def javaHome = env['JAVA_HOME']
    if (!javaHome) {
        log "  ⚠️  JAVA_HOME not set in current environment"
        log "     Will be set to: ${javaPath}"
    } else if (javaHome != javaPath) {
        log "  ⚠️  JAVA_HOME mismatch:"
        log "     Current: ${javaHome}"
        log "     Expected: ${javaPath}"
    } else {
        log "  ✅ JAVA_HOME correctly set"
    }
}

//==============================================================================
// Check Ant
//==============================================================================
log ""
log "Checking Apache Ant..."
checks['ant'] = isCmdAvailable('ant') && dirExists('/opt/homebrew/opt/ant')
if (!checks['ant']) {
    log "  ❌ Ant NOT found - will install"
    recommendations << "Apache Ant will be installed"
} else {
    def version = getCmdVersion('ant', '-version')
    log "  ✅ Ant found: ${version}"
    
    // Check ANT_HOME
    def antHome = env['ANT_HOME']
    def expectedAntHome = "/opt/homebrew/opt/ant/libexec"
    if (!antHome) {
        log "  ⚠️  ANT_HOME not set"
    } else if (!antHome.contains('ant')) {
        log "  ⚠️  ANT_HOME may be incorrect: ${antHome}"
    } else {
        log "  ✅ ANT_HOME set: ${antHome}"
    }
}

//==============================================================================
// Check Groovy
//==============================================================================
log ""
log "Checking Groovy..."
checks['groovy'] = isCmdAvailable('groovy') && dirExists('/opt/homebrew/opt/groovy')
if (!checks['groovy']) {
    log "  ❌ Groovy NOT found - will install"
    recommendations << "Groovy will be installed"
} else {
    def version = getCmdVersion('groovy', '--version')
    log "  ✅ Groovy found: ${version}"
    
    // Check GROOVY_HOME
    def groovyHome = env['GROOVY_HOME']
    if (!groovyHome) {
        log "  ⚠️  GROOVY_HOME not set"
    } else {
        log "  ✅ GROOVY_HOME set: ${groovyHome}"
    }
}

//==============================================================================
// Check Node.js
//==============================================================================
log ""
log "Checking Node.js..."
checks['node'] = isCmdAvailable('node')
if (!checks['node']) {
    log "  ❌ Node.js NOT found - will install"
    def nodeVersion = props.getProperty('NODE_VERSION', 'latest')
    recommendations << "Node.js ${nodeVersion} will be installed"
} else {
    def version = getCmdVersion('node', '-v')
    log "  ✅ Node.js found: ${version}"
    
    // Check npm
    if (isCmdAvailable('npm')) {
        def npmVersion = getCmdVersion('npm', '-v')
        log "  ✅ npm found: v${npmVersion}"
    } else {
        log "  ⚠️  npm not found (should come with Node.js)"
    }
}

//==============================================================================
// Check Gradle
//==============================================================================
log ""
log "Checking Gradle..."
checks['gradle'] = isCmdAvailable('gradle')
if (!checks['gradle']) {
    if (props.getProperty('INSTALL_GRADLE', 'true') == 'true') {
        log "  ❌ Gradle NOT found - will install"
        recommendations << "Gradle will be installed"
    } else {
        log "  ⚠️  Gradle NOT found (installation disabled)"
    }
} else {
    def version = getCmdVersion('gradle', '-v')
    log "  ✅ Gradle found: ${version}"
}

//==============================================================================
// Check Xcode
//==============================================================================
log ""
log "Checking Xcode..."
checks['xcode'] = isCmdAvailable('xcodebuild')
if (!checks['xcode']) {
    log "  ⚠️  Xcode Command Line Tools NOT found"
    log "     Xcode CLI tools will be installed"
    recommendations << "Xcode Command Line Tools installation required"
} else {
    def xcodeVersion = getCmdVersion('xcodebuild', '-version')
    log "  ✅ Xcode found: ${xcodeVersion}"
    
    def requiredVersion = props.getProperty('REQUIRED_XCODE_VERSION', '')
    if (requiredVersion && !xcodeVersion.contains(requiredVersion)) {
        log "  ⚠️  Version mismatch - Expected: ${requiredVersion}"
        recommendations << "Consider updating to Xcode ${requiredVersion}"
    }
}

//==============================================================================
// Check CocoaPods
//==============================================================================
log ""
log "Checking CocoaPods..."
checks['cocoapods'] = isCmdAvailable('pod')
if (!checks['cocoapods']) {
    if (props.getProperty('INSTALL_COCOAPODS', 'true') == 'true') {
        log "  ❌ CocoaPods NOT found - will install"
        recommendations << "CocoaPods will be installed"
    } else {
        log "  ⚠️  CocoaPods NOT found (installation disabled)"
    }
} else {
    def version = getCmdVersion('pod', '--version')
    log "  ✅ CocoaPods found: ${version}"
}

//==============================================================================
// Check Watchman
//==============================================================================
log ""
log "Checking Watchman..."
checks['watchman'] = isCmdAvailable('watchman')
if (!checks['watchman']) {
    if (props.getProperty('INSTALL_WATCHMAN', 'true') == 'true') {
        log "  ❌ Watchman NOT found - will install"
        recommendations << "Watchman will be installed"
    }
} else {
    log "  ✅ Watchman found"
}

//==============================================================================
// Check React Native CLI
//==============================================================================
log ""
log "Checking React Native CLI..."
checks['react-native'] = isCmdAvailable('react-native')
if (!checks['react-native']) {
    if (props.getProperty('INSTALL_REACT_NATIVE_CLI', 'true') == 'true') {
        log "  ⚠️  React Native CLI NOT found - will install after Node.js"
    }
} else {
    log "  ✅ React Native CLI found"
}

//==============================================================================
// Check Yarn
//==============================================================================
log ""
log "Checking Yarn..."
checks['yarn'] = isCmdAvailable('yarn')
if (!checks['yarn']) {
    if (props.getProperty('INSTALL_YARN', 'true') == 'true') {
        log "  ⚠️  Yarn NOT found - will install after Node.js"
    }
} else {
    def version = getCmdVersion('yarn', '-v')
    log "  ✅ Yarn found: ${version}"
}

//==============================================================================
// Check Flutter
//==============================================================================
log ""
log "Checking Flutter..."
checks['flutter'] = isCmdAvailable('flutter') || dirExists('/opt/homebrew/Caskroom/flutter')
if (!checks['flutter']) {
    if (props.getProperty('INSTALL_FLUTTER', 'false') == 'true') {
        log "  ❌ Flutter NOT found - will install"
        recommendations << "Flutter will be installed"
    } else {
        log "  ⚠️  Flutter NOT found (installation disabled)"
    }
} else {
    if (isCmdAvailable('flutter')) {
        def version = getCmdVersion('flutter', '--version')
        log "  ✅ Flutter found: ${version}"
    } else {
        log "  ✅ Flutter directory found (may need PATH update)"
    }
}

//==============================================================================
// Check Android Studio
//==============================================================================
log ""
log "Checking Android Studio..."
def androidStudioPath = "/Applications/Android Studio.app"
checks['android-studio'] = new File(androidStudioPath).exists()
if (!checks['android-studio']) {
    if (props.getProperty('INSTALL_ANDROID_STUDIO', 'true') == 'true') {
        log "  ❌ Android Studio NOT found - will install"
        recommendations << "Android Studio will be installed (manual SDK setup required)"
    }
} else {
    log "  ✅ Android Studio found"
    
    // Check for Android SDK
    def androidHome = env['ANDROID_HOME'] ?: System.getProperty('user.home') + '/Library/Android/sdk'
    if (dirExists(androidHome)) {
        log "  ✅ Android SDK found at: ${androidHome}"
    } else {
        log "  ⚠️  Android SDK not found - configure via Android Studio"
    }
}

//==============================================================================
// Check /etc/profile
//==============================================================================
log ""
log "Checking /etc/profile..."
def profileFile = new File('/etc/profile')
if (profileFile.exists()) {
    def content = profileFile.text
    
    // Check for problematic patterns
    def issues = []
    
    // Count PATH exports
    def pathExports = content.findAll(/export PATH=/).size()
    if (pathExports > 3) {
        issues << "Multiple PATH exports detected (${pathExports} found, may cause conflicts)"
    }
    
    // Check for empty PATH entries
    if (content.contains('export PATH=":')) {
        issues << "Empty PATH entry detected"
    }
    
    // Check for balanced if/fi statements
    def fiCount = content.findAll(/\bfi\b/).size()
    def ifCount = content.findAll(/\bif\s*\[/).size()
    if (fiCount > ifCount) {
        issues << "Orphaned 'fi' statements detected (${fiCount} fi vs ${ifCount} if)"
    }
    
    // Check for duplicate JAVA_HOME exports
    def javaHomeExports = content.findAll(/export JAVA_HOME=/).size()
    if (javaHomeExports > 1) {
        issues << "Multiple JAVA_HOME exports detected (${javaHomeExports} found)"
    }
    
    if (issues) {
        log "  ⚠️  Profile issues detected:"
        issues.each { issue -> log "     - ${issue}" }
        log "     Profile will be cleaned and rebuilt"
        recommendations << "/etc/profile will be cleaned and regenerated"
    } else {
        log "  ✅ /etc/profile appears healthy"
    }
} else {
    log "  ⚠️  /etc/profile not found - will be created"
    recommendations << "/etc/profile will be created"
}

//==============================================================================
// Summary
//==============================================================================
log ""
log "="*70
log "Validation Summary"
log "="*70

def criticalTools = ['homebrew', 'java', 'ant', 'groovy', 'node']
def optionalTools = ['gradle', 'cocoapods', 'watchman', 'flutter', 'android-studio']

log ""
log "Critical Tools:"
criticalTools.each { tool ->
    def status = checks[tool] ? '✅' : '❌'
    log "  ${status} ${tool}"
}

log ""
log "Optional Tools:"
optionalTools.each { tool ->
    def status = checks[tool] ? '✅' : '⚠️ '
    log "  ${status} ${tool}"
}

log ""
if (recommendations) {
    log "Recommended Actions:"
    recommendations.each { rec -> log "  • ${rec}" }
} else {
    log "✅ All configured tools are present"
}

log ""

// Check if critical tools are missing
def missingCritical = criticalTools.findAll { !checks[it] }
if (missingCritical) {
    log "⚠️  Missing critical tools: ${missingCritical.join(', ')}"
    log "   Installation will proceed to install missing components"
} else {
    log "✅ All critical development tools are present"
}

//==============================================================================
// Write evaluated properties (optional - for debugging)
//==============================================================================
try {
    def originalFile = new File(propsFile)
    def evaluatedFile = new File(originalFile.parentFile, "mac_setup.properties.evaluated")
    
    // Add validation results to properties
    props.setProperty('VALIDATION_TIMESTAMP', new Date().toString())
    props.setProperty('VALIDATION_HOMEBREW_FOUND', checks['homebrew'].toString())
    props.setProperty('VALIDATION_JAVA_FOUND', checks['java'].toString())
    props.setProperty('VALIDATION_ANT_FOUND', checks['ant'].toString())
    props.setProperty('VALIDATION_GROOVY_FOUND', checks['groovy'].toString())
    props.setProperty('VALIDATION_NODE_FOUND', checks['node'].toString())
    props.setProperty('VALIDATION_GRADLE_FOUND', checks['gradle'].toString())
    props.setProperty('VALIDATION_XCODE_FOUND', checks['xcode'].toString())
    
    evaluatedFile.withWriter('UTF-8') { w ->
        props.store(w, "Evaluated properties with validation results at ${new Date()}")
    }
    log "📝 Evaluated properties saved to: ${evaluatedFile.absolutePath}"
} catch (Exception e) {
    log "⚠️  Could not write evaluated properties: ${e.message}"
}

log ""
log "="*70
log "Validation Complete - Proceeding to Installation"
log "="*70
log ""

return checks
