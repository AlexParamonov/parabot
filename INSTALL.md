# Parabot CLI Installation Guide

The Parabot CLI is a standalone executable that can be distributed to Linux and macOS systems with Ruby installed.

## Requirements

- **Ruby 3.1.0 or higher**
- **tmux** (for Claude AI integration)
- **git** (recommended, but not required)

### Checking Requirements

```bash
# Check Ruby version
ruby --version

# Check if tmux is installed
tmux -V

# Check if git is available
git --version
```

## Installation Methods

### Method 1: System-wide Installation (Recommended)

Install for all users (requires sudo):

```bash
sudo cp build/parabot /usr/local/bin/parabot
```

Verify installation:
```bash
parabot --version
```

### Method 2: User Installation

Install for current user only (requires `~/bin` in PATH):

```bash
# Create ~/bin if it doesn't exist
mkdir -p ~/bin

# Copy executable
cp build/parabot ~/bin/parabot

# Add ~/bin to PATH if not already there
echo 'export PATH="$HOME/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

### Method 3: Direct Usage

Use without installation:

```bash
./build/parabot --help
```

## Verification

Test that all core functionality works:

```bash
# Show help
parabot --help

# Show version
parabot version

# Test basic commands (dry-run mode)
parabot test --dry-run
parabot start --dry-run
parabot --version
parabot list
```

## Configuration

Create a configuration file to customize behavior:

```bash
# Project-specific configuration
echo "commands:" > .parabot.yml
echo "  testhelp: 'help me understand why my tests are failing'" >> .parabot.yml
echo "  review: 'review my recent code changes'" >> .parabot.yml

# Test custom commands
parabot commands
```

## Usage Examples

### Basic Test Running
```bash
# Run all tests
parabot test

# Run specific test files
parabot test spec/user_spec.rb spec/admin_spec.rb

# Run tests with language override
parabot test --language ruby

# Preview what would run (dry-run)
parabot test --dry-run
```

### Claude AI Integration
```bash
# Start Claude session
parabot start

# Check installation
parabot --version

# Send a message to Claude
parabot message "help me debug this test failure"

# Use custom commands (if configured)
parabot testhelp
parabot review
```

### Multi-language Projects
```bash
# Force language detection
parabot test --language ruby
parabot test --language elixir

# Let parabot detect automatically
parabot test test/integration_test.exs  # Detects Elixir
parabot test spec/user_spec.rb          # Detects Ruby
```

## Troubleshooting

### Ruby Version Issues
```bash
# Error: "Parabot requires Ruby 3.1.0 or higher"
# Solution: Update Ruby using rbenv, RVM, or system package manager

# Using rbenv
rbenv install 3.1.0
rbenv global 3.1.0

# Using RVM  
rvm install 3.1.0
rvm use 3.1.0 --default
```

### Permission Issues
```bash
# Error: "Permission denied"
# Solution: Make executable or use sudo

chmod +x ./parabot
# or
sudo cp ./parabot /usr/local/bin/
```

### tmux Integration Issues
```bash
# Error: "tmux: command not found"
# Solution: Install tmux

# Ubuntu/Debian
sudo apt-get install tmux

# macOS with Homebrew
brew install tmux

# CentOS/RHEL
sudo yum install tmux
```

### Configuration Issues
```bash
# Error: "Configuration error: Failed to load configuration"
# Solution: Check YAML syntax

# Validate YAML file
ruby -e "require 'yaml'; puts YAML.load_file('.parabot.yml')"
```

## System Compatibility

### User-specific Configuration
```bash
# Create user config directory
mkdir -p ~/.config/parabot

# User configuration
tee ~/.config/parabot/config.yml << EOF
log_level: debug
language_prompts:
  ruby:
    system_prompt: "Ruby expert focused on Rails best practices"
  elixir:
    system_prompt: "Elixir expert focused on OTP design patterns"
EOF
```

## Distribution Notes

### For Distributors
- The executable is self-contained with embedded dependencies
- No gem installation required on target systems
- Size: ~16KB (very lightweight)
- Dependencies: Only Ruby standard library + system Ruby

### Security Considerations
- Executable uses only standard Ruby libraries
- No network connections except tmux communication
- Configuration files are standard YAML (no code execution)
- All file operations are in current directory or user home

## Support

### Getting Help
```bash
# Show all available commands
parabot --help

# Show available custom commands
parabot commands

# Test with dry-run for debugging
parabot test --dry-run
```

### Common Issues
1. **Ruby version too old**: Update to Ruby 3.1+
2. **tmux not found**: Install tmux package
3. **Permission denied**: Use `chmod +x` or `sudo cp`
4. **Configuration errors**: Validate YAML syntax
5. **Git repository warnings**: Normal when not in a git repo

The Parabot CLI is designed to work smoothly across different environments while providing helpful error messages and warnings when issues occur.
