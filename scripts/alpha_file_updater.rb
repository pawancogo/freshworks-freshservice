# frozen_string_literal: true
require 'yaml'

ENGLISH_YAML_FILE_PATH = 'config/locales/en.yml'
ALPHA_YAML_FILE_PATH = 'config/locales/alpha.yml'
ENGLISH_JSON_FILE_PATH = 'frontend/translations/en.json'
ALPHA_JSON_FILE_PATH = 'frontend/translations/alpha.json'
YML_PIRATE_KEY_PATTERN = /%{{([\w]*)}}/
JSON_PIRATE_KEY_PATTERN = /'{([\w]*)}'/

ALPHA_CONTENT_SCORE = 2
WORD_LENGTH = 5
Encoding.default_external = 'UTF-8'
Encoding.default_internal = 'UTF-8'

@current_line_indent = 0
@previous_line_indent = 2

def perform_alpha_creation
  begin
    en_yml_file_contents = YAML::load_file(ENGLISH_YAML_FILE_PATH)
    @module_names = en_yml_file_contents['en']['module_names']
    case ARGV[0]
    when 'alpha.yml'
      @current_keys = ['en']
      create_alpha_yml_file(en_yml_file_contents)
    when 'alpha.json'
      create_alpha_json_file
    end
    return true
  rescue Exception => e
    p "Exception occurred while generating #{ARGV[0]}, error message - #{e}"
    return false
  end
end

def create_alpha_yml_file(en_yml_file_contents)
  @hierarchy_keys = populate_hierarchy_keys(en_yml_file_contents)
  file_lines = ''
  File.open(ENGLISH_YAML_FILE_PATH).each do |line|
    if line.eql?("en:\n")
      file_lines += "alpha:\n"
    elsif line.strip.eql?('language_name: English')
      spaces = get_front_space_count(line)
      file_lines += ' ' * spaces + "language_name: 'Alpha'\n"
    else
      file_lines += get_alpha_line(line)
    end
  end
  write_file(file_lines, ALPHA_YAML_FILE_PATH)
end

def create_alpha_json_file
  file_lines = ''
  File.open(ENGLISH_JSON_FILE_PATH).each do |line|
    file_lines += get_alpha_line(line)
  end

  write_file(file_lines, ALPHA_JSON_FILE_PATH)
end

private

def write_file(file_lines, file_path)
  File.open(file_path, 'w') do |file|
    file.puts file_lines
  end
end

def populate_hierarchy_keys(en_yml_file_contents)
  translated_keys = []
  en_yml_file_contents.each do |key, value|
    translated_keys << key.to_s
    parse_key(key, value, translated_keys)
  end
  translated_keys.flatten!
  translated_keys
end

def parse_key(tran_key, value, translated_keys)
  return tran_key if value.is_a?(String) || !value.is_a?(Hash)

  value.each do |key, value1|
    temp_key = "#{tran_key}.#{key}"
    translated_keys << temp_key
    parse_key(temp_key, value1, translated_keys)
  end
  nil
end

def generate_alpha_content(value, score = ALPHA_CONTENT_SCORE)
  result = ''
  content = value.strip
  if invalid_content?(content)
    result = value
  elsif content[0] == '#'
    result = value.strip
  else
    prefix_char = true if content[0] == '-' && content[1] == ' '
    content = get_content(content) if prefix_char
    space_cnt = get_front_space_count(value)
    actual_size = content.length
    exp_alpha_size = (actual_size * score).to_i
    diff_size = exp_alpha_size - actual_size
    content = populate_dollar_content(diff_size, content) if diff_size > 2
    result = populate_result(result, space_cnt, prefix_char, content)
  end
  result
end

def populate_dollar_content(diff_size, content)
  # Make diff size by 2 and make it to even
  diff_size += (diff_size % 2) - 2
  dollar_count = diff_size / 2
  dollar_content = dollar_count.times.inject('') { |a, b| a + (((b + 1) % (WORD_LENGTH + 1) == 0) ? ' ' : '$') }
  # Append $ content word in prefix and suffix
  dollar_content + content + dollar_content
end

def populate_result(result, space_cnt, prefix_char, content)
  # Add spaces and Append ^ to beginning and end
  result = ' ' * space_cnt
  result += '- ' if prefix_char
  result + "^#{content}^"
end

def get_content(content)
  match = content.match(/^- (.*)$/)
  match ? match[1] : content[2..-1]
end

def invalid_content?(content)
  content.length == 0 || content == '|-' || content == '"' || content == "'" || content == '---' || content == '-' || content == '|' || content == '{' || content == '}'
end

def get_front_space_count(line)
  res = 0
  if line && line.length > 0
    act_length = line.length
    res = act_length - line.lstrip.length
  end
  res
end

