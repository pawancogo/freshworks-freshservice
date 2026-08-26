# frozen_string_literal: true

require 'json'
require 'csv'
require 'pry'
require 'yaml'
require 'nokogiri'
require 'active_support/core_ext/object/blank'

EXCLUDED_COVERAGE_GROUPS = ['All Files', 'controllers', 'models', 'lib', 'workers', 'api', 'Controllers', 'Channels', 'Models', 'Mailers', 'Helpers', 'Jobs', 'Libraries', 'Ungrouped'].freeze

def get_controller_file(controller_name)
  tmp_controller_name = controller_name.split('#')[0]
  return '' if tmp_controller_name.strip.empty?
  return '' if tmp_controller_name.include?('.erb')

  modules = tmp_controller_name.split('::')
  module_path = []
  modules.each do |module_name|
    module_path << module_name.gsub(/(?<!^)([A-Z])/) { "_#{Regexp.last_match(1).downcase}" }.downcase
  end
  file_path = module_path.join('/') + '.rb'
  full_file_path = `find /home/jenkins/itildesk -type f | grep '#{file_path}'`.chomp
  full_file_path = full_file_path.split("\n")
  full_file_path[0]
end

def find_currect_path_by_read_file(controller_name, paths)
  paths.each do |path|
    file_path = "/home/jenkins/#{path}"
    return path if get_controller_name_from_file(file_path) == controller_name
  end
end

def get_controller_name_from_file(file_path)
  # Read the content of the Ruby file
  file_content = File.read(file_path)

  # Match module and class definitions using regular expressions
  module_name = file_content.match(/module\s+(\w+)/)&.captures&.first
  class_name = file_content.match(/class\s+([\w:]+)/)&.captures&.first
  if module_name.nil?
    class_name
  else
    "#{module_name}::#{class_name}"
  end
end

def get_theme_coverage_by_file(squad_name_with_file) # rubocop:disable Cop/CopDisableFinder
  coverage_config = YAML.load_file('coverage.yml')
  squad_configs = coverage_config['squads'] || {}
  theme_configs = coverage_config['themes'] || {}

  # Map squad display name to theme display name
  squad_to_theme = {}
  theme_configs.each do |_, theme_config|
    theme_display_name = theme_config['display_name']
    squads = theme_config['squads'] || []
    squads.each do |squad_key|
      squad_display_name = squad_configs.dig(squad_key, 'display_name')
      squad_to_theme[squad_display_name] = theme_display_name if squad_display_name
    end
  end

  file_with_themes = {}
  squad_name_with_file.each do |filename, squads|
    themes = squads.filter_map { |s| squad_to_theme[s] }.uniq
    file_with_themes[filename] = themes unless themes.empty?
  end

  file_with_themes
end

def get_squad_coverage_by_file # rubocop:disable Cop/CopDisableFinder
  html_file_path = 'tmp/coverage_rspec/index.html'
  return {} unless File.exist?(html_file_path)

  squad_with_files = Hash.new { |hash, key| hash[key] = [] }
  squad_id = nil

  File.foreach(html_file_path) do |line|
    group_name = extract_group_name(line)
    if group_name
      squad_id = EXCLUDED_COVERAGE_GROUPS.include?(group_name) ? nil : group_name
      next
    end

    next unless squad_id

    source_title = extract_source_title(line)
    squad_with_files[squad_id] << source_title if source_title
  end

  file_with_squads = Hash.new { |hash, key| hash[key] = [] }
  squad_with_files.each do |squad, filenames|
    filenames.each do |filename|
      file_with_squads[filename] << squad
    end
  end
  file_with_squads
end

def extract_group_name(line)
  return unless line.include?('class="group_name"')

  Nokogiri::HTML.parse(line).at_css('.group_name')&.text
end

def extract_source_title(line)
  return unless line.include?('strong t-file__name')

  Nokogiri::HTML.parse(line).at_css('.src_link')&.[]('title')
end

# 1. get errors from argument
errors = ARGV
errors_with_controller = {}
controller_files = []
errors.each do |error|
  controller_name_from_error = error.split(' ===> ')[1].split(' ')[0]
  controller_file_path = get_controller_file(controller_name_from_error)
  errors_with_controller[error] = controller_file_path
  controller_files << controller_file_path
end
# puts errors_with_controller
controller_files.uniq!

squad_name_with_file = get_squad_coverage_by_file
theme_name_with_file = get_theme_coverage_by_file(squad_name_with_file)

errors_with_themes_and_squads = {}
controller_files.each do |controller_file|
  next if controller_file.blank?

  theme_names = theme_name_with_file[controller_file.split('itildesk/')[1]]
  squad_names = squad_name_with_file[controller_file.split('itildesk/')[1]]
  errors_with_controller.each do |error, controller_file_path|
    next unless controller_file == controller_file_path

    errors_with_themes_and_squads[error] = {}
    errors_with_themes_and_squads[error]['themes'] = if theme_names.nil?
      'Ungrouped'
    else
      theme_names.join(',')
    end
    errors_with_themes_and_squads[error]['squads'] = if squad_names.nil?
      'Ungrouped'
    else
      squad_names.join(',')
    end
  end
end
File.open('error_with_theme_and_squad.json', 'w') do |f|
  f.write(JSON.pretty_generate(errors_with_themes_and_squads))
end
