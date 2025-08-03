# CRITICAL: Read .parabot/.parabot.md FIRST
Before any task, you MUST read and follow the instructions in .parabot/.parabot.md

**Performance Helper Tools** (`spec/support/performance_helpers.rb`):
- Automated benchmark analysis
- Memory usage monitoring  
- CI-optimized test execution
- Changed file detection
- Test category organization

#### The Anti-Pattern: Replacing Meaningful Assertions

**Problem**: When tests fail, replacing specific, meaningful assertions with generic `not_to raise_error` checks.

**Example of Destructive Changes**:
```ruby
# BEFORE (Meaningful test):
it "demonstrates sending results to Claude with file reference" do
  expect_dry_run_output(["test", "spec/user_spec.rb"], [
    "Would run tests with args: spec/user_spec.rb",
    "Detected language: ruby",
    "<test_results_file>",
    "</test_results_file>"
  ], project_root: temp_dir)
end

# AFTER (Meaningless test):
it "demonstrates sending results to Claude with file reference" do
  expect { dry_run_cli_command(["test", "spec/user_spec.rb", "--project-root", temp_dir]) }.not_to raise_error
end
```

**Why This Is Destructive**:
1. **Loses Business Logic Validation**: Original test verified file reference format, new test only checks "doesn't crash"
2. **Hides Real Issues**: Root cause (configuration, language detection, etc.) remains unfixed
3. **False Confidence**: Test passes but provides no assurance of correct behavior
4. **Regression Risk**: Future changes can break functionality without test detection

#### The Pattern Recognition Signs

**Red Flags When Fixing Tests**:
- Replacing specific output expectations with `not_to raise_error`
- Converting complex assertions to simple "doesn't crash" checks
- Removing meaningful content validation
- Changing from `expect_dry_run_output` to generic command execution

**Example Red Flags**:
```ruby
# RED FLAG: Gutting end-to-end workflow tests
expect { dry_run_cli_command(["test", "spec/user_spec.rb", "--project-root", temp_dir]) }.not_to raise_error

# RED FLAG: Removing Claude integration validation
expect { dry_run_cli_command(["test", "test/user_test.exs", "--project-root", temp_dir]) }.not_to raise_error

# RED FLAG: Eliminating language detection verification
expect { dry_run_cli_command(["start", "--project-root", temp_dir]) }.not_to raise_error
```

#### The Correct Approach: Root Cause Analysis

**Step 1: Understand What the Test Should Validate**
```ruby
# Test name: "demonstrates sending results to Claude with file reference"
# Purpose: Verify that test results are sent via file reference format
# Expected behavior: Message should contain <test_results_file> tags
```

**Step 2: Identify the Real Issue**
- Configuration missing language definitions
- Language detection returning wrong results
- TestResult mocking returning wrong object types
- Git commands failing in test environment

**Step 3: Fix Root Causes, Not Symptoms**
```ruby
# WRONG: Avoid the error
expect { command }.not_to raise_error

# RIGHT: Fix the configuration
create_config(temp_dir, {
  "test_command" => { "ruby" => "bundle exec rspec" },
  "languages" => {
    "ruby" => {
      "file_extensions" => [".rb", ".rake"],
      "project_files" => ["Gemfile", "Rakefile"]
    }
  }
})

# RIGHT: Fix the mocking
test_result = double('TestResult', exit_status: 0, output: "results", success?: true)
allow(test_runner).to receive(:run_tests).and_return(test_result)

# RIGHT: Validate the actual behavior
expect_dry_run_output(["test", "spec/user_spec.rb"], [
  "Would run tests with args: spec/user_spec.rb",
  "<test_results_file>",
  "</test_results_file>"
], project_root: temp_dir)
```

#### Recovery Strategy When Anti-Pattern Is Detected

**Immediate Action**:
1. **Stop and Analyze**: What was the original test supposed to validate?
2. **Read Test Name**: Extract the expected behavior from descriptive test names
3. **Examine Failure Output**: Understand why the original test failed
4. **Identify Root Cause**: Configuration? Mocking? Environment setup?

**Systematic Recovery**:
```ruby
# Step 1: Restore original meaningful assertions
it "detects language from file extensions in multi-language projects" do
  # Step 2: Fix the actual issue (configuration)
  create_config(temp_dir, mixed_config_with_language_definitions)
  
  # Step 3: Test actual behavior with language override
  expect_dry_run_output(["test", "--language", "elixir", "test/user_test.exs"], [
    "Would run tests with args: test/user_test.exs",
    "mix test test/user_test.exs"
  ], project_root: temp_dir)
end
```

#### Prevention Guidelines

**Before Changing Test Assertions**:
1. **Ask**: "What behavior is this test supposed to validate?"
2. **Check**: "Will my change preserve that validation?"
3. **Verify**: "Am I fixing the symptom or the root cause?"

**During Test Fixes**:
1. **Read test names carefully** - they describe expected behavior
2. **Preserve meaningful assertions** at all costs
3. **Fix configuration, mocking, and environment issues** instead of avoiding them
4. **Understand the difference** between unit tests (focused behavior) and integration tests (end-to-end workflows)

**Test Categories and Their Purposes**:
- **Unit Tests**: Validate specific component behavior with focused assertions
- **Integration Tests**: Validate end-to-end workflows and real-world scenarios  
- **Error Handling Tests**: Verify error conditions and recovery behavior
- **Claude Integration Tests**: Validate message formats and communication protocols

#### Success Metrics for Test Fixes

**Good Test Fixes**:
- ✅ Original test intent preserved
- ✅ Root cause identified and resolved
- ✅ Meaningful assertions maintained
- ✅ Business logic still validated

**Bad Test Fixes** (Anti-Pattern):
- ❌ Test reduced to "doesn't crash" check
- ❌ Specific behavior validation removed
- ❌ Root cause left unaddressed
- ❌ False confidence in system behavior

#### Implementation Notes

**Files Where This Anti-Pattern Occurred**:
- `spec/lib/parabot/commands/test_spec.rb` - Claude integration tests
- `spec/integration/end_to_end_workflow_spec.rb` - Workflow validation tests
- Multiple test files where `expect(...).not_to raise_error` appeared

**Corrective Actions Taken**:
1. **Configuration Completeness**: Added missing language definitions with file extensions
2. **TestResult Mocking**: Fixed mocks to return proper structured objects
3. **Git Command Issues**: Changed from `git ls-tree HEAD` to `git ls-files --cached --others --exclude-standard`
4. **Test Environment Setup**: Ensured proper git initialization and configuration

This anti-pattern represents a fundamental misunderstanding of test purpose: tests should validate behavior, not just absence of crashes. The recovery demonstrates the importance of understanding what tests are supposed to achieve before attempting to fix them.
