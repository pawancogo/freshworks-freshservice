# frozen_string_literal: true
# rubocop:disable Cop/CopDisableFinder, Lint/RedundantCopDisableDirective, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/MethodLength, Metrics/AbcSize
require 'uglifier'
require 'optparse'
require 'yaml'
require 'json'
require 'set'
require 'shellwords'

# Preset-driven engine for checking JavaScript files against Uglifier 3.2.0 (harmony: true).
#
# Presets are defined in scripts/uglifier-compat/presets.yml (editable YAML, no Ruby needed).
# The config file (.uglifier-compat.yml) selects which presets to activate — typically
# via a single `target: es2016` directive. Custom rules can still be added in `rules:`.
#
# Usage:
#   ruby scripts/uglifier-compat/check.rb [OPTIONS] [FILES...]
#   ruby scripts/uglifier-compat/check.rb --cdn
#   ruby scripts/uglifier-compat/check.rb --all
#   ruby scripts/uglifier-compat/check.rb --changed
#   ruby scripts/uglifier-compat/check.rb --format json
#   ruby scripts/uglifier-compat/check.rb --list-presets

ASSET_ROOT = File.expand_path('../..', __dir__)
DEFAULT_CONFIG_PATH = File.join(ASSET_ROOT, '.uglifier-compat.yml')
SPROCKETS_REQUIRE_PATTERN = %r{^//=\s*require\s+(.+)$}
INLINE_IGNORE_PATTERN = %r{^\s*//\s*uglifier-compat-ignore(?::\s*(.+))?$}

# ─── Built-in Presets (loaded from YAML) ─────────────────────────────────────
#
# Presets live in scripts/uglifier-compat/presets.yml — a standalone YAML file
# that anyone can edit without touching Ruby. Loaded once at startup.
# To add rules or ES versions, edit that YAML file and run --validate.

PRESETS_FILE = File.join(__dir__, 'presets.yml')

def load_presets(path = PRESETS_FILE)
  unless File.exist?(path)
    $stderr.puts "ERROR: Presets file not found: #{path}"
    $stderr.puts "Expected at: #{PRESETS_FILE}"
    exit 1
  end

  raw = YAML.safe_load(File.read(path), permitted_classes: [Symbol]) || {}

  unless raw['presets'].is_a?(Hash) && raw['presets'].any?
    $stderr.puts "ERROR: Presets file must contain a 'presets' mapping with at least one preset."
    exit 1
  end

  unless raw['order'].is_a?(Array) && raw['order'].any?
    $stderr.puts "ERROR: Presets file must contain an 'order' list."
    exit 1
  end

  presets = {}
  raw['presets'].each do |name, preset_def|
    presets[name] = {
      label: preset_def['label'] || name,
      rules: (preset_def['rules'] || {}).transform_keys(&:to_s)
    }
  end

  order = raw['order'].map(&:to_s)

  missing = order - presets.keys
  $stderr.puts "WARNING: order references presets not defined in '#{path}': #{missing.join(', ')}" unless missing.empty?

  [presets, order]
end

BUILT_IN_PRESETS, PRESET_ORDER = load_presets

# ─── Config & Rules Loading ──────────────────────────────────────────────────

def load_config(config_path)
  unless File.exist?(config_path)
    $stderr.puts "ERROR: Config file not found: #{config_path}"
    $stderr.puts 'The checker requires .uglifier-compat.yml.'
    $stderr.puts 'See: .cursor/rules/legacy-js-compat.mdc for setup instructions.'
    exit 1
  end

  YAML.safe_load(File.read(config_path), permitted_classes: [Symbol]) || {}
end

VALID_TARGETS = %w[es2016 es2017 es2018 es2019 es2020 es2021 es2022].freeze

def resolve_presets(config)
  active_presets = []

  if config['target']
    target = config['target'].to_s.downcase
    unless VALID_TARGETS.include?(target)
      $stderr.puts "ERROR: Unknown target '#{config['target']}'. Valid: #{VALID_TARGETS.join(', ')}"
      exit 1
    end
    target_idx = VALID_TARGETS.index(target)
    PRESET_ORDER.each do |preset|
      preset_idx = VALID_TARGETS.index(preset)
      active_presets << preset if preset_idx.nil? || preset_idx > target_idx
    end
  end

  if config['presets'].is_a?(Array)
    config['presets'].each do |p|
      name = p.to_s.downcase
      unless BUILT_IN_PRESETS.key?(name)
        $stderr.puts "ERROR: Unknown preset '#{name}'. Valid: #{PRESET_ORDER.join(', ')}"
        exit 1
      end
      active_presets << name unless active_presets.include?(name)
    end
  end

  active_presets = PRESET_ORDER.dup if active_presets.empty? && !(config['rules'].is_a?(Hash) && config['rules'].any?)

  active_presets
end

def merge_rules(config, active_presets)
  merged = {}

  active_presets.each do |preset_name|
    preset = BUILT_IN_PRESETS[preset_name]
    next unless preset

    preset[:rules].each do |rule_id, rule_def|
      merged[rule_id] = rule_def.merge('_source' => "preset:#{preset_name}")
    end
  end

  if config['rules'].is_a?(Hash)
    config['rules'].each do |rule_id, rule_def|
      next unless rule_def.is_a?(Hash)

      if merged.key?(rule_id)
        merged[rule_id] = merged[rule_id].merge(rule_def).merge('_source' => 'custom (override)')
      else
        merged[rule_id] = rule_def.merge('_source' => 'custom')
      end
    end
  end

  merged
end

def compile_rules(all_rules)
  rules = []
  token_map = {}

  all_rules.each do |rule_id, rule_def|
    next if rule_def['enabled'] == false

    unless rule_def['pattern']
      $stderr.puts "WARNING: Rule '#{rule_id}' has no pattern, skipping."
      next
    end

    begin
      compiled = {
        id: rule_id,
        pattern: Regexp.new(rule_def['pattern']),
        feature: rule_def['feature'] || rule_id,
        fix: rule_def['fix'] || '(no fix suggestion provided)',
        source: rule_def['_source'] || 'unknown'
      }
      rules << compiled

      token_map[rule_def['uglifier_token']] ||= rule_def['feature'] || rule_id if rule_def['uglifier_token']
    rescue RegexpError => e
      $stderr.puts "WARNING: Invalid regex in rule '#{rule_id}': #{e.message}, skipping."
    end
  end

  [rules, token_map]
end

# ─── Validate ─────────────────────────────────────────────────────────────────

REQUIRED_CONFIG_KEYS = %w[scan_paths cdn_path].freeze
VALID_RULE_FIELDS = %w[pattern feature uglifier_token fix enabled].freeze

def validate_config(config, config_path, active_presets, all_rules)
  errors = []
  warnings = []

  REQUIRED_CONFIG_KEYS.each do |key|
    errors << "Missing required config key: '#{key}'" unless config.key?(key)
  end

  errors << "'scan_paths' must be a non-empty array" unless config['scan_paths'].is_a?(Array) && config['scan_paths'].any?

  config['scan_paths']&.each do |path|
    full = File.join(ASSET_ROOT, path)
    warnings << "scan_path '#{path}' does not exist on disk" unless Dir.exist?(full)
  end

  if config['cdn_path']
    full = File.join(ASSET_ROOT, config['cdn_path'])
    warnings << "cdn_path '#{config['cdn_path']}' does not exist on disk" unless Dir.exist?(full)
  end

  errors << "Invalid output_format '#{config['output_format']}' — must be text, json, or github" if config['output_format'] && !%w[text json github].include?(config['output_format'])

  if config['target']
    errors << "Invalid target '#{config['target']}' — valid: #{VALID_TARGETS.join(', ')}" unless VALID_TARGETS.include?(config['target'].to_s.downcase)
  end

  if config['presets'].is_a?(Array)
    config['presets'].each do |p|
      errors << "Unknown preset '#{p}' — valid: #{PRESET_ORDER.join(', ')}" unless BUILT_IN_PRESETS.key?(p.to_s.downcase)
    end
  end

  (config['exclude_files'] || []).each do |pattern|
    warnings << "exclude_files entry '#{pattern}' doesn't match any files" if Dir.glob(File.join(ASSET_ROOT, pattern)).empty?
  end

  if config['rules'].is_a?(Hash)
    seen_patterns = {}
    config['rules'].each do |rule_id, rule_def|
      prefix = "Custom rule '#{rule_id}'"
      unless rule_def.is_a?(Hash)
        errors << "#{prefix}: must be a YAML mapping, got #{rule_def.class}"
        next
      end

      next if rule_def['enabled'] == false

      if rule_def['pattern']
        begin
          Regexp.new(rule_def['pattern'])
          warnings << "#{prefix}: pattern duplicates custom rule '#{seen_patterns[rule_def['pattern']]}'" if seen_patterns.key?(rule_def['pattern'])
          seen_patterns[rule_def['pattern']] = rule_id
        rescue RegexpError => e
          errors << "#{prefix}: invalid regex '#{rule_def['pattern']}' — #{e.message}"
        end
      end

      rule_def.each_key do |key|
        warnings << "#{prefix}: unknown field '#{key}' (known: #{VALID_RULE_FIELDS.join(', ')})" unless VALID_RULE_FIELDS.include?(key)
      end
    end
  end

  all_rules.each do |rule_id, rule_def|
    next if rule_def['enabled'] == false
    prefix = "Rule '#{rule_id}'"
    fields = %w[pattern feature fix]

    fields.each do |field|
      errors << "#{prefix}: missing required field '#{field}'" if rule_def[field].nil? || rule_def[field].to_s.strip.empty?
    end

    warnings << "#{prefix}: missing 'uglifier_token' — Uglifier errors won't map to a friendly name for this rule" unless rule_def['uglifier_token']
  end

  [errors, warnings]
end

def run_validate(config, config_path, active_presets, all_rules)
  errors, warnings = validate_config(config, config_path, active_presets, all_rules)

  preset_rules_count = active_presets.sum { |p| BUILT_IN_PRESETS.dig(p, :rules)&.length || 0 }
  custom_count = config['rules'].is_a?(Hash) ? config['rules'].length : 0
  disabled_count = all_rules.count { |_, v| v['enabled'] == false }
  enabled_count = all_rules.count { |_, v| v['enabled'] != false }

  puts "Validating: #{config_path}"
  puts "Presets active: #{active_presets.any? ? active_presets.join(', ') : '(none)'}"
  puts "Rules: #{all_rules.length} total (#{preset_rules_count} from presets, #{custom_count} custom), #{enabled_count} enabled, #{disabled_count} disabled"
  puts '-' * 70

  if warnings.any?
    puts "\n\u26A0\uFE0F  Warnings (#{warnings.length}):\n"
    warnings.each { |w| puts "  \u26A0\uFE0F  #{w}" }
  end

  if errors.any?
    puts "\n\u274C Errors (#{errors.length}):\n"
    errors.each { |e| puts "  \u274C #{e}" }
    puts "\n#{errors.length} error(s) found. Fix these before running checks."
    exit 1
  end

  if warnings.empty?
    puts "\n\u2705 Config and all #{enabled_count} rules are valid. No issues found."
  else
    puts "\n\u2705 Config and all #{enabled_count} rules are valid. #{warnings.length} warning(s) above are non-blocking."
  end

  exit 0
end

def list_presets
  puts "Built-in presets loaded from: #{PRESETS_FILE}"
  puts 'Uglifier 3.2.0 (harmony: true) supports: ES2015 (ES6) + ES2016.'
  puts "Everything below is BLOCKED by Uglifier's parser.\n\n"

  PRESET_ORDER.each do |name|
    preset = BUILT_IN_PRESETS[name]
    unless preset
      puts "  #{name.ljust(14)} ⚠ defined in order but missing from presets"
      next
    end
    puts "  #{name.ljust(14)} #{preset[:label]}"
    preset[:rules].each do |rule_id, rule_def|
      puts "    #{rule_id.ljust(26)} #{rule_def['feature']}"
    end
    puts
  end

  puts "To add/edit presets: #{PRESETS_FILE}"
  puts ''
  puts 'Usage in .uglifier-compat.yml:'
  puts '  target: es2016               # supports up to ES2016, blocks everything above'
  puts '  presets: [es2020, es2022]    # or pick specific presets'
  puts '  rules:                       # add custom rules or override preset rules'
  puts '    my-custom-rule:'
  puts "      pattern: '...'"
  puts "      feature: '...'"
  puts "      fix: '...'"
  exit 0
end

# ─── CLI Options ──────────────────────────────────────────────────────────────

config_path = DEFAULT_CONFIG_PATH

pre_parse = OptionParser.new do |opts|
  opts.on('--config PATH') { |p| config_path = File.expand_path(p) }
  opts.on('--validate') {}
  opts.on('--list-presets') {}
  opts.on('--cdn') {}
  opts.on('--all') {}
  opts.on('--resolve') {}
  opts.on('--changed') {}
  opts.on('--base B') {}
  opts.on('--format F') {}
  opts.on('-h', '--help') {}
end
pre_parse.order!(ARGV.dup) rescue OptionParser::InvalidOption

config = load_config(config_path)
active_presets = resolve_presets(config)
all_rules = merge_rules(config, active_presets)
RULES, TOKEN_MAP = compile_rules(all_rules)

JS_ROOT = File.join(ASSET_ROOT, config['scan_paths']&.first || 'public/javascripts/')
CDN_DIR = File.join(ASSET_ROOT, config['cdn_path'] || 'public/javascripts/cdn/')

options = {
  resolve: false,
  base_branch: config['base_branch'] || 'origin/prestaging',
  format: config['output_format'] || 'text'
}

begin
  OptionParser.new do |opts|
    opts.banner = "Usage: ruby #{__FILE__} [OPTIONS] [FILES...]"

    opts.on('--cdn', 'Check all files in cdn_path') { options[:cdn] = true }
    opts.on('--all', 'Check all .js files under scan_paths') { options[:all] = true }
    opts.on('--resolve', 'Resolve Sprockets //= require directives before checking') { options[:resolve] = true }
    opts.on('--changed', 'Check only .js files changed in the current git branch') { options[:changed] = true }
    opts.on('--base BRANCH', "Base branch for --changed (default: #{options[:base_branch]})") { |b| options[:base_branch] = b }
    opts.on('--format FORMAT', 'Output format: text, json, github') { |f| options[:format] = f }
    opts.on('--config PATH', 'Path to config file (default: .uglifier-compat.yml)') { |_| }
    opts.on('--validate', 'Validate config and all rules, then exit') { run_validate(config, config_path, active_presets, all_rules) }
    opts.on('--list-presets', 'Show all built-in presets and their rules') { list_presets }

    opts.on('-h', '--help') do
      puts opts
      puts "\nConfig: #{config_path}"
      puts "Active presets: #{active_presets.any? ? active_presets.join(', ') : '(none)'}"
      puts "Rules loaded: #{RULES.length} (#{all_rules.count { |_, v| v['enabled'] == false }} disabled)"
      puts "\nRule IDs for inline suppression:"
      RULES.each { |r| puts "  #{r[:id].ljust(26)} #{r[:feature].ljust(40)} [#{r[:source]}]" }
      exit
    end
  end.parse!
rescue OptionParser::InvalidOption => e
  $stderr.puts "ERROR: #{e.message}"
  $stderr.puts "Run 'ruby #{__FILE__} --help' for usage."
  exit 1
end

# ─── File Helpers ─────────────────────────────────────────────────────────────

def read_js_file(path)
  content = File.read(path, encoding: 'UTF-8')
  content.encode!('UTF-8', invalid: :replace, undef: :replace, replace: '')
  content
rescue Encoding::InvalidByteSequenceError, Encoding::UndefinedConversionError
  File.read(path, encoding: 'ASCII-8BIT').encode('UTF-8', invalid: :replace, undef: :replace, replace: '')
end

def resolve_requires(file_path, resolved = Set.new)
  return '' if resolved.include?(file_path)

  resolved.add(file_path)
  content = read_js_file(file_path)
  dir = File.dirname(file_path)
  combined = []

  content.each_line do |line|
    if (match = line.match(SPROCKETS_REQUIRE_PATTERN))
      required_path = match[1].strip
      required_path += '.js' unless required_path.end_with?('.js')

      candidate = File.join(dir, required_path)
      candidate = File.join(JS_ROOT, required_path) unless File.exist?(candidate)

      if File.exist?(candidate)
        combined << resolve_requires(candidate, resolved)
      else
        combined << "// [check_uglifier_compat] WARNING: Could not resolve '#{match[1].strip}' from #{file_path}"
      end
    else
      combined << line
    end
  end

  combined.join
end

def excluded?(file_path, cfg)
  relative = file_path.sub("#{ASSET_ROOT}/", '')

  (cfg['exclude_files'] || []).any? { |p| File.fnmatch(p, relative, File::FNM_PATHNAME | File::FNM_EXTGLOB) } ||
    (cfg['exclude_patterns'] || []).any? { |p| File.fnmatch(p, relative, File::FNM_PATHNAME | File::FNM_EXTGLOB | File::FNM_DOTMATCH) }
end

# ─── Diagnostics ──────────────────────────────────────────────────────────────

def diagnose_file(file_path, source = nil)
  source ||= read_js_file(file_path)
  findings = []
  ignored_next_line = nil

  in_block_comment = false

  source.each_line.with_index(1) do |line, line_num|
    stripped = line.strip

    if in_block_comment
      in_block_comment = false if stripped.include?('*/')
      next
    end

    if stripped.start_with?('/*')
      in_block_comment = true unless stripped.include?('*/')
      next
    end

    if (ignore_match = stripped.match(INLINE_IGNORE_PATTERN))
      ignored_next_line = {
        line: line_num,
        rules: ignore_match[1]&.split(',')&.map(&:strip) || [:all]
      }
      next
    end

    next if stripped.start_with?('//', '*')

    suppression = ignored_next_line if ignored_next_line && ignored_next_line[:line] == line_num - 1
    ignored_next_line = nil if ignored_next_line && ignored_next_line[:line] < line_num - 1

    scan_line = line.include?('<%') ? line.gsub(/<%[=\-]?.*?%>/, '') : line
    scan_line = scan_line.gsub(%r{/\*.*?\*/}, '') if scan_line.include?('/*')
    scan_line = scan_line.sub(%r{(?<=[;,{}\s])\s*//\s.*$}, '') if scan_line.include?('//')
    next if scan_line.strip.empty?

    RULES.each do |rule|
      next unless scan_line.match?(rule[:pattern])

      if suppression
        next if suppression[:rules] == [:all] || suppression[:rules].include?(rule[:id])
      end

      findings << {
        line: line_num,
        rule: rule[:id],
        feature: rule[:feature],
        code: stripped,
        fix: rule[:fix]
      }
    end
  end

  findings
end

def friendly_error(uglifier_message)
  TOKEN_MAP.each do |token, description|
    return "#{description} — #{uglifier_message}" if uglifier_message.include?(token)
  end
  uglifier_message
end

# ─── Check ────────────────────────────────────────────────────────────────────

def check_file(file_path, uglifier, resolve:, cfg:)
  return { passed: true, skipped: true, reason: 'Excluded via .uglifier-compat.yml' } if excluded?(file_path, cfg)

  source = resolve ? resolve_requires(file_path) : read_js_file(file_path)

  if source.include?('<%')
    diagnostics = diagnose_file(file_path, source)
    return { passed: true, skipped: true, reason: 'Contains ERB — scanned for patterns, none found' } unless diagnostics.any?
    return {
      passed: false,
      raw_error: 'ERB file — Uglifier skipped, violations found by diagnostic scan',
      friendly_error: "ERB file with #{diagnostics.length} ES2016+ violation(s)",
      diagnostics: diagnostics
    }
  end

  uglifier.compile(source)

  diagnostics = diagnose_file(file_path, source)
  if diagnostics.any?
    return {
      passed: false,
      raw_error: "Uglifier compiled OK but #{diagnostics.length} rule violation(s) found by diagnostic scan",
      friendly_error: "#{diagnostics.length} violation(s) detected (syntax compiles but breaks at runtime or is unsupported)",
      diagnostics: diagnostics
    }
  end

  { passed: true }
rescue ExecJS::RuntimeError, ExecJS::ProgramError => e
  {
    passed: false,
    raw_error: e.message,
    friendly_error: friendly_error(e.message),
    diagnostics: diagnose_file(file_path, source)
  }
end

# ─── File Collection ──────────────────────────────────────────────────────────

def collect_files(options, cfg)
  if options[:cdn]
    Dir[File.join(CDN_DIR, '*.js')].sort
  elsif options[:all]
    (cfg['scan_paths'] || []).flat_map do |scan_path|
      Dir[File.join(ASSET_ROOT, scan_path, '**', '*.js')]
    end.sort
  elsif options[:changed]
    base = Shellwords.escape(options[:base_branch])
    patterns = (cfg['scan_paths'] || []).map { |p| Shellwords.escape(File.join(p, '**', '*.js')) }.join(' ')
    diff = `git diff --name-only #{base}...HEAD -- #{patterns} 2>/dev/null`.strip
    diff = `git diff --name-only HEAD -- #{patterns} 2>/dev/null`.strip if diff.empty?
    diff.split("\n").map { |f| File.join(ASSET_ROOT, f) }.select { |f| File.exist?(f) }
  else
    ARGV.map { |f| File.expand_path(f) }
  end.select { |f| f.end_with?('.js') && File.exist?(f) }
end

# ─── Output Formatters ────────────────────────────────────────────────────────

def print_text_header(stats, config_path, active_presets)
  puts '(Use --help for more information)'
  puts "Checking #{stats[:total]} file(s) with Uglifier 3.2.0 (harmony: true)..."
  puts "Config: #{config_path}"
  puts "Presets: #{active_presets.any? ? active_presets.join(', ') : '(none — custom rules only)'}"
  puts "Rules: #{RULES.length} active | Resolve mode: #{stats[:resolve] ? 'ON' : 'OFF'}"
  puts '-' * 70
  $stdout.flush
end

def print_text_file_result(relative, result)
  if result[:passed]
    if result[:skipped]
      puts "  \u23ED\uFE0F  #{relative}"
      puts "     Skipped: #{result[:reason]}"
    else
      puts "  \u2705 #{relative}"
    end
  else
    puts "  \u274C #{relative}"
    puts "     #{result[:friendly_error]}"
  end
  $stdout.flush
end

def print_text_summary(results, stats)
  puts '-' * 70
  puts "Results: #{stats[:passed]} passed, #{stats[:failed]} failed, #{stats[:skipped]} skipped, #{stats[:total]} total"

  failures = results.select { |r| !r[:result][:passed] }
  if failures.any?
    puts "\n\u274C FAILURES:\n"
    failures.each { |r| print_failure_text(r) }
    puts 'Allowed: ES2015 + ES2016 only (Uglifier 3.2.0 harmony mode).'
    puts "See: ruby #{__FILE__} --list-presets"
  else
    puts "\n\u2705 All files are compatible with Uglifier (harmony: true)."
  end
end

def print_failure_text(res)
  puts "  File: #{res[:relative]}"
  puts "  Uglifier: #{res[:result][:raw_error]}"
  puts "  Likely cause: #{res[:result][:friendly_error]}"

  diagnostics = res[:result][:diagnostics]
  if diagnostics.any?
    puts "  Found #{diagnostics.length} violation(s):"
    diagnostics.each do |d|
      puts "    Line #{d[:line]}: #{d[:feature]} [#{d[:rule]}]"
      puts "      Code:  #{d[:code][0, 100]}"
      puts "      Fix:   #{d[:fix]}"
    end
  else
    puts '  (No specific line detected — review file manually)'
  end
  puts
end

def output_json(results, stats, config_path, active_presets)
  report = {
    summary: {
      total: stats[:total], passed: stats[:passed],
      failed: stats[:failed], skipped: stats[:skipped],
      config: config_path, presets: active_presets,
      rules_loaded: RULES.length, resolve_mode: stats[:resolve]
    },
    files: results.map do |r|
      entry = { file: r[:relative], status: r[:result][:passed] ? 'passed' : 'failed' }
      if r[:result][:skipped]
        entry[:status] = 'skipped'
        entry[:reason] = r[:result][:reason]
      elsif !r[:result][:passed]
        entry[:uglifier_error] = r[:result][:raw_error]
        entry[:likely_cause] = r[:result][:friendly_error]
        entry[:violations] = r[:result][:diagnostics].map do |d|
          { line: d[:line], rule: d[:rule], feature: d[:feature], code: d[:code][0, 200], fix: d[:fix] }
        end
      end
      entry
    end
  }
  puts JSON.pretty_generate(report)
end

def output_github(results, _stats, _config_path, _active_presets)
  failures = results.select { |r| !r[:result][:passed] }
  if failures.empty?
    puts '::notice::All legacy JS files are compatible with Uglifier (harmony: true).'
    return
  end

  failures.each do |r|
    diagnostics = r[:result][:diagnostics]
    if diagnostics.any?
      diagnostics.each do |d|
        puts "::error file=#{r[:relative]},line=#{d[:line]},title=#{d[:rule]}::#{d[:feature]} — #{d[:fix]}"
      end
    else
      puts "::error file=#{r[:relative]}::#{r[:result][:friendly_error]}"
    end
  end
end

# ─── Main ─────────────────────────────────────────────────────────────────────

files = collect_files(options, config)

if files.empty?
  puts 'No JavaScript files to check.'
  puts "Usage: ruby #{__FILE__} --help"
  exit 0
end

uglifier = Uglifier.new(harmony: true)
results = []
stats = { total: files.length, passed: 0, failed: 0, skipped: 0, resolve: options[:resolve] }
streaming = (options[:format] == 'text')

print_text_header(stats, config_path, active_presets) if streaming

files.each do |file|
  relative = file.sub("#{ASSET_ROOT}/", '')
  result = check_file(file, uglifier, resolve: options[:resolve], cfg: config)

  result[:passed] ? (result[:skipped] ? stats[:skipped] += 1 : stats[:passed] += 1) : stats[:failed] += 1
  results << { file: file, relative: relative, result: result }

  print_text_file_result(relative, result) if streaming
end

case options[:format]
when 'json'   then output_json(results, stats, config_path, active_presets)
when 'github' then output_github(results, stats, config_path, active_presets)
else print_text_summary(results, stats)
end

exit((stats[:failed] > 0) ? 1 : 0)
# rubocop:disable Cop/CopDisableFinder, Lint/RedundantCopDisableDirective, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/MethodLength, Metrics/AbcSize
