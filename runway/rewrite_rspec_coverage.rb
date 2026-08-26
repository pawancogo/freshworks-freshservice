# frozen_string_literal: true
require 'nokogiri'
require 'pry'
require 'yaml'
# html_file_path = 'coverage/coverage_rspec/index.html'
folder_path = ARGV[0]
html_file_path = "#{folder_path}/index.html"

file_prefix = '<!DOCTYPE html>'\
              '<html xmlns="http://www.w3.org/1999/xhtml">'\
              '<head>'\
              '<title>Code coverage for Itildesk</title>'\
              '<meta http-equiv="content-type" content="text/html; charset=utf-8" />'\
              '<script src="./../assets/0.12.3/application.js" type="text/javascript"></script>'\
              '<link href="./../assets/0.12.3/application.css" media="screen, projection, print" rel="stylesheet" type="text/css" />'\
              '<link rel="shortcut icon" type="image/png" href="./assets/0.12.3/favicon_yellow.png" />'\
              '<link rel="icon" type="image/png" href="./assets/0.12.3/favicon.png" />'\
              '</head>'\
              '<body data-branch-coverage=true>'\
              '<div id="loading">'\
              '<img src="./assets/0.12.3/loading.gif" alt="loading"/>'\
              '</div>'\
              '<div id="wrapper" class="hide" style="display: block;background-color: white;">'

ids_filename = {}
filename_with_lines = {}
append_file_content = false
file_name = ''
File.open(html_file_path) do |file|
  file.each_line do |line|
      if(line.include?('src_link'))
        parsed_data = Nokogiri::HTML.parse(line)
        file_path = parsed_data.at_css('.src_link').text()
        file_id = parsed_data.at_css('.src_link')['href'].gsub('#', '')
        ids_filename[file_id] = file_path
      end
      if(line.include?('class="source_table"'))
        parsed_data = Nokogiri::HTML.parse(line)
        file_id = parsed_data.at_css('.source_table')['id']
        file_name = ids_filename[file_id]
        filename_with_lines[file_name] = []
        append_file_content = true
      end
      filename_with_lines[file_name] << line if append_file_content == true
      append_file_content = false if line.include?('tbody')
    end
end
filename_with_lines.each do|filename, lines|
  File.write("#{folder_path}/files_coverage/#{filename.gsub('/', '-').gsub('.', '_')}.html", file_prefix + lines.join(''))
end
data = YAML.load_file('coverage.yml')
themes_and_squads = {}
themes_and_squads['AllFiles'] = ['AllFiles']
themes_and_squads['Ungrouped'] = ['Ungrouped']
theme_data = data['themes']
theme_data.each do |_key, value|
  squad_names = []
  value['squads'].each do|squad_id|
    squad_names << data['squads'][squad_id]['display_name'].gsub(/[^0-9a-zA-Z]/, '') if data['squads'][squad_id]
  end
  themes_and_squads[value['display_name']] = squad_names
end

starting_lines = []
start_line_status = true
squad_with_file_list_containers = {}
list_containers_started = false
squad_id = ''
File.open(html_file_path) do |file|
  file.each_line do |line|
    start_line_status = false if line.include?('<div id="content">')
    starting_lines << line if start_line_status == true
    if(line.include?('class="file_list_container"'))
      parsed_data = Nokogiri::HTML.parse(line)
      squad_id = parsed_data.at_css('.file_list_container')['id']
      puts squad_id
      squad_with_file_list_containers[squad_id] = []
      list_containers_started = true
    end
    if(line.include?('id="footer"'))
      list_containers_started = false
      next
    end
    if list_containers_started == true
      if(line.include?('src_link'))
        parsed_data = Nokogiri::HTML.parse(line)
        file_path = parsed_data.at_css('.src_link').text()
        file_id = parsed_data.at_css('.src_link')['href']
        file_path = "files_coverage/#{file_path.gsub('/', '-').gsub('.', '_')}.html"
        line = line.gsub('href="' + file_id + '"', "href='#{file_path}' target='_blank'")
        line = line.gsub('class="src_link"', '')
      end
      squad_with_file_list_containers[squad_id] << line
    end
  end
end
themes_and_squads.each do|theme_name, squads|
  content = starting_lines.join('') + '<div id="content">'
  squads.each do|squad_name|
    content = content + squad_with_file_list_containers[squad_name].join('')
  end
  theme_name_in_file = theme_name.gsub(/[^0-9a-zA-Z]/, '')
  File.open("#{folder_path}/#{theme_name_in_file}.html", 'w') do |file|
    file.write(content)
  end
end
