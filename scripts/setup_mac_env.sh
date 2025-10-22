#!/bin/bash
# Framework-integrated macOS Environment Setup Script
# Designed to work with Ant framework and properties file
# Reads configuration from properties file passed as argument

# DO NOT RUN WITH SUDO - Script will request sudo only when needed

#==============================================================================
# Configuration from Properties File
#==============================================================================
PROPS_FILE="$1"

if [ -z "$PROPS_FILE" ] || [ ! -f "$PROPS_FILE" ]; then
    echo "❌ Usage: $0 <path_to_properties_file>"
    echo "❌ Properties file not found: $PROPS_FILE"
    exit 1
fi

# Parse properties file (Java properties format)
parse_property() {
    local key="$1"
    local default="$2"
    local value=$(grep "^${key}=" "$PROPS_FILE" 2>/dev/null | cut -d'=' -f2- | xargs)
    echo "${value:-$default}"
}

# Load configuration
INSTALL_HOMEBREW=$(parse_property "INSTALL_HOMEBREW" "true")
INSTALL_XCODE_CLI=$(parse_property "INSTALL_XCODE_CLI" "true")
INSTALL_JAVA=$(parse_property "INSTALL_JAVA" "true")
JAVA_VERSION=$(parse_property "JAVA_VERSION" "17")
INSTALL_ANT=$(parse_property "INSTALL_ANT" "true")
INSTALL_GROOVY=$(parse_property "INSTALL_GROOVY" "true")
INSTALL_COCOAPODS=$(parse_property "INSTALL_COCOAPODS" "true")
INSTALL_GRADLE=$(parse_property "INSTALL_GRADLE" "true")
INSTALL_FLUTTER=$(parse_property "INSTALL_FLUTTER" "false")
INSTALL_NODE=$(parse_property "INSTALL_NODE" "true")
NODE_VERSION=$(parse_property "NODE_VERSION" "20")
INSTALL_WATCHMAN=$(parse_property "INSTALL_WATCHMAN" "true")
INSTALL_ANDROID_STUDIO=$(parse_property "INSTALL_ANDROID_STUDIO" "true")
INSTALL_REACT_NATIVE_CLI=$(parse_property "INSTALL_REACT_NATIVE_CLI" "true")
INSTALL_IOS_DEPLOY=$(parse_property "INSTALL_IOS_DEPLOY" "true")
INSTALL_YARN=$(parse_property "INSTALL_YARN" "true")
INSTALL_CAPACITOR=$(parse_property "INSTALL_CAPACITOR" "false")

NONINTERACTIVE=$(parse_property "NONINTERACTIVE" "false")
DRY_RUN=$(parse_property "DRY_RUN" "false")
FORCE_UPDATE=$(parse_property "FORCE_UPDATE" "false")
LOG_DIR=$(parse_property "LOG_DIR" "logs")
REQUIRED_XCODE_VERSION=$(parse_property "REQUIRED_XCODE_VERSION" "16.3")

# Environment variables from properties
JAVA_HOME_DEFAULT=$(parse_property "JAVA_HOME_DEFAULT" "/opt/homebrew/opt/openjdk@17")
ANT_HOME_DEFAULT=$(parse_property "ANT_HOME_DEFAULT" "/opt/homebrew/opt/ant")
GROOVY_HOME_DEFAULT=$(parse_property "GROOVY_HOME_DEFAULT" "/opt/homebrew/opt/groovy")

PROFILE_FILE="/etc/profile"
PROFILE_BACKUP="/etc/profile.backup.$(date +%Y%m%d_%H%M%S)"

#==============================================================================
# Check if running as root
#==============================================================================
if [ "$EUID" -eq 0 ]; then
    echo "❌ ERROR: Please do NOT run this script with sudo!"
    echo "❌ The script will request sudo privileges only when needed."
    echo "❌ Run it as: ./setup_mac_env.sh <properties_file>"
    exit 1
fi

#==============================================================================
# Logging Setup
#==============================================================================
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/setup_$(date +%Y%m%d_%H%M%S).log"

# Dual output: console and log file
exec > >(tee -a "$LOG_FILE")
exec 2>&1

log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $1"
}

log_success() {
    echo "✅ $1"
}

log_warning() {
    echo "⚠️  $1"
}

log_error() {
    echo "❌ $1"
}

handle_error() {
    log_error "Error occurred in: $1"
    
    if [ "$NONINTERACTIVE" = "true" ]; then
        log "Non-interactive mode: exiting on error"
        exit 1
    fi
    
    read -p "Do you want to continue anyway? (y/n): " choice
    if [[ "$choice" != "y" ]]; then
        log "Exiting setup."
        exit 1
    fi
}

