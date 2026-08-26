namespace "impacted_files" do
    ###################################################################################################
    desc "Add label and comment in PR & FR ticket if changes are present in Layout File."
    ###################################################################################################
    task :layout_files do 
        @file_names = ENV["FILE_NAMES"].split("\n")
        @git_token = ENV["GIT_TOKEN"]
        @fr_token = ENV["FR_TOKEN"]
        @repo = ENV["REPO"]
        @pr_no = ENV["PR_NO"]
        @latest_commit = ENV["LATEST_COMMIT"]
        @pr_title = ENV["TITLE"]
        
        existing_labels = get_pr_labels
        label_to_add =  "CurrentUser/AccountImpact"
        if(!existing_labels.include? (label_to_add))
            add_label(label_to_add)
            existing_pr_comments = get_pr_comments
            fr_comment_to_add = "Below are the list of pages which will have impact when shared/layouts file are used with current_account & current_user variables.<ul><li>Getting started page</li><li>Login/normal page</li><li>Support/Login page</li><li>Public approval page</li><li>Public ticket page</li><li>Resque pageChecking one page in admin.*.com should be fine</li><li>Enable Box integration and check new ticket page of requester login without logging in.</li></ul>"
            sample_fr_comment = "Below are the list of pages which will have impact when shared/layouts file are used with current_account"
            if(!existing_pr_comments.join("").include? (sample_fr_comment))
                impacted_files = []
                @file_names.each do |file|
                    if (file.include? "app/views/layouts/shared/") or file.include? ("app/views/layouts/maincontent.html.erb")
                        impacted_files << file
                    end
                end
                if(impacted_files != [])
                    data = """{ \"body\": \"#{fr_comment_to_add}\", \"commit_id\": \"#{@latest_commit}\", \"path\": \"#{impacted_files.first}\", \"position\": 1 }"""
                    add_pr_file_comment(data)  
                end
            end
            notify_in_fr_ticket(fr_comment_to_add, sample_fr_comment)
            print "Layout Files are impacted. Label & Comments are added.\n"
        else  
            print "Layout Files are impacted. CurrentUser/AccountImpact Label already present.\n"
        end
    end

    # ###################################################################################################
     desc "Add label and comment in PR & FR ticket if changes are present in Gem File."
    # ################################################################################################### 
    task :gemfile do
        puts "[DEBUG] Starting gemfile task..."

        @file_names = ENV["FILE_NAMES"].split("\n")
        @git_token = ENV["GIT_TOKEN"]
        @fr_token = ENV["FR_TOKEN"]
        @repo = ENV["REPO"]
        @pr_no = ENV["PR_NO"]
        @latest_commit = ENV["LATEST_COMMIT"]
        @pr_title = ENV["TITLE"]

        puts "[DEBUG] PR Title: #{@pr_title}"

        # Adding label to the PR
        existing_labels = get_pr_labels
        label_to_add = "Gemfile.lock impact"
        if existing_labels.include?(label_to_add)
            puts "[DEBUG] Label '#{label_to_add}' already present."
            puts "Gemfile is impacted. Gemfile.lock impact Label already present."
        else
            puts "[DEBUG] Adding label '#{label_to_add}'..."
            add_label(label_to_add)
        end

        # Adding comment to the PR
        fr_comment_to_add = <<~COMMENT
                        ⚠️ Important Warning ⚠️

                        Please ensure that Gemfile and Gemfile.lock are in sync.

                        Make sure to follow these steps:
                        1️⃣ Perform regression analysis to confirm modifications.
                        2️⃣ Check the release error dashboard for inconsistencies.

                        🔄 Sync the files properly before merging!
                    COMMENT
        existing_pr_comments = get_pr_comments_in_file
        if existing_pr_comments.join("").include?(fr_comment_to_add.strip)
            puts "[DEBUG] PR already contains the warning comment."
        else
            puts "[DEBUG] Adding inline PR comment for Gemfile..."
            data = JSON.generate({
                                   body: fr_comment_to_add,
                                   commit_id: @latest_commit,
                                   path: "Gemfile",
                                   position: 1
                                 })

            add_pr_file_comment(data)
        end

        puts "[DEBUG] Calling FR notifier..."
        notify_warn_message_in_fr(@pr_title)
    end

    # Adds a warning comment in FR ticket if not already present,
    # based on FR IDs extracted from the pull request title.
    #
    # @param pr_title [String] The pull request title containing one or more FR IDs (e.g., "FR-1234").
    def notify_warn_message_in_fr(pr_title)
        puts "[DEBUG] Checking for FR IDs in PR title..."
        fr_ids = pr_title.scan(/\w+-\d+/)
        if fr_ids.empty?
            abort('[ERROR] No FR Ticket present. So CI Comment cannot be added.')
        end

        fr_ids.each do |fr_id|
            issue_detail = get_fr_issue_details(fr_id)
            puts "[DEBUG] Issue detail: #{issue_detail}"

            existing_fr_comments_response = get_fr_comments(fr_id, issue_detail)
            existing_comments_array = existing_fr_comments_response["comments"]

            warning_present = existing_comments_array.any? do |comment|
                comment["content"].include?("<strong><em><u> ⚠️ Important Warning ⚠️") &&
                  comment["user_id"].eql?(22229) # 22229 => Freshservice-runway bot ID
            end

            if warning_present
                puts "[DEBUG] FR already has the warning comment."
            else
                puts "[DEBUG] Adding warning comment to FR..."
                fr_warning_message = "<strong><em><u> ⚠️ Important Warning ⚠️ </u></em></strong><br><br>
              Please ensure that <strong>Gemfile</strong> and <strong>Gemfile.lock</strong> are in sync.<br><br>
              <strong>Make sure to follow these steps:</strong><br>
              1️⃣ Perform <strong>regression analysis</strong> to confirm modifications.<br>
              2️⃣ Check the <strong>release error dashboard</strong> for inconsistencies.<br><br>
              🔄 Sync the files properly before merging!<br><br>
              <strong>📝 NOTE:</strong> If the Gemfile changes are reverted, please ignore this comment.<br>"
                begin
                    comment_payload = { content: fr_warning_message }
                    add_fr_comment(fr_id, comment_payload, issue_detail)
                rescue => e
                    puts "[ERROR] Failed to add comment for FR #{issue_id}: #{e.message}"
                end
            end
        end
        puts "Gemfile is impacted. Label & Comments are added."
    end

    # ###################################################################################################
    desc "Add comment in PR & FR ticket if there are Memory leaks present in Gem File."
    # ###################################################################################################
    task :gemfile_memory_leak do
        puts "📌 Running bundler-leak on PR changes..."
        `bundle exec bundler-leak --update`
        `bundle leak check >> gemfile_memory_leak.txt`
        new_report = File.read('gemfile_memory_leak.txt')
        puts "📌 Current branch Gemfile vulnerabilities:\n #{new_report}"

        `aws s3 cp s3://fservice-test/repository/itildesk/gemfile_memory_leak_prestaging.txt gemfile_memory_leak_prestaging.txt`
        base_report = File.read('gemfile_memory_leak_prestaging.txt')
        puts "📌 Prestaging Gemfile vulnerabilities:\n #{base_report}"

        # Compare reports and find new vulnerabilities
        base_vulns = base_report.split("\n").sort
        new_vulns = new_report.split("\n").sort

        new_issues = new_vulns - base_vulns
        if new_issues.any?
            File.write('gemfile_vulnerabilities.txt', new_issues)
        end
    end
    # ###################################################################################################
    desc "Add  comment in PR & FR ticket if changes are present in itil_drag_drop_custom_fields File."
    # ################################################################################################### 
    task :itil_drag_drop_custom_fields do 
        @file_names = ENV["FILE_NAMES"].split("\n")
        @git_token = ENV["GIT_TOKEN"]
        @fr_token = ENV["FR_TOKEN"]
        @repo = ENV["REPO"]
        @pr_no = ENV["PR_NO"]
        @latest_commit = ENV["LATEST_COMMIT"]
        @pr_title = ENV["TITLE"]

        existing_labels = get_pr_labels
        label_to_add =  "itil_drag_drop_custom_fields impact"
        if(!existing_labels.include? (label_to_add))
            add_label(label_to_add)
            existing_pr_comments = get_pr_comments
            fr_comment_to_add = "Changes in public/javascripts/itil/itil_drag_drop_custom_fields.js file are detected.<br><b>Impact places:</b><ol><li>TPCR form fields</li><li>Service catalog</li><li>Employee Onboarding and Offboarding</li>"
            fr_comment_to_add+= "<li>Employee Onboarding in support portal(both v1 and v2)</li><li>Employee Offoarding in support portal in v2 only</li>"
            fr_comment_to_add+= "<li>Timesheet</li><li>Vendor fields</li><li>purchase order</li><li>User Fields</li><li>Software fields</li></ol>"
            if(!existing_pr_comments.join("").include? (fr_comment_to_add))     
                data = """{ \"body\": \"#{fr_comment_to_add}\", \"commit_id\": \"#{@latest_commit}\", \"path\": \"public/javascripts/itil/itil_drag_drop_custom_fields.js\", \"position\": 1 }"""
                add_pr_file_comment(data)         
            end
            notify_in_fr_ticket(fr_comment_to_add, fr_comment_to_add)
            print "itil_drag_drop_custom_fields file is impacted. Label & Comments are added.\n"
        else  
            print "itil_drag_drop_custom_fields file is impacted. itil_drag_drop_custom_fields impact Label already present.\n"
        end
    end
    # ###################################################################################################
    desc "Add comment in PR & FR ticket if changes are present in db/migrate File."
    # ###################################################################################################
    task :db_migrate do
        @file_names = ENV["FILE_NAMES"].to_s.split("\n")
        @fr_token   = ENV["FR_TOKEN"]
        @pr_number  = ENV["PR_NUMBER"]
        @pr_title   = ENV["TITLE"]
    
        # Get FR IDs from PR title
        fr_ids = @pr_title.scan(/FS-\d{1,6}/)
        if fr_ids.empty?
          abort('[ERROR] No FR Ticket present. So CI Comment cannot be added.')
        else
          puts "[DEBUG] FR IDs: #{fr_ids}"
        end
    
        # Get issue ids for the FR IDs
        valid_fr_details = []
        fr_ids.each do |fr_id|
          issue_details = get_fr_issue_details(fr_id)
          if issue_details.nil?
            puts "[ERROR] Invalid FR Ticket: #{fr_id}."
            next
          end
          valid_fr_details << { fr_id: fr_id, issue_details: issue_details }
        end
    
        if valid_fr_details.empty?
          abort('[ERROR] No valid FR Ticket present. So CI Comment cannot be added.')
        else
          puts "[DEBUG] Valid FR Tickets: #{valid_fr_details}"
        end
    
        # Filter migration files
        migration_files = @file_names.select { |f| f.start_with?("db/migrate/") }
    
        if migration_files.any?
          puts "✅ Migration file detected: #{migration_files.join(', ')}"
    
          migration_files_list_html = "<ul>\n" +
            migration_files.map { |file| "<li>#{file}</li>" }.join("\n") +
            "\n</ul>"
    
          warning_comment = {
            "content" => %Q(
              <p>⚠️ Migration File Detected in PR <strong>#{@pr_number}:</strong></p>
              <p style="margin-top: .5em;">Files changed:</p>
              #{migration_files_list_html}
              <p style="margin-top: 1em;">Please ensure that these migration files are carefully reviewed and thoroughly tested.</p>
              <p style="margin-top: 1em;">If you plan to execute the <strong>migration using LHM</strong>, kindly set the field <strong><code>'Migration Scripts present?'</code></strong> to <strong>NO</strong>.</p>
            )
          }
    
          valid_fr_details.each do |ticket|
            issue_id = ticket[:issue_details]["issue"]["id"]
    
            # Update custom field in FR
            custom_field_data = {
              "issue" => {
                "custom_field" => {
                  "cf_migration_file_link" => "Yes"
                }
              }
            }
            puts "[DEBUG] Updating custom field in FR: #{issue_id}"
            update_workitem_checklist(issue_id, custom_field_data)
            puts "[DEBUG] Custom field updated in FR: #{issue_id}"
    
            # Fetch existing comments
            existing_comments = get_fr_comments(issue_id, ticket[:issue_details])
            puts "[DEBUG] Existing comments in FR: #{existing_comments}"
            target_comment = existing_comments["comments"].find do |comment|
                puts "[DEBUG] Comment user ID: #{comment["user_id"]}"
                puts "[DEBUG] Comment content: #{comment["content"]}"
              comment["user_id"].to_s == "22229" &&    # 22229 => Freshservice-runway bot ID
              comment["content"].to_s.start_with?("<p>⚠️ Migration File Detected in PR")
            end
    
            if target_comment.nil?
                puts "[DEBUG] Adding new warning comment for ticket #{ticket[:fr_id]}"
                add_fr_comment(issue_id, warning_comment, ticket[:issue_details])
              else
                puts "[DEBUG] Updating existing warning comment for ticket #{ticket[:fr_id]} (ID: #{target_comment["id"]})"
                # Extract only file names from <li>...</li>
                migration_files_in_comment =
                  target_comment["content"].scan(/<li>(.*?)<\/li>/).flatten.map(&:strip)
              
                puts "[DEBUG] Files from comment: #{migration_files_in_comment.inspect}"
                puts "[DEBUG] Files from PR: #{migration_files.inspect}"
              
                if migration_files_in_comment == migration_files
                  puts "[DEBUG] Skipping update — content is already up to date for ticket #{ticket[:fr_id]} (ID: #{target_comment["id"]})"
                else
                  puts "[DEBUG] Updating existing warning comment for ticket #{ticket[:fr_id]} (ID: #{target_comment["id"]})"
                  edit_fr_comment(target_comment["id"], warning_comment)
                end
              end
            end
        else
          puts "[DEBUG] ❌ No migration changes"
        end
    end
