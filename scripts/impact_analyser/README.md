# QA Impact Analyser

A comprehensive tool for analyzing code changes and generating QA impact reports with Freshrelease integration.

## 🚀 Quick Start

### Prerequisites

1. **Install Cursor CLI**
   ```bash
   curl https://cursor.com/install -fsS | bash
   ```

2. **Install GitHub CLI**
   ```bash
   brew install gh
   ```

3. **Set Environment Variables**
   ```bash
   export FRESH_RELEASE_TOKEN=your_freshrelease_token_here
   export CURSOR_API_KEY=your_cursor_api_key_here
   ```

### Usage Steps

1. **Clone the ITILDesk repository**
   ```bash
   git clone https://github.com/freshdesk/itildesk.git
   ```

2. **Navigate to the repository**
   ```bash
   cd itildesk
   ```

3. **Switch to your feature branch**
   ```bash
   git checkout your-feature-branch
   ```

4. **Update branch with prestaging**
   ```bash
   git pull origin prestaging
   ```

5. **Execute the impact analysis script**
   ```bash
   ./scripts/impact_analyser/get_impact.sh
   ```

6. **View the analysis**
   - Logs are saved to `qa_impact.log`
   - Interactive report available at `http://localhost:3002`

## 📋 What It Does

### Code Analysis
- **Compares current branch** against prestaging
- **Identifies functional changes** that require QA validation
- **Extracts Freshrelease ticket IDs** from PR titles
- **Generates comprehensive impact report**

### Interactive Report
- **Web-based interface** at `http://localhost:3002`
- **Editable testing areas** with rich text editor
- **Direct Freshrelease integration** for posting comments
- **Copy-to-clipboard functionality** for manual posting

## 🔧 Features

### Impact Analysis
- ✅ **Critical Testing Areas** - High-priority functional changes
- ✅ **High Priority Testing** - Important user flows
- ✅ **Medium Priority Testing** - Secondary features
- ✅ **Low Priority Testing** - Minor enhancements

### Testing Scenarios
- ✅ **Detailed test cases** for each impact area
- ✅ **Regression testing** scenarios
- ✅ **Edge cases** and error handling
- ✅ **Integration testing** requirements

### Freshrelease Integration
- ✅ **Automatic ticket detection** from PR titles
- ✅ **Rich text editor** for editing testing areas
- ✅ **One-click posting** to Freshrelease tickets


## 🎯 Usage Examples

### Basic Analysis
```bash
# Run analysis on current branch
./scripts/impact_analyser/get_impact.sh
```

## 🔍 Understanding the Output

### Web Interface (`localhost:3002`)
- **Header Section** - Branch info, file counts, review status
- **Executive Summary** - High-level impact overview
- **Impact Grid** - Categorized testing areas by priority
- **Detailed Scenarios** - Specific test cases and steps
- **Freshrelease Section** - Editable testing areas with posting functionality

## 🚨 Troubleshooting

### Common Issues

1. **"Cursor CLI not found"**
   ```bash
   curl https://cursor.com/install -fsS | bash
   source ~/.bashrc
   ```

2. **"GitHub CLI not authenticated"**
   ```bash
   gh auth login
   ```

3. **"Port 3002 already in use"**
   ```bash
   # Kill existing process
   lsof -ti:3002 | xargs kill -9
   ```

4. **"Freshrelease API error"**
   - Verify `FRESH_RELEASE_TOKEN` is set correctly
   - Check token permissions in Freshrelease


## 📈 Best Practices

### PR Title Format
```
[FS-123456] [FS-789012] Brief description of changes
```
