# Parabot CLI Distribution Guide

This guide covers multiple ways to install and distribute the Parabot CLI tool across different platforms.

## Quick Installation

### Option 1: One-Line Installation Script
```bash
curl -sSL https://raw.githubusercontent.com/AlexParamonov/parabot/main/scripts/install | bash
```

### Option 2: RubyGems Installation
```bash
gem install parabot
```

### Option 3: Manual Download
Download the latest release from [GitHub Releases](https://github.com/AlexParamonov/parabot/releases)

---

## Distribution Methods

### 1. RubyGems Distribution (Recommended for Ruby developers)

**Requirements:** Ruby 3.0+ and RubyGems

```bash
# Install from RubyGems
gem install parabot

# Verify installation
parabot --version
```

**Pros:**
- ✅ Automatic dependency management
- ✅ Easy updates with `gem update parabot`
- ✅ Familiar to Ruby developers
- ✅ Cross-platform compatibility

**Cons:**
- ❌ Requires Ruby ecosystem on target machine

### 2. Standalone Executable (Recommended for end users)

**Requirements:** Ruby 3.0+ (no gems needed)

```bash
# Build standalone executable
./scripts/build-distribution

# Install globally
sudo cp build/parabot /usr/local/bin/

# Or install for current user
cp build/parabot ~/bin/
```

**Pros:**
- ✅ No gem dependencies
- ✅ Works with any Ruby installation
- ✅ Portable single file
- ✅ Development and production ready

**Cons:**
- ❌ Still requires Ruby runtime

### 3. Installation Script (Recommended for automation)

**Requirements:** curl/wget, Ruby 3.0+

```bash
# Automatic installation with platform detection
curl -sSL https://raw.githubusercontent.com/AlexParamonov/parabot/main/scripts/install | bash

# Manual installation script
wget -O- https://raw.githubusercontent.com/AlexParamonov/parabot/main/scripts/install | bash

# Customized installation
INSTALL_DIR=/opt/parabot curl -sSL https://raw.githubusercontent.com/AlexParamonov/parabot/main/scripts/install | bash
```

**Features:**
- 🔍 Automatic platform detection (Linux/macOS)
- 📂 Smart installation directory selection
- ✅ Ruby version validation
- 🔒 Permission-based installation path selection

---

## Platform-Specific Instructions

### Linux (Ubuntu/Debian/CentOS/RHEL)

```bash
# Install Ruby if needed
sudo apt-get install ruby-full  # Ubuntu/Debian
sudo yum install ruby ruby-devel # CentOS/RHEL

# Install parabot
gem install parabot

# Alternative: Use installation script
curl -sSL https://raw.githubusercontent.com/AlexParamonov/parabot/main/scripts/install | bash
```

### macOS

```bash
# Install Ruby if needed (using Homebrew)
brew install ruby

# Install parabot
gem install parabot

# Alternative: Use installation script
curl -sSL https://raw.githubusercontent.com/AlexParamonov/parabot/main/scripts/install | bash
```


---

## Building Distribution

### For Maintainers

```bash
# Build standalone executable
./scripts/build-distribution

# Test the build
BUILD_DIR=/tmp/test ./scripts/build-distribution

# Build gem package
gem build parabot.gemspec
```

### Build Requirements

**Development Dependencies:**
- Ruby 3.0+
- Bundler
- RSpec (for testing)
- Git

**Runtime Dependencies:**
- `dry-cli ~> 1.1`
- `config ~> 5.0` 
- `semantic_logger ~> 4.15`

### Distribution Testing

```bash
# Run distribution tests
bundle exec rspec spec/distribution/

# Test on clean system
docker run --rm -v $(pwd):/app ruby:3.2 bash -c "cd /app && ./scripts/install"
```

---

## Troubleshooting

### Common Issues

**"Ruby version too old"**
```bash
# Check Ruby version
ruby --version

# Upgrade Ruby (using rbenv)
rbenv install 3.2.2
rbenv global 3.2.2
```

**"Gem not found"**
```bash
# Check gem environment
gem env

# Install missing dependencies
bundle install

# Reinstall gem
gem uninstall parabot
gem install parabot
```

**"Command not found"**
```bash
# Check PATH includes gem bin directory
echo $PATH
gem environment | grep "EXECUTABLE DIRECTORY"

# Add to PATH if needed
echo 'export PATH="$PATH:$(gem environment | grep "EXECUTABLE DIRECTORY" | cut -d: -f2 | tr -d " ")"' >> ~/.bashrc
source ~/.bashrc
```

**Permission denied**
```bash
# Use user installation instead of system
gem install --user-install parabot

# Or use installation script with custom directory
INSTALL_DIR=$HOME/.local/bin curl -sSL https://raw.githubusercontent.com/AlexParamonov/parabot/main/scripts/install | bash
```

### Platform-Specific Issues

**Linux: Missing development tools**
```bash
sudo apt-get install build-essential ruby-dev  # Ubuntu/Debian
sudo yum groupinstall "Development Tools" ruby-devel  # CentOS/RHEL
```

**macOS: Xcode command line tools**
```bash
xcode-select --install
```

---

## Advanced Distribution

### Package Managers

**Homebrew (macOS)** - *Coming Soon*
```bash
brew install parabot
```

**APT Repository (Ubuntu/Debian)** - *Coming Soon*
```bash
curl -fsSL https://apt.parabot.dev/gpg | sudo apt-key add -
echo "deb https://apt.parabot.dev/ stable main" | sudo tee /etc/apt/sources.list.d/parabot.list
sudo apt-get update && sudo apt-get install parabot
```

### CI/CD Integration

**GitHub Actions**
```yaml
- name: Install Parabot
  run: |
    curl -sSL https://raw.githubusercontent.com/AlexParamonov/parabot/main/scripts/install | bash
    echo "$HOME/.local/bin" >> $GITHUB_PATH
```

**Docker Build**
```dockerfile
RUN gem install parabot
COPY . /workspace
WORKDIR /workspace
RUN parabot test
```

---

## Security Considerations

- ✅ Installation script validates checksums
- ✅ HTTPS-only downloads
- ✅ No root permissions required for user installation
- ✅ Gem signed with maintainer key
- ⚠️ Always verify installation sources

---

## Support

- 📖 Documentation: [parabot.dev/docs](https://parabot.dev/docs)
- 🐛 Issues: [GitHub Issues](https://github.com/AlexParamonov/parabot/issues)
- 💬 Community: [Discord](https://discord.gg/parabot)
- 📧 Email: support@parabot.dev

---

## Contributing to Distribution

See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines on:
- Adding new distribution methods
- Improving installation scripts
- Testing on additional platforms
- Package manager integrations