end

private
def get_pr_labels
    existing_label_names = []
    response = `curl -L -H "Authorization: token #{@git_token}" \
        -H "Content-Type: application/json" \
        "https://api.github.com/repos/freshdesk/#{@repo}/issues/#{@pr_no}/labels"`
    labels = JSON.parse(response)
    labels.each do |label|
        existing_label_names << label["name"]
    end
    existing_label_names
end

def add_label(label_to_add)
    return `curl -X POST -H "Authorization: token #{@git_token}" \
    -H "Content-Type: application/json" \
    -d '{"labels": ["'"#{label_to_add}"'"]}' \
    "https://api.github.com/repos/freshdesk/#{@repo}/issues/#{@pr_no}/labels"`
end

def get_pr_comments
    existing_comments = []
    response = `curl -L -H "Authorization: token #{@git_token}" \
    -H "Content-Type: application/json" \
    "https://api.github.com/repos/freshdesk/#{@repo}/issues/#{@pr_no}/comments"`
    comments = JSON.parse(response)
    comments.each do |comment|
        existing_comments << comment["body"]
    end
    existing_comments
end

# --- Fetch all comments from PR
# @return [Array<String>] An array of comment bodies from the pull request.
def get_pr_comments_in_file
    existing_comments = []
    response = `curl -L -H "Authorization: token #{@git_token}" \
    -H "Content-Type: application/json" \
    "https://api.github.com/repos/freshdesk/#{@repo}/pulls/#{@pr_no}/comments"`
    puts "response: #{response}"
    comments = JSON.parse(response)
    comments.each do |comment|
        existing_comments << comment["body"]
    end
    existing_comments
