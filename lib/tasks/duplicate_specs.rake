require 'yaml'
require 'rake'
namespace :duplicate_specs do
    desc "Check for duplicate specs"
    task :run do
        result = get_duplicate_specs()
        unless result.empty?
            puts "Duplicate specs found: #{result}"
        else
            puts "success"
        end
    end
    def get_duplicate_specs()
        containers = YAML.load_file('spec/containers_with_specs.yml')
        
        # Build a hash of spec => [containers that include it]
        spec_to_containers = Hash.new { |h, k| h[k] = [] }
        
        containers.each do |container_name, container_config|
            # Get the specs patterns
            specs_patterns = container_config['specs'] || []
            exclude_patterns = container_config['exclude'] || []
            
            # Expand glob patterns to actual file paths
            file_list = FileList.new(specs_patterns)
            excluded_list = FileList.new(exclude_patterns)
            file_list = file_list - excluded_list
            # Add each resolved file to the spec_to_containers map
            file_list.each do |spec_file|
                spec_file = spec_file.gsub('./', '')
                spec_to_containers[spec_file] << container_name
            end
        end
        error_messages = ""
        spec_to_containers.each do |spec, containers_list|
            if containers_list.uniq.size > 1
                error_messages += "Spec: #{spec}\n  Found in containers: #{containers_list.uniq.join(', ')}\n"  
            end
        end
        return error_messages
    end
end
