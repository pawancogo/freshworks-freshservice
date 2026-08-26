require 'json'
namespace "rubocop" do
    desc "Run Rubocop for modified files and lines"
    task :run do
        file_names = ENV["FILE_NAMES"].split("\n")
        target_branch = ENV["TARGET_BRANCH"] 
        rubocop_enforced_date = "Mon, 13 Apr 2020 12:21:22 +0530"

        rubocop_properties = Hash.new
        rubocop_properties['paths'] = [/^app\/.*/, /^lib\/.*/ , /^api\/.*/, /^db\/migrate\/.*/, /^spec\/.*/, /^components\/.*/ , /^test\/.*/]
        rubocop_properties['config'] = Hash.new
        rubocop_properties['config']['base_cops'] = 'rubocop_base.yml'
        rubocop_properties['config']['all_cops'] = 'rubocop_custom.yml'
        rubocop_properties['config']['schema_cops'] = 'rubocop_schema.yml'
        new_changes = get_changes_in_pr_from_json()
        puts new_changes
        # new_changes = get_changes_in_pr(file_names, target_branch, ".rb", rubocop_properties['paths'])
        rubocop_errors = Hash.new
        (new_files_list, old_files_list, db_files_list) = get_files_list_new(new_changes)
        puts "New Files"
        puts new_files_list
        puts "Old Files"
        puts old_files_list
        puts "DB Files"
        puts db_files_list
        # (new_files_list, old_files_list, db_files_list) = get_files_list(new_changes, rubocop_enforced_date)
        run_cops(old_files_list, rubocop_properties["config"]["base_cops"])
        run_cops(new_files_list, rubocop_properties["config"]["all_cops"])
        run_cops(db_files_list, rubocop_properties["config"]["schema_cops"])
        rubocop_errors = get_errors(new_changes)
        results = get_error_content_details(rubocop_errors)
        error_content = results[0]
        error_message = results[1]
        if (!error_content.empty? and !error_message.empty?)
            content = "\nRubocop Errors\n"
            content += error_content + "\n" + error_message
            File.write('RubocopErrors.txt',  content)
        end
    end

    desc "Run Rubocop Performance Cops"
    task :performance_cops do
        new_changes = get_changes_in_pr_from_json()
        puts "New Changes in PR"
        puts new_changes
        run_performance_cops(new_changes.keys, 'rubocop_performance.yml', 'changed_files')
        run_fasterer_performance_cops(new_changes.keys, 'fasterer_files')
        rubocop_errors = get_errors(new_changes)
        results = get_error_content_details(rubocop_errors)
        error_content, error_message = results
        if (!error_content.empty? and !error_message.empty?)
            content = "\nRubocop Performance Errors\n"
            content += error_content + "\n" + error_message
            File.write('RubocopPerformanceErrors.txt', content)
        end
    end

    private 

    def get_error_content_details(rubocop_errors)
        error_content = ""
        error_message = ""
        unless rubocop_errors.empty?
            inspected_files = []
            errors_count = rubocop_errors.length
            c_count = 0
            w_count = 0
            e_count = 0
            f_count = 0
            break_count = 300
            for key, value in rubocop_errors
                
                file_name = key.split(":")[0]
                if !(inspected_files.include?(file_name)) 
                    error_content += "======================================\n#{file_name}\n======================================\n"
                    inspected_files << file_name
                end
                value.each do |errors|
                    error_content += errors + "\n"
                    match_count = true
                    case match_count
                    when (/.*: C:.*/.match? errors)
                        c_count += 1
                    when (/.*: W:.*/.match? errors)
                        w_count += 1
                    when (/.*: E:.*/.match? errors)
                        e_count += 1
                    when (/.*: F:.*/.match? errors)
                        f_count += 1
                    end
                end
                break_count -= 1
                if break_count == 0
                    error_content += "More than 100 errors \n"
                    break;
                end
            end

            error_message = "Inspected #{inspected_files.length} files, found #{errors_count} offences. "
            c_message = (c_count != 0) ? "convention - #{c_count}. " : ""
            w_message = (w_count != 0) ? "warning - #{w_count}. " : ""
            e_message = (e_count != 0) ? "error - #{e_count}. " : ""
            f_message = (f_count != 0) ? "fatal - #{f_count}. " : ""
            error_message += c_message + w_message + e_message + f_message
        end
        return [error_content, error_message]
    end

    def get_errors(new_changes)
        rubocop_errors = Hash.new
        changed_files_with_linenumber = []
        new_changes.each do |file_name, line_numbers|
          line_numbers.each do |line_number|
            changed_files_with_linenumber << "#{file_name}:#{line_number}:"
          end
        end
        files = Dir.glob("**/*_error.txt")

        unless (files.empty?)
            file_content = ""
            files.each do |file|
                file_content = file_content + File.read(file)
            end
            lines = file_content.split("\n")
            line_number = ""
            file_name = ""
            errors_from_file = Hash.new
            file_name_with_line_number = ""
            lines.each do |line|
                if line.include?(".rb:")
                    line_number = line.match(/(?<=:)\d+/)[0]
                    line = line.gsub(/\e\[[0-9;]*m/, '')  # Remove ANSI color codes
                    file_name = line.split(":")[0]
                    file_name_with_line_number = "#{file_name}:#{line_number}:"
                    if !(errors_from_file.keys.include? (file_name_with_line_number))
                    errors_from_file[file_name_with_line_number] = []
                    end
                end

                if (errors_from_file[file_name_with_line_number] != nil)
                    errors_from_file[file_name_with_line_number] << line
                end
            end

            errors_from_file.each do |key, value|
                if changed_files_with_linenumber.include? (key)
                    rubocop_errors[key] = value
                end
            end
        end
        return rubocop_errors
    end

    def run_cops(files_list, cop_yml)
        if(files_list != [])
            files_list = files_list.join(" ")
            error_file_name = cop_yml.gsub(".yml", "") + "_error.txt"
            `rubocop #{files_list} --config .#{cop_yml} > #{error_file_name}`
        end
    end

    def run_performance_cops(files_list, cop_yml, type)
        if(files_list != [])
            files_list = files_list.join(" ")
            error_file_name = type + "_error.txt"
            `rubocop #{files_list} --config .#{cop_yml} > #{error_file_name}`
        end
    end

    def run_fasterer_performance_cops(files_list, type)
        if(files_list != [])
            error_file_name = type + "_error.txt"
            files_list.each { |file| system("fasterer #{file} >> #{error_file_name}") }
        end
    end

    def get_files_list_new(new_changes)
        files_list = new_changes.keys()
        new_files_list = []
        old_files_list = []
        db_files_list = []
        files_list.each do |file_path, file_numbers|
            if (file_path.include? ("db/migrate"))
                db_files_list << file_path
            else
                itildesk_old_files_list = File.read('itildesk_old_rb_files.txt')
                itildesk_old_files_list = itildesk_old_files_list.split("\n")
                if(itildesk_old_files_list.include?(file_path))
                    old_files_list << file_path
                else
                    new_files_list << file_path
                end
            end 
        end
        return [new_files_list, old_files_list, db_files_list]
    end

    def get_files_list(new_changes, rubocop_enforced_date)
        files_list = new_changes.keys()
        new_files_list = []
        old_files_list = []
        db_files_list = []
        files_list.each do |file_path, file_numbers|
            if (file_path.starts_with? ("db/migrate"))
                db_files_list << file_path
            end

            output = `git log --diff-filter=A --follow --format=%aD -1 -- #{file_path}`
            output = output.strip()

            diff = 1
            if (!output.empty?)
                creation_date =  Date.parse(output)
                enforced_date =  Date.parse(rubocop_enforced_date)
                diff = enforced_date - creation_date
            end
            if(diff > 0) 
                old_files_list << file_path
            else
                new_files_list << file_path
            end
        end
        return [new_files_list, old_files_list, db_files_list]
    end

    def get_changes_in_pr_from_json()
        file_diff = File.read('PRFiles.json')
        data_hash = JSON.parse(file_diff)
        files_with_line_numbers = Hash.new{|k,v| k[v] = []}
        starting_line = 0
        lines_count = 0
        data_hash.each do|file_name, patch_content|
            if file_name.end_with?(".rb")
                files_with_line_numbers[file_name] = []
                lines = patch_content.split("\n")
                lines.each do |current_line|
                    if(current_line.include? ("@@ "))
                        patches = current_line.split("@@")
                        patches.each do |patch|
                            if(/^ .* $/.match(patch))
                                start_index = patch.index("+")
                                end_index = patch.index(",", start_index)
                                if(end_index == -1)
                                    end_index = start_index + 2
                                end

                                if(end_index.nil?)
                                    end_index = start_index + 1
                                end
                                starting_line = patch.slice(start_index + 1, end_index).to_i
                                lines_count = patch.slice(end_index + 1, patch.length - 1).to_i
                            end
                        end
                    end
                    new_current_line = ""
                    new_current_line = current_line.strip()
                    if(new_current_line.starts_with?("+") && files_with_line_numbers.keys().include?(file_name)) 
                        files_with_line_numbers[file_name] << starting_line
                        starting_line = starting_line + 1 
                    elsif(new_current_line.starts_with? ("-")) 
                        next
                    elsif(new_current_line.include? ("@@ ")) 
                        next
                    else
                        starting_line = starting_line + 1
                    end
                end
            end
        end
        files_with_line_numbers.each do |file_name, line_no|
            if (line_no.empty?)
                files_with_line_numbers.delete(file_name)
            end
        end
        return files_with_line_numbers
    end

    def get_changes_in_pr(file_names, target_branch, file_format, paths = [])
        files_with_line_numbers = Hash.new{|k,v| k[v] = []}
        starting_line = 0
        lines_count = 0

        file_names.each do |file_name|
            file_name = file_name.gsub("\"","")
            file_diff = File.read('PRFiles.txt')
            patch_content = file_diff.split("a/#{file_name} b/#{file_name}")
            next if (patch_content.nil? || patch_content.length <= 1)
            
            patch_content = patch_content[1].split("diff --git")
            patch_content = patch_content[0].split(" b/#{file_name}")
            next if (patch_content.nil? || patch_content.length <= 1)
            
            patch_content = patch_content[1]
            lines = patch_content.split("\n")
            if ([".rb", ".js"].include? file_format) 
                if((file_name.ends_with?(".rb") || file_name.end_with?(".js")) && paths.any? { |path| path.match(file_name)})
                    files_with_line_numbers[file_name] = []
                end
                next if(!((file_name.ends_with?(".rb") || file_name.ends_with?(".js")) && paths.any? { |path| path.match(file_name)}))
            elsif(file_format == ".yml")
                if(file_name.ends_with?(".yml") || file_name.ends_with?(".yaml")) 
                    files_with_line_numbers[file_name] = []
                end
            end
            next if(file_format == ".yml" && (file_format.ends_with?(".yml") || !file_name.ends_with?(".yaml"))) 
            lines.each do |current_line|
                if(current_line.include? ("@@ ")) 
                    patches = current_line.split("@@")
                    patches.each do |patch|
                        if(/^ .* $/.match(patch))
                            start_index = patch.index("+")
                            end_index = patch.index(",", start_index)
                            if(end_index == -1)
                                end_index = start_index + 2
                            end
                            starting_line = patch.slice(start_index + 1, end_index).to_i
                            lines_count = patch.slice(end_index + 1, patch.length - 1).to_i
                        end
                    end
                end
                new_current_line = ""
                new_current_line = current_line.strip()
                if(new_current_line.starts_with?("+") && files_with_line_numbers.keys().include?(file_name)) 
                    files_with_line_numbers[file_name] << starting_line
                    starting_line = starting_line + 1 
                elsif(new_current_line.starts_with? ("-")) 
                    next
                elsif(new_current_line.include? ("@@ ")) 
                    next
                else 
                    starting_line = starting_line + 1
                end
            end
        end

        files_with_line_numbers.each do |file_name, line_no|
            if (line_no.empty?)
                files_with_line_numbers.delete(file_name)
            end
        end
        return files_with_line_numbers
    end
end