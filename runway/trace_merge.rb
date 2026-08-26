require 'fileutils'
require 'json'

def trace_merge(job_path)
  Dir.glob("#{job_path}/*-tracer/**/*") do |file|
    next if File.directory?(file)
    consolidated_file = file.gsub(/\/\/(.*?)-tracer/, "/tracer")
    parent_dir = File.dirname(consolidated_file)
    FileUtils.mkdir_p(parent_dir) unless File.exist?(parent_dir)
    new_content = JSON.parse(File.read(file))
    new_content = {} unless new_content.is_a?(Hash)
    if File.exist?(consolidated_file)
      existing_content = JSON.parse(File.read(consolidated_file))
      existing_content = {} unless existing_content.is_a?(Hash)
      if File.basename(file) == "action_mapping.json"
        puts "Action mapping merge -> #{file}, New keys -> #{new_content["action_mapping"].keys.size}, Existing keys ->  #{existing_content["action_mapping"].keys.size}"
        existing_content["action_mapping"].merge!(new_content["action_mapping"])
      else
        new_content.each do |method_name, lines|
          if existing_content.key?(method_name)
            lines.each do |line, cases|
              if existing_content[method_name].key?(line)
                existing_content[method_name][line] |= cases
              else
                existing_content[method_name][line] = cases
              end
            end
          else
            existing_content[method_name] = lines
          end
        end
      end
      new_content = existing_content
    end
    trace_file = File.open(consolidated_file, "w")
    trace_file.write(new_content.to_json)
    trace_file.close
  end
end

trace_merge ARGV[0]