def get_alpha_content(line, is_key = true)
  alpha_content = ''
  line = line.to_s
  line.delete!("\n")
  line = convert_pirate_placeholder(line)
  attach_comma, quote, attach_quote = populate_additional_args(line)
  space_cnt = get_front_space_count(line)
  is_comment = line.strip[0] == '#'
  alpha_content = ' ' * space_cnt if is_key || is_comment
  flag = true

  while line.length > 0
    s_index = flag ? line.index("\<") : line.index("\>")
    if s_index
      alpha_content += generate_alpha_content_by_skipping_html_entity(flag, line, s_index)
      flag = !flag
    else
      alpha_content += generate_alpha_content(line).to_s
      line = ''
    end
  end

  attach_additional_args(alpha_content, quote, attach_quote, attach_comma)
end

def populate_additional_args(line)
  if ARGV[0] == 'alpha.json'
    comma_pos = line.rindex('"') || line.rindex(',')
    attach_comma = line.slice!(comma_pos, line.length - 1) if comma_pos
  else
    quote = ''
    attach_quote = line[-1] == '"' || ( line[-1] == "'" && line[-2] != "'" ) || line[-3] == "'"
    quote = line.slice!(line.length - 1) if attach_quote
  end
  [attach_comma, quote, attach_quote]
end

def attach_additional_args(alpha_content, quote, attach_quote, attach_comma)
  alpha_content += quote if attach_quote
  alpha_content += attach_comma if attach_comma
  alpha_content
end

def generate_alpha_content_by_skipping_html_entity(flag, line, s_index)
  content = ''
  if flag && s_index > 0
    content = generate_alpha_content(line.slice!(0, s_index)).to_s
  elsif !flag && s_index > 0
    content = line.slice!(0, s_index + 1).strip
  end
  content
end

def get_alpha_line(line)
  key_pos = get_key_pos(line)
  if key_pos.to_i > 0
    key = line[0, key_pos].strip.to_s
    return get_alpha_content(line, false) + "\n" if !valid_hierarchy_key?(key, line)
    alpha_line = ''
    alpha_line += line[0, key_pos + 1]
    content = line[key_pos + 1..-1].strip
    alpha_line += ' ' + get_alpha_quote(content) + get_alpha_content(content)
    alpha_line = alpha_line.rstrip + "\n"
    return alpha_line
  else
    get_alpha_content(line, false) + "\n"
  end
end

def get_alpha_quote(content)
  quote = ''
  attach_quote = content[0].eql?('"') || content[0].eql?("'")
  quote = content.slice!(0, 1) if attach_quote
  quote
end

def get_key_pos(line)
  key_pos = line.index(': ')
  key_pos = line.index(':') if key_pos.nil?
  key_pos
end

def valid_hierarchy_key?(key, line)
  return true if ARGV[0] == 'alpha.json'

  temp_current_keys = @current_keys.dup

  key = sanitize_key(key)
  @current_line_indent = line[/\A */].length

  case @current_line_indent <=> @previous_line_indent
  when 1
    return false unless append_child(temp_current_keys, key)
  when -1
    return false unless remove_child(temp_current_keys, key)
  when 0
    return false unless append_sibling(temp_current_keys, key)
  end

  @previous_line_indent = @current_line_indent
  @current_keys = temp_current_keys
  return true
end

def append_child(temp_current_keys, key)
  new_key = "#{temp_current_keys.join('.')}.#{key}"
  return false if !valid_yml_key?(new_key)

  temp_current_keys.push(key)
end

def remove_child(temp_current_keys, key)
  temp_previous_line_indent = @previous_line_indent
  # going back to find the parent key
  while temp_previous_line_indent >= @current_line_indent
    temp_current_keys.pop
    temp_previous_line_indent -= 2
  end

  new_key = "#{temp_current_keys.join('.')}.#{key}"
  return false if !valid_yml_key?(new_key)

  @previous_line_indent = temp_previous_line_indent
  temp_current_keys.push(key)
end

def append_sibling(temp_current_keys, key)
  temp_current_keys.pop if @current_keys.length > 1
  new_key = (@current_keys.length == 0) ? key : ("#{temp_current_keys.join('.')}.#{key}")
  return false if !valid_yml_key?(new_key)

  temp_current_keys.push(key)
end

def valid_yml_key?(key)
  !(@hierarchy_keys & [key]).empty?
end

def sanitize_key(key)
  key.gsub(/^:?/, '').gsub(/^'|'$/, '')
end

def convert_pirate_placeholder(line)
  return line if line.scan(get_pattern).empty?

  line.gsub!(get_pattern) do
    @module_names[$1]
  end
end

def get_pattern
  (ARGV[0] == 'alpha.yml') ? YML_PIRATE_KEY_PATTERN : JSON_PIRATE_KEY_PATTERN
end

response = perform_alpha_creation
exit(response ? 0 : 1)