run_step() {
    local step_name="$1"
    local command="$2"
    
    log "▶️  $step_name"
    
    if [ "$DRY_RUN" = "true" ]; then
        log "🔍 [DRY RUN] Would execute: $command"
        return 0
    fi
    
    if eval "$command"; then
        log_success "Done: $step_name"
        return 0
    else
        handle_error "$step_name"
        return 1
    fi
}

#==============================================================================
# PATH Management Functions
#==============================================================================

clean_profile() {
    log "Backing up /etc/profile to $PROFILE_BACKUP"
    sudo cp "$PROFILE_FILE" "$PROFILE_BACKUP"
    
    log "Cleaning /etc/profile..."
    
    sudo tee "$PROFILE_FILE" > /dev/null << 'EOF'
# System-wide profile for interactive shells

# Setup user specific overrides for this in ~/.zprofile or ~/.bash_profile

if [ -x /usr/libexec/path_helper ]; then
    eval "$(/usr/libexec/path_helper -s)"
fi

EOF
    
    log_success "Profile cleaned"
}

finalize_path() {
    log "Finalizing system-wide PATH configuration..."
    
    sudo sed -i.bak '/# DEV_ENV_PATH_START/,/# DEV_ENV_PATH_END/d' "$PROFILE_FILE"
    
    sudo tee -a "$PROFILE_FILE" > /dev/null << 'EOF'

# DEV_ENV_PATH_START - Development Environment Paths
# Homebrew
if [ -d "/opt/homebrew/bin" ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
fi

# Java
if [ -d "/opt/homebrew/opt/openjdk@17" ]; then
    export JAVA_HOME="/opt/homebrew/opt/openjdk@17"
    export PATH="$JAVA_HOME/bin:$PATH"
fi

# Ant
if [ -d "/opt/homebrew/opt/ant" ]; then
    export ANT_HOME="/opt/homebrew/opt/ant/libexec"
    export PATH="$ANT_HOME/bin:$PATH"
fi

# Groovy
if [ -d "/opt/homebrew/opt/groovy" ]; then
    export GROOVY_HOME="/opt/homebrew/opt/groovy/libexec"
    export PATH="$GROOVY_HOME/bin:$PATH"
fi

# Gradle
if [ -d "/opt/homebrew/opt/gradle" ]; then
    export GRADLE_HOME="/opt/homebrew/opt/gradle"
    export PATH="$GRADLE_HOME/bin:$PATH"
fi

# Node.js global packages
if command -v npm &>/dev/null; then
    NPM_PREFIX=$(npm config get prefix 2>/dev/null || echo "$HOME/.npm-global")
    export PATH="$NPM_PREFIX/bin:$PATH"
fi

# Ruby (for CocoaPods)
if [ -d "/opt/homebrew/opt/ruby" ]; then
    export PATH="/opt/homebrew/opt/ruby/bin:$PATH"
    if [ -d "/opt/homebrew/lib/ruby/gems" ]; then
        LATEST_RUBY_GEMS=$(ls -1 /opt/homebrew/lib/ruby/gems | sort -V | tail -n 1)
        if [ -n "$LATEST_RUBY_GEMS" ]; then
            export PATH="/opt/homebrew/lib/ruby/gems/$LATEST_RUBY_GEMS/bin:$PATH"
        fi
    fi
fi

# Flutter (if installed)
if [ -d "/opt/homebrew/Caskroom/flutter" ]; then
    FLUTTER_PATH=$(find /opt/homebrew/Caskroom/flutter -name "flutter" -type d -path "*/bin" 2>/dev/null | head -n 1)
    if [ -n "$FLUTTER_PATH" ]; then
        export PATH="$PATH:$FLUTTER_PATH"
    fi
fi

# Android SDK (if installed via Android Studio)
if [ -d "$HOME/Library/Android/sdk" ]; then
    export ANDROID_HOME="$HOME/Library/Android/sdk"
    export PATH="$PATH:$ANDROID_HOME/emulator:$ANDROID_HOME/platform-tools:$ANDROID_HOME/tools:$ANDROID_HOME/tools/bin"
fi
# DEV_ENV_PATH_END

EOF
    
    log_success "PATH configuration finalized"
}

reload_profile() {
    log "Reloading profile in current session..."
    source "$PROFILE_FILE" 2>/dev/null || true
    
    if [ -x /opt/homebrew/bin/brew ]; then
        eval "$(/opt/homebrew/bin/brew shellenv)"
    fi
}

#==============================================================================
# Installation Functions
#==============================================================================

install_homebrew() {
    if [ "$INSTALL_HOMEBREW" != "true" ]; then
        log "Skipping Homebrew (disabled in config)"
        return 0
    fi
    
    if command -v brew &>/dev/null; then
        log_success "Homebrew already installed: $(brew --version | head -n 1)"
        
        if [ "$FORCE_UPDATE" = "true" ]; then
            run_step "Updating Homebrew" "brew update"
        else
            log_warning "Skipping brew update (set FORCE_UPDATE=true to enable)"
        fi
        return 0
    fi
    
    run_step "Installing Homebrew" '/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
    eval "$(/opt/homebrew/bin/brew shellenv)"
}

install_xcode_tools() {
    if [ "$INSTALL_XCODE_CLI" != "true" ]; then
        log "Skipping Xcode CLI Tools (disabled in config)"
        return 0
    fi
    
    if xcode-select -p &>/dev/null; then
        log_success "Xcode Command Line Tools already installed"
        return 0
    fi
    
    log "Installing Xcode Command Line Tools..."
    xcode-select --install 2>/dev/null || true
    
    if [ "$NONINTERACTIVE" != "true" ]; then
        log_warning "Please complete the Xcode CLI tools installation dialog"
        read -p "Press Enter after installation completes..."
    fi
}

install_java() {
    if [ "$INSTALL_JAVA" != "true" ]; then
        log "Skipping Java (disabled in config)"
        return 0
    fi
    
    if [ -d "/opt/homebrew/opt/openjdk@$JAVA_VERSION" ]; then
        log_success "Java OpenJDK $JAVA_VERSION already installed"
        
        local java_path="/opt/homebrew/opt/openjdk@$JAVA_VERSION"
        if [ ! -L "/Library/Java/JavaVirtualMachines/openjdk-$JAVA_VERSION.jdk" ]; then
            log "Creating Java symlink..."
            sudo ln -sfn "$java_path/libexec/openjdk.jdk" "/Library/Java/JavaVirtualMachines/openjdk-$JAVA_VERSION.jdk"
        fi
        return 0
    fi
    
    run_step "Installing Java OpenJDK $JAVA_VERSION" "brew install openjdk@$JAVA_VERSION"
    
    local java_path="/opt/homebrew/opt/openjdk@$JAVA_VERSION"
    if [ -d "$java_path" ]; then
        sudo ln -sfn "$java_path/libexec/openjdk.jdk" "/Library/Java/JavaVirtualMachines/openjdk-$JAVA_VERSION.jdk"
        log_success "Java symlink created"
    fi
}

install_ant() {
    if [ "$INSTALL_ANT" != "true" ]; then
        log "Skipping Ant (disabled in config)"
        return 0
    fi
    
    if command -v ant &>/dev/null && [ -d "/opt/homebrew/opt/ant" ]; then
        log_success "Apache Ant already installed: $(ant -version 2>&1 | head -n 1)"
        return 0
    fi
    
    run_step "Installing Apache Ant" "brew install ant"
}

install_groovy() {
    if [ "$INSTALL_GROOVY" != "true" ]; then
        log "Skipping Groovy (disabled in config)"
        return 0
    fi
    
    if command -v groovy &>/dev/null && [ -d "/opt/homebrew/opt/groovy" ]; then
        log_success "Groovy already installed: $(groovy -version 2>&1 | head -n 1)"
        return 0
    fi
    
    run_step "Installing Groovy" "brew install groovy"
}

install_gradle() {
    if [ "$INSTALL_GRADLE" != "true" ]; then
        log "Skipping Gradle (disabled in config)"
        return 0
    fi
    
    if command -v gradle &>/dev/null; then
        log_success "Gradle already installed: $(gradle -v 2>&1 | grep Gradle | head -n 1)"
        return 0
    fi
    
    run_step "Installing Gradle" "brew install gradle"
}

install_cocoapods() {
    if [ "$INSTALL_COCOAPODS" != "true" ]; then
        log "Skipping CocoaPods (disabled in config)"
        return 0
    fi
    
    if command -v pod &>/dev/null; then
        log_success "CocoaPods already installed: $(pod --version)"
        return 0
    fi
    
    run_step "Installing CocoaPods" "sudo gem install -n /usr/local/bin cocoapods"
}

install_node() {
    if [ "$INSTALL_NODE" != "true" ]; then
        log "Skipping Node.js (disabled in config)"
        return 0
    fi
    
    if command -v node &>/dev/null; then
        log_success "Node.js already installed: $(node -v)"
        return 0
    fi
    
    if [ -n "$NODE_VERSION" ] && [ "$NODE_VERSION" != "latest" ]; then
        run_step "Installing Node.js v$NODE_VERSION" "brew install node@$NODE_VERSION && brew link --overwrite node@$NODE_VERSION"
    else
        run_step "Installing Node.js (latest)" "brew install node"
    fi
}

install_watchman() {
    if [ "$INSTALL_WATCHMAN" != "true" ]; then
        log "Skipping Watchman (disabled in config)"
        return 0
    fi
    
    if command -v watchman &>/dev/null; then
        log_success "Watchman already installed"
        return 0
    fi
    
    run_step "Installing Watchman" "brew install watchman"
}

install_yarn() {
    if [ "$INSTALL_YARN" != "true" ]; then
        log "Skipping Yarn (disabled in config)"
        return 0
    fi
    
    if command -v yarn &>/dev/null; then
        log_success "Yarn already installed: $(yarn -v)"
        return 0
    fi
    
    run_step "Installing Yarn" "npm install -g yarn"
}

install_react_native_cli() {
    if [ "$INSTALL_REACT_NATIVE_CLI" != "true" ]; then
        log "Skipping React Native CLI (disabled in config)"
        return 0
    fi
    
    if command -v react-native &>/dev/null; then
        log_success "React Native CLI already installed"
        return 0
    fi
    
    run_step "Installing React Native CLI" "npm install -g react-native-cli"
}

install_ios_deploy() {
    if [ "$INSTALL_IOS_DEPLOY" != "true" ]; then
        log "Skipping ios-deploy (disabled in config)"
        return 0
    fi
    
    if command -v ios-deploy &>/dev/null; then
        log_success "ios-deploy already installed"
        return 0
    fi
    
    run_step "Installing ios-deploy" "npm install -g ios-deploy"
}

install_capacitor() {
    if [ "$INSTALL_CAPACITOR" != "true" ]; then
        log "Skipping Capacitor (disabled in config)"
        return 0
    fi
    
    if npx cap --version &>/dev/null 2>&1; then
        log_success "Capacitor already installed"
        return 0
    fi
    
    run_step "Installing Capacitor CLI" "npm install -g @capacitor/cli"
}

install_flutter() {
    if [ "$INSTALL_FLUTTER" != "true" ]; then
        log "Skipping Flutter (disabled in config)"
        return 0
    fi
    
    if command -v flutter &>/dev/null || [ -d "/opt/homebrew/Caskroom/flutter" ]; then
        log_success "Flutter already installed"
        return 0
    fi
    
    run_step "Installing Flutter" "brew install --cask flutter"
    log_warning "After installation, run: flutter doctor"
}

install_android_studio() {
    if [ "$INSTALL_ANDROID_STUDIO" != "true" ]; then
        log "Skipping Android Studio (disabled in config)"
        return 0
    fi
    
    if [ -d "/Applications/Android Studio.app" ]; then
        log_success "Android Studio already installed"
        return 0
    fi
    
    run_step "Installing Android Studio" "brew install --cask android-studio"
    log_warning "Open Android Studio and complete SDK setup"
}

verify_xcode() {
    if ! command -v xcodebuild &>/dev/null; then
        log_warning "Xcode not found"
        
        if [ "$NONINTERACTIVE" != "true" ]; then
            echo ""
            echo "⚠️  Xcode $REQUIRED_XCODE_VERSION must be installed manually:"
            echo "1. Download from: https://developer.apple.com/download/all/?q=xcode"
            echo "2. Extract and move to /Applications"
            echo "3. Run: sudo xcode-select -s /Applications/Xcode.app"
            echo "4. Run: sudo xcodebuild -license accept"
            echo ""
            read -p "Press Enter to continue..."
        fi
        return 1
    fi
    
    local xcode_version=$(xcodebuild -version 2>/dev/null | grep "Xcode" | awk '{print $2}')
    log_success "Xcode installed: $xcode_version"
    
    if [ -n "$REQUIRED_XCODE_VERSION" ] && [[ "$xcode_version" != "$REQUIRED_XCODE_VERSION"* ]]; then
        log_warning "Expected Xcode $REQUIRED_XCODE_VERSION, found: $xcode_version"
    fi
}

#==============================================================================
# Verification
#==============================================================================

verify_installation() {
    log "🔍 Verifying installations..."
    echo ""
    
    check_tool() {
        local tool="$1"
        local version_cmd="$2"
        
        if command -v "$tool" &>/dev/null; then
            local version=$($version_cmd 2>&1 | head -n 1)
            echo "✅ $tool: $version"
        else
            echo "⚠️  $tool: NOT FOUND (will be available after terminal restart)"
        fi
    }
    
    [ "$INSTALL_HOMEBREW" = "true" ] && check_tool "brew" "brew --version"
    [ "$INSTALL_JAVA" = "true" ] && check_tool "java" "java -version"
    [ "$INSTALL_ANT" = "true" ] && check_tool "ant" "ant -version"
    [ "$INSTALL_GROOVY" = "true" ] && check_tool "groovy" "groovy -version"
    [ "$INSTALL_GRADLE" = "true" ] && check_tool "gradle" "gradle -v"
    [ "$INSTALL_NODE" = "true" ] && check_tool "node" "node -v"
    [ "$INSTALL_NODE" = "true" ] && check_tool "npm" "npm -v"
    [ "$INSTALL_YARN" = "true" ] && check_tool "yarn" "yarn -v"
    [ "$INSTALL_COCOAPODS" = "true" ] && check_tool "pod" "pod --version"
    [ "$INSTALL_WATCHMAN" = "true" ] && check_tool "watchman" "watchman -v"
    [ "$INSTALL_REACT_NATIVE_CLI" = "true" ] && check_tool "react-native" "react-native -v"
    [ "$INSTALL_IOS_DEPLOY" = "true" ] && check_tool "ios-deploy" "ios-deploy -V"
    [ "$INSTALL_FLUTTER" = "true" ] && command -v flutter &>/dev/null && check_tool "flutter" "flutter --version"
    
    echo ""
    log "Environment Variables:"
    echo "JAVA_HOME: ${JAVA_HOME:-NOT SET}"
    echo "ANT_HOME: ${ANT_HOME:-NOT SET}"
    echo "GROOVY_HOME: ${GROOVY_HOME:-NOT SET}"
    echo ""
}

#==============================================================================
# Main Installation Flow
#==============================================================================

main() {
    log "🚀 Starting macOS Development Environment Setup"
    log "Configuration file: $PROPS_FILE"
    log "Log file: $LOG_FILE"
    log "Dry run: $DRY_RUN"
    log "Non-interactive: $NONINTERACTIVE"
    echo ""
    
    if [ "$DRY_RUN" = "true" ]; then
        log_warning "DRY RUN MODE - No actual changes will be made"
        echo ""
    fi
    
    # Test sudo access (unless dry run)
    if [ "$DRY_RUN" != "true" ]; then
        if ! sudo -v; then
            log_error "Failed to obtain sudo access"
            exit 1
        fi
        
        # Keep sudo alive
        while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &
    fi
    
    log "Step 1: Clean and prepare /etc/profile"
    clean_profile
    echo ""
    
    log "Step 2: Install Homebrew"
    install_homebrew
    reload_profile
    echo ""
    
    log "Step 3: Install Development Tools"
    install_xcode_tools
    install_java
    install_ant
    install_groovy
    install_gradle
    install_cocoapods
    echo ""
    
    log "Step 4: Install Node.js Ecosystem"
    install_node
    install_watchman
    reload_profile
    install_yarn
    install_react_native_cli
    install_ios_deploy
    install_capacitor
    echo ""
    
    log "Step 5: Install Mobile Development Tools"
    install_flutter
    install_android_studio
    echo ""
    
    log "Step 6: Finalize PATH Configuration"
    finalize_path
    echo ""
    
    log "Step 7: Verify Xcode"
    verify_xcode
    echo ""
    
    log "Step 8: Final Verification"
    source "$PROFILE_FILE" 2>/dev/null || true
    verify_installation
    
    echo ""
    log_success "🎉 macOS Environment Setup Complete!"
    echo ""
    echo "📋 Next Steps:"
    echo "1. ⚠️  IMPORTANT: Close and reopen your terminal"
    echo "2. Verify tools: java -version, ant -version, node -v"
    echo "3. Open Android Studio and complete SDK setup"
    [ "$INSTALL_FLUTTER" = "true" ] && echo "4. Run: flutter doctor"
    echo ""
    echo "📁 Log file: $LOG_FILE"
    echo "📁 Profile backup: $PROFILE_BACKUP"
    echo ""
}

main