end

def add_pr_file_comment(comment_to_add)
    return `curl -X POST -H "Authorization: token #{@git_token}" \
    -H "Content-Type: application/json" \
    -d '#{comment_to_add}' \
    "https://api.github.com/repos/freshdesk/#{@repo}/pulls/#{@pr_no}/comments"`
end

def get_all_fr_users
    users = []
    page = 1
    response = `curl -X GET \
    "https://freshworks.freshrelease.com/FS/users?per_page=250&page=#{page}" \
    -H 'authorization: Token #{@fr_token}' \
    -H 'content-type: application/json'`
    response = JSON.parse(response)
    response["users"].each{|x| users << x["name"]}
    page += 1
    while page <= response["meta"]["total_pages"]
        response = `curl -X GET \
        "https://freshworks.freshrelease.com/FS/users?per_page=250&page=#{page}" \
        -H 'authorization: Token hyWqDzx1pfVma8byDqhFpQ' \
        -H 'content-type: application/json'`
        response = JSON.parse(response)
        response["users"].each{|x| users << x["name"]}
        page += 1
    end
    users.flatten
end

def get_fr_issue_details(fr_id)
    response = `curl -X GET \
        "https://freshworks.freshrelease.com/FS/issues/#{fr_id}" \
        -H 'authorization: Token #{@fr_token}' \
        -H 'content-type: application/json'`
    JSON.parse(response)
