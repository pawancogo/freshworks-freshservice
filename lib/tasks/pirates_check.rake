namespace "pirates_check" do
    task :run do 
        @file_names = ENV["FILE_NAMES"].split(" ")
        check_impact
    end

    def check_impact
        errors = []
        code_diff_details = get_yml_diff
        puts code_diff_details
        pirates_check_present = false
        if(!code_diff_details.empty?) 
            html_content = "Pirate check in yml files\n\n"
            code_diff_details.each do |file_path, line_numbers_and_content|
                line_numbers_and_content.each do |line_number_and_content|
                    line_number = line_number_and_content[0]
                    line_content = line_number_and_content[1]  
                    line_content = line_content.gsub("\"", "")
                    line_content = line_content.gsub("+ ", "")
                    line_content = line_content.gsub("+\t", "")
                    line_content = line_content.strip()
                    matcher = nil
                    if(file_path.ends_with?('yml'))
                        matcher = line_content.scan(/%\{\{([\w]*)\}\}/)
                    else 
                        matcher = line_content.scan(/'\{([\w]*)\}'/)
                    end

                    unless matcher.nil? || matcher.empty?
                        pirates_check_present = true
                        errors << line_content
                        line_content = line_content.gsub("<", "&lt;")
                        line_content = line_content.gsub(">", "&gt;")
                        html_content += "="*150
                        html_content += "\nLine No: #{line_number.to_s}\nFile Path: #{file_path}\nLine Content: #{line_content}\nPlaceholder to be removed: #{matcher.flatten.join("\n")}\n"
                    end
                end
            end
            if (pirates_check_present)
                File.write('Pirates-Check.txt', html_content )
            end
        end
    end


    def get_yml_diff
        files_with_line_numbers = Hash.new{ |h,k| h[k] = [] }

        @file_names.each do |file_name|
            file_name = file_name.gsub("\"","")
            next if !(file_name.starts_with?("config/locales/") || file_name.starts_with?("frontend/translations/")) 
            files_with_line_numbers[file_name] = []
            next if(file_name.starts_with?("config/locales/en.yml") || file_name.starts_with?("frontend/translations/en.json")) 

            file_diff = File.read('git_diff.txt')
            patch_content = file_diff.split("a/#{file_name} b/#{file_name}")
            next if (patch_content.nil? || patch_content.length <= 1)
            
            patch_content = patch_content[1].split("diff --git")
            patch_content = patch_content[0].split(" b/#{file_name}")
            next if (patch_content.nil? || patch_content.length <= 1)
            
            patch_content = patch_content[1]
            lines = patch_content.split("\n")

            starting_line = 0
            lines_count = 0
            
            for current_line in lines
                if(current_line.include?("@@ ")) 
                    patches = current_line.split("@@")
                    patches.each do |patch|
                        if(/^ .* $/.match?(patch))
                            start_index = patch.index("+")
                            end_index = patch.index(",", start_index)
                            if(end_index == -1) 
                                end_index = start_index + 2
                            end
                            starting_line = patch.slice(start_index + 1, end_index).to_i
                            lines_count = patch.slice(end_index + 1, patch.length-1).to_i
                        end
                    end
                end

                new_current_line = ""
                new_current_line = current_line.strip()
                if (new_current_line.starts_with?("+ ")) and (files_with_line_numbers.keys.include?(file_name))
                    files_with_line_numbers[file_name] << [starting_line, new_current_line]
                    starting_line = starting_line + 1
                elsif (new_current_line.starts_with?("-")) 
                    next
                elsif (new_current_line.include?("@@ ")) 
                    next
                else 
                    starting_line = starting_line + 1
                end
            end
        end
        files_with_line_numbers.each do |file_name, line_numbers|
            if (line_numbers == []) 
                files_with_line_numbers.delete(file_name)        
            end
        end
        files_with_line_numbers
    end

    def get_yml_diff_by_json
        files_with_line_numbers = Hash.new{ |h,k| h[k] = [] }
        @file_names.each do |file_name|
            file_name = file_name.gsub("\"","")
            next if !(file_name.starts_with?("config/locales/") || file_name.starts_with?("frontend/translations/")) 
            files_with_line_numbers[file_name] = []
            next if(file_name.starts_with?("config/locales/en.yml") || file_name.starts_with?("frontend/translations/en.json")) 
            file_diff = File.read('PRFiles.json')
            puts "file_diff: #{file_diff}"
            data_hash = JSON.parse(file_diff)
            puts "data_hash: #{data_hash}"
            puts file_name
            diff_patch = data_hash[file_name]
            puts "diff_patch: #{diff_patch}"
            lines = diff_patch.split("\n")
            starting_line = 0
            lines_count = 0
            for current_line in lines
                if(current_line.include?("@@ "))
                    patches = current_line.split("@@")
                    patches.each do |patch|
                        if(/^ .* $/.match?(patch))
                            start_index = patch.index("+")
                            end_index = patch.index(",", start_index)
                            if(end_index == -1) 
                                end_index = start_index + 2
                            end
                            starting_line = patch.slice(start_index + 1, end_index).to_i
                            lines_count = patch.slice(end_index + 1, patch.length-1).to_i
                        end
                    end
                end
                
                new_current_line = ""
                new_current_line = current_line.strip()
                if (new_current_line.starts_with?("+ ")) and (files_with_line_numbers.keys.include?(file_name))
                    files_with_line_numbers[file_name] << [starting_line, new_current_line]
                    starting_line = starting_line + 1
                elsif (new_current_line.starts_with?("-")) 
                    next
                elsif (new_current_line.include?("@@ ")) 
                    next
                else 
                    starting_line = starting_line + 1
                end
            end
        end
        files_with_line_numbers.each do |file_name, line_numbers|
            if (line_numbers == []) 
                files_with_line_numbers.delete(file_name)        
            end
        end
        files_with_line_numbers
    end
end