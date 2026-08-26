# frozen_string_literal: true

# Freshservice Coverage Analysis Script
# Single-pass collation: generates BOTH squad and theme coverage in one SimpleCov.collate call.
# Theme coverage is computed from squad coverage data (no duplicate groups in HTML).
# This halves memory usage and CPU time vs the old two-process approach.

require_relative 'lib/simple_cov_helper'

# Exit early if SimpleCov is disabled
unless SimpleCovHelper.enabled?
  puts 'SimpleCov is disabled via DISABLE_SIMPLECOV=true. Skipping coverage analysis.'
  exit 0
end

# Require SimpleCov and related dependencies
SimpleCovHelper.require_simplecov('pry')

# Load additional dependencies
require_relative "spec/filters/itil_filter.rb"
require 'yaml'
require 'fileutils'

# Load configuration files
root = File.expand_path(File.join(File.dirname(__FILE__)))
coverage_config_path = "#{root}/coverage.yml"

unless File.exist?(coverage_config_path)
  warn "Warning: Coverage configuration file not found at #{coverage_config_path}"
  exit 1
end

begin
  coverage_config = YAML.load_file(coverage_config_path)
  LOAD_SQUAD_CONFIGS = coverage_config['squads'] || {}
  LOAD_THEME_CONFIGS = coverage_config['themes'] || {}
rescue Psych::SyntaxError => e
  warn "Error parsing coverage.yml: #{e.message}"
  exit 1
end

# Load filter files
Dir[File.expand_path(File.join(File.dirname(__FILE__), 'filters', '*.rb'))].each do |filter_file|
  require filter_file
rescue LoadError => e
  warn "Warning: Could not load filter file #{filter_file}: #{e.message}"
end

# Pre-build theme-to-squad mapping for computing theme coverage from squad data
THEME_SQUAD_MAP = LOAD_THEME_CONFIGS.each_with_object({}) do |(_theme_name, theme_config), map|
  next unless theme_config['squads']

  squad_display_names = theme_config['squads'].filter_map do |squad_name|
    LOAD_SQUAD_CONFIGS.dig(squad_name, 'display_name')
  end
  map[theme_config['display_name']] = squad_display_names
end.freeze

# Custom formatter: writes squad groups.json AND computes theme groups.json from squad data.
# Theme groups are NOT registered with SimpleCov, so the HTML report stays clean
# (only squad groups appear in index.html, which rewrite_rspec_coverage.rb expects).
class SinglePassCoverageFormatter # rubocop:disable Cop/CopDisableFinder, Zeitwerk/Naming -- standalone script, not autoloaded
  def format(result)
    coverage_path = SimpleCov.coverage_path
    write_squad_groups(result, coverage_path)
    write_theme_groups(result, coverage_path)
  end

  private

  def write_squad_groups(result, coverage_path)
    squad_data = {}
    result.groups.each do |name, files|
      squad_data[name] = files.covered_percent.round(2)
    end
    File.write(File.join(coverage_path, 'groups.json'), JSON.pretty_generate(squad_data))
  end

  def write_theme_groups(result, coverage_path)
    theme_dir = coverage_path.sub('coverage_rspec', 'coverage_theme')
    FileUtils.mkdir_p(theme_dir)

    theme_data = {
      'AllFiles' => result.covered_percent.round(2)
    }
    THEME_SQUAD_MAP.each do |theme_display_name, squad_display_names|
      theme_data[theme_display_name] = compute_theme_coverage(result, squad_display_names)
    end
    theme_data['Ungrouped'] = ungrouped_coverage(result)
    File.write(File.join(theme_dir, 'groups.json'), JSON.pretty_generate(theme_data))
  end

  def compute_theme_coverage(result, squad_display_names)
    theme_files = []
    squad_display_names.each do |squad_name|
      group_files = result.groups[squad_name]
      theme_files.concat(group_files.to_a) if group_files
    end

    return 0.0 if theme_files.empty?

    total_lines = 0
    covered_lines = 0
    theme_files.each do |source_file|
      # Match SimpleCov's displayed percentage semantics: use only relevant lines
      # instead of all physical lines in the file. Using source_file.lines.count
      # undercounts themes with many filtered / non-relevant lines and makes the
      # top-level tab percentages diverge from the rendered squad pages.
      total_lines += source_file.covered_lines.count + source_file.missed_lines.count
      covered_lines += source_file.covered_lines.count
    end
    (total_lines > 0) ? (covered_lines.to_f / total_lines * 100).round(2) : 0.0
  end

  def ungrouped_coverage(result)
    ungrouped_files = result.groups['Ungrouped']
    return '' unless ungrouped_files
    return '' if ungrouped_files.to_a.empty?

    ungrouped_files.covered_percent.round(2)
  end
end

# Configure SimpleCov -- only squad groups (keeps HTML clean for rewrite_rspec_coverage.rb)
SimpleCov.configure do
  add_filter 'spec/'
  add_filter 'config/'
  add_filter 'vendor/'
  add_filter ItilFilter.new({})

  LOAD_SQUAD_CONFIGS.each do |_squad_name, squad_config|
    file_pattern = squad_config['files'] ? Regexp.union(squad_config['files']).source : nil
    combined_pattern = [squad_config['regex'], file_pattern].compact.join('|')
    compiled_regex = Regexp.new(combined_pattern)

    add_group squad_config['display_name'] do |file|
      file.filename =~ compiled_regex
    end
  end
end

# Start SimpleCov
SimpleCov.start do
  enable_coverage :branch
end

# Set coverage directory (always "rspec" now -- single pass)
coverage_directory = SimpleCovHelper.coverage_dir('tmp/coverage_rspec')
SimpleCov.coverage_dir coverage_directory

# Suppress verbose SimpleCov collation output unless CONSOLE_LOG is enabled
original_stdout = $stdout
$stdout = File.open(File::NULL, 'w') unless ENV['CONSOLE_LOG'] == 'true'

begin
  SimpleCov.collate Dir['coverage_merge/*resultset.json'] do
    formatter SimpleCov::Formatter::MultiFormatter.new([
      SimpleCov::Formatter::HTMLFormatter,
      SinglePassCoverageFormatter
    ])
  end
ensure
  $stdout = original_stdout
end

# Process coverage data for JSON output
resultset_path = "#{coverage_directory}/.resultset.json"
if File.exist?(resultset_path)
  begin
    json_coverage_data = JSON.load(File.read(resultset_path))
    first_result = json_coverage_data.values.first

    if first_result
      timestamp = first_result['timestamp']
      coverage = first_result['coverage']

      coverage_new = {}
      coverage.each do |filename, data|
        coverage_new[filename] = data['lines']
      end

      results = {
        'RSpec' => { 'coverage' => coverage_new, 'timestamp' => timestamp }
      }

      File.open("#{coverage_directory}/results.json", 'w') do |f|
        f.write(results.to_json)
      end
    end
  rescue JSON::ParserError => e
    warn "Error parsing coverage resultset: #{e.message}"
  end
else
  warn "Warning: Coverage resultset not found at #{resultset_path}"
end
