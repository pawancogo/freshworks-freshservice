namespace "custom_translations" do
    task :run do 
        # target_branch = ENV["TARGET_BRANCH"]
        @module_names = get_module_names
        # get_diff(target_branch)
        get_diff_from_json()
    end

    def get_module_names
        module_names = Hash.new
        module_names["Change_Advisory_Board"] = "Change Advisory Board"
        module_names["Change_Advisory_Boards"] = "Change Advisory Boards"
        module_names["change_advisory_board"] = "change advisory board"
        module_names["change_advisory_boards"] = "change advisory boards"
        module_names["configuration_item"] = "configuration item"
        module_names["configuration_items"] = "configuration items"
        module_names["Configuration_Item"] = "Configuration Item"
        module_names["Configuration_Items"] = "Configuration Items"
        module_names["service_request"] = "service request"
        module_names["service_requests"] = "service requests"
        module_names["Service_Request"] = "Service Request"
        module_names["Service_Requests"] = "Service Requests"
        module_names["service_item"] = "service item"
        module_names["service_items"] = "service items"
        module_names["Service_Item"] = "Service Item"
        module_names["Service_Items"] = "Service Items"
        module_names["service_catalog"] = "service catalog"
        module_names["Service_Catalog"] = "Service Catalog"
        module_names["service_catalogs"] = "service catalogs"
        module_names["Service_Catalogs"] = "Service Catalogs"
        module_names["service_category"] = "service category"
        module_names["service_categories"] = "service categories"
        module_names["Service_Category"] = "Service Category"
        module_names["Service_Categories"] = "Service Categories"
        module_names["ticket"] = "ticket"
        module_names["tickets"] = "tickets"
        module_names["Ticket"] = "Ticket"
        module_names["Tickets"] = "Tickets"
        module_names["problem"] = "problem"
        module_names["problems"] = "problems"
        module_names["Problem"] = "Problem"
        module_names["Problems"] = "Problems"
        module_names["release"] = "release"
        module_names["releases"] = "releases"
        module_names["Release"] = "Release"
        module_names["Releases"] = "Releases"
        module_names["contract"] = "contract"
        module_names["contracts"] = "contracts"
        module_names["Contract"] = "Contract"
        module_names["Contracts"] = "Contracts"
        module_names["CI"] = "CI"
        module_names["CIs"] = "CIs"
        module_names["ci"] = "ci"
        module_names["cis"] = "cis"
        module_names["asset"] = "asset"
        module_names["assets"] = "assets"
        module_names["Asset"] = "Asset"
        module_names["Assets"] = "Assets"
        module_names["solution"] = "solution"
        module_names["solutions"] = "solutions"
        module_names["Solution"] = "Solution"
        module_names["Solutions"] = "Solutions"
        module_names["change"] = "change"
        module_names["changes"] = "changes"
        module_names["Change"] = "Change"
        module_names["Changes"] = "Changes"
        module_names["incident"] = "incident"
        module_names["incidents"] = "incidents"
        module_names["Incident"] = "Incident"
        module_names["Incidents"] = "Incidents"
        module_names["announcement"] = "announcement"
        module_names["announcements"] = "announcements"
        module_names["Announcement"] = "Announcement"
        module_names["Announcements"] = "Announcements"
        module_names["role"] = "role"
        module_names["roles"] = "roles"
        module_names["Role"] = "Role"
        module_names["Roles"] = "Roles"
        module_names["cab"] = "cab"
        module_names["cabs"] = "cabs"
        module_names["CAB"] = "CAB"
        module_names["CABs"] = "CABs"
        module_names["requester"] = "requester"
        module_names["requesters"] = "requesters"
        module_names["Requester"] = "Requester"
        module_names["Requesters"] = "Requesters"
        module_names["contact"] = "contact"
        module_names["contacts"] = "contacts"
        module_names["Contact"] = "Contact"
        module_names["Contacts"] = "Contacts"
        module_names["agent"] = "agent"
        module_names["agents"] = "agents"
        module_names["Agent"] = "Agent"
        module_names["Agents"] = "Agents"
        module_names["department"] = "department"
        module_names["departments"] = "departments"
        module_names["Department"] = "Department"
        module_names["Departments"] = "Departments"
        module_names["company"] = "company"
        module_names["companies"] = "companies"
        module_names["Company"] = "Company"
        module_names["Companies"] = "Companies"

        module_names
    end

    def check_placeholder(value) 
        value = value.gsub("\"","")
        value = value.gsub("+ ","")
        value = value.gsub("+\t","")
        value = value.strip()
        wrong_modules = Hash.new
        @module_names.each do |module_key, module_value|
            value = " #{value} "
            module_value = " #{module_value} "
            if(module_value.include? (" ") and value.include? (module_value)) 
                wrong_modules[module_key] = module_value
                value = value.gsub(module_value, "")
                next
            end
            wrong_modules[module_key] = module_value if(value.include? (module_value)) 
        end
        wrong_modules
    end

    def get_diff_from_json()
        file_path = 'config/locales/en.yml'
        missing_lines = []
        html_content = "Placeholders check in en.yml\n\n"
        wrong_modules_present = false
        file_diff = File.read('PRFiles.json')
        data_hash = JSON.parse(file_diff)
        diff_patch = data_hash[file_path]
        starting_line = 0
        line_numbers = []
        lines = diff_patch.split("\n")
        if(lines.length > 1) 
            lines.slice!(0..4)
        end
        values = []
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
            if(new_current_line.starts_with?("+ ")) 
                line_numbers << starting_line
                wrong_modules = check_placeholder(new_current_line)
                new_current_line = new_current_line.gsub("+ ","")
                if(!wrong_modules.empty?) 
                    missing_lines << new_current_line
                end
                wrong_modules.each do |key, value|
                    wrong_modules_present = true
                    html_content += "="*150
                    html_content += "\nLine No:#{starting_line.to_s} \nFile Path: #{file_path}\nLine Content: #{new_current_line}\nPlaceholder missing module name: #{value}\nModule key for replace: #{key}\n"
                end
                starting_line = starting_line + 1
            elsif (new_current_line.starts_with?("-")) 
                next
            elsif (new_current_line.include?("@@ ")) 
                next
            else 
                starting_line = starting_line + 1
            end
        end
        if (wrong_modules_present)
            File.write('Custom-Translations.txt', html_content )
        end
    end

    def get_diff(target_branch)
        files = ['config/locales/en.yml', 'frontend/translations/en.json']
        missing_lines = []
        html_content = "Placeholders check in en.yml\n\n"
        wrong_modules_present = false
        files.each do |file_path|
            `git diff origin/#{target_branch} #{file_path} > en_yml_changes.txt`
            starting_line = 0
            line_numbers = []
            file_content = File.read("en_yml_changes.txt")
            lines = file_content.split("\n")
            if(lines.length > 1) 
                lines.slice!(0..4)
            end
            
            values = []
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
                if(new_current_line.starts_with?("+ ")) 
                    line_numbers << starting_line
                    wrong_modules = check_placeholder(new_current_line)
                    new_current_line = new_current_line.gsub("+ ","")
                    if(!wrong_modules.empty?) 
                        missing_lines << new_current_line
                    end
                    wrong_modules.each do |key, value|
                        wrong_modules_present = true
                        html_content += "="*150
                        html_content += "\nLine No:#{starting_line.to_s} \nFile Path: #{file_path}\nLine Content: #{new_current_line}\nPlaceholder missing module name: #{value}\nModule key for replace: #{key}\n"
                    end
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
        if (wrong_modules_present)
            File.write('Custom-Translations.txt', html_content )
        end
    end
end