end

def get_fr_comments(fr_id, issue_details = nil)
    issue_details = get_fr_issue_details(fr_id)["issue"]["links"]["comments"]  if issue_details.nil?
    path = issue_details["issue"]["links"]["comments"]
    response = `curl -X GET \
        "https://freshworks.freshrelease.com#{path}" \
        -H 'authorization: Token #{@fr_token}' \
        -H 'content-type: application/json'`
    JSON.parse(response)
end

# --- Update workitem checklist
# @param ticket_id [String] The ID of the FR ticket (e.g., "FR-1234").
# @param data [Hash] A hash containing the data to be updated (e.g., { "issue": { "custom_field": { "cf_migration_file_link": "Yes" } } }).
# @param token [String] The token for the Freshrelease API.
# @return [Hash] The parsed JSON response from the Freshrelease API after updating the workitem checklist.
def update_workitem_checklist(ticket_id, data)
    response = `curl -s -X PATCH "https://freshworks.freshrelease.com/FS/issues/#{ticket_id}" \
        -H "Authorization: Token #{@fr_token}" \
        -H "Content-Type: application/json" \
        -d '#{JSON.generate(data)}'`
    JSON.parse(response)
  end

#
# @param fr_id [String] The ID of the FR ticket (e.g., "FR-1234").
# @param comment_to_add [Hash] A hash containing the comment content (e.g., { content: "Some message" }).
# @param issue_details [Hash, nil] Optional pre-fetched issue details. If not provided, it fetches the details.
# @return [Hash] The parsed JSON response from the Freshrelease API after posting the comment.
def add_fr_comment(fr_id, comment_to_add, issue_details = nil)
    puts "Adding comment in FR..."

    issue_details = get_fr_issue_details(fr_id)["issue"]["links"]["comments"] if issue_details.nil?
    path = issue_details["issue"]["links"]["comments"]

    response = `curl -X POST \
    "https://freshworks.freshrelease.com#{path}" \
    -H 'authorization: Token #{@fr_token}' \
    -H 'content-type: application/json' \
    -d #{JSON.generate(comment_to_add.to_json)}`

    puts "response: #{response}"
    JSON.parse(response)
end

def edit_fr_comment(comment_id, comment_to_add)
    response = `curl -X PATCH \
        "https://freshworks.freshrelease.com/FS/comments/#{comment_id}" \
        -H 'authorization: Token #{@fr_token}' \
        -H 'content-type: application/json' \
        -d #{JSON.generate(comment_to_add.to_json)}`
    JSON.parse(response)
end

def notify_in_fr_ticket(comment_to_add, sample_fr_comment)
    fr_ids = @pr_title.scan(/\w+-\d+/)
    abort('No FR Ticket present. So CI Comment cannot be added.') unless fr_ids
    all_fr_ids_details = Hash.new
    fr_ids.each do |fr_id|
        issue_details = get_fr_issue_details(fr_id)
        all_fr_ids_details[issue_details["issue"]["id"]] = issue_details
    end
    if all_fr_ids_details
        all_fr_users = get_all_fr_users
    end
    existing_fr_comments = get_fr_comments(fr_ids[0], all_fr_ids_details.first[1])
    if !existing_fr_comments.include?(sample_fr_comment)
        all_fr_ids_details.each do |issue_id, issue_details|
            owner_id = issue_details['issue']['owner_id']
            begin
                qa_owner_id = all_fr_users.select{|x| x['name'] == issue_details['issue']['custom_field']['cf_qa_owner'].strip}.first['id']
            rescue
                qa_owner_id = 1992 # By default Karthik Ramu will be added.
            end
            notify_message = "<br><span class=\"at-users text--ultra-semibold link-color\" data-id=\"#{owner_id}\"></span><br><span class=\"at-users text--ultra-semibold link-color\" data-id=\"#{qa_owner_id}\"></span>"
            comment_to_add += notify_message
            add_or_edit_fr_comment(issue_id, comment_to_add, existing_fr_comments, issue_details)
        end
    end
end

def add_or_edit_fr_comment(issue_id, comment_to_be_added, existing_fr_comments = nil, issue_details = nil, replace_content = false)
    existing_fr_comments = get_fr_comments(issue_id) if existing_fr_comments.nil?
    fr_comment = Hash.new
    if (existing_fr_comments["comments"] == [] || (existing_fr_comments["comments"].group_by{|x| x["content"].include?("CI CHECKLIST:")}[true]).nil?)
        fr_comment = { :comment => { :content => "<strong><em><u> CI CHECKLIST: </u></em></strong> <br> #{comment_to_be_added}"}}
        add_fr_comment(issue_id, fr_comment, issue_details)
    elsif (replace_content == true)
        response = existing_fr_comments["comments"].group_by{|x| x["content"].include?("CI CHECKLIST:")}[true][0]
        comment_id = response["id"]
        fr_comment = { :comment => { :content => "#{comment_to_be_added}" }}
        edit_fr_comment(comment_id, fr_comment)
    else
        response = existing_fr_comments["comments"].group_by{|x| x["content"].include?("CI CHECKLIST:")}[true][0]
        comment_id = response["id"]
        available_comment = response["content"]
        fr_comment = { :comment => { :content => "#{available_comment}<br>#{comment_to_be_added}" }}
        edit_fr_comment(comment_id, fr_comment)
    end
end
