module JiraHelper
  include HashUtil
	def create_installed_application(account)
    @application = FactoryBot.build(:application, :name => "jira",
                                    :display_name => "jira",
                                    :listing_order => 5,
                                    :options => {},
                                    :application_type => "jira")
    @application.save(validate: false)
    installed_application = FactoryBot.build(:installed_application, 
      "application_id" => @application.id,
      "account_id" => account.id, 
      "configs" => { :inputs => { 
      "title" => "Atlassian Jira", 
      "domain" => "https://freshbugs.atlassian.net",
      "username" => "admin@freshbugs.com",
      "jira_note" => "rspec Testing Ticket",
      "jira_status_sync" => "update_status_in_fd",
      status: {
        ticket_mapping: {
          "2" => "To Do",
          "3" => "Selected for Development",
          "4" => "Dev in progress",
          "5" => "Done"
        }
      },
      "password" => "NITjHlMNHEcQvV5dHr/W4SRocQXjQMNf93TsjegH7xjE2e/owPx6pWUOCLDA
      +kDomIpjhD1IG60WDmEcOSePYWsOAfgCoduZVT0txheGfaR8DFBxfHBaFhsA
      EYMogVN4uGy2Z1j4dsftKUJmiShRD8tHhdIOB8m/7ooFIelFLDiCcux88OVA
      kglXd0jyv0+fmP08M6vZTJhS3OsMNyIyMJlHuZPhuW831ZhogwTXzBRcUSQK
      QnQ1A9vjvZd6DmISgjPPaPO+Jx3aEYuR5W5nVIMuIW3o+AkWxHbQ+mPtHVnl
      VJ5B+X9VEelVmdpko0NYcMPgW9kVBYjU0hJdbDzdUA==",
      "auth_key" => digest_hash("https://freshbugs.atlassian.net"+Time.now.to_s),
      "customFieldId" => "customfield_10041" } }
      )
    installed_application.save(validate: false)
    installed_application
  end

  def create_params
    {
      domain: "https://freshbugs.atlassian.net",
      local_integratable_id: @ticket.id,
      local_integratable_type: "Helpdesk::Ticket",
      application_id: @installed_application.application_id,
      body: {
        fields: {
          project: { id:"10000" },
          issuetype:{ id:"10004" },
          summary: "Whats wrong with my email?",
          assignee: { name:"admin" },
          reporter: { name:"admin" },
          customfield_10041: [{ id:"10016" }],
          customfield_10045: "multiline",
          customfield_10046: "singleline",
          customfield_10047: 10016,
          description: "Regards, Andrea\r\n "
        },
        authenticity_token:"ocCXkNIWLOM9mtGKTVuvjNO2uOVV1aLLiYkqv/faiHE="
      }.to_json
    }
  end

  def unlink_params(integrated_resource)
    { :id => integrated_resource.id, 
      :remote_key => "#{integrated_resource.remote_integratable_id}", 
      :ticket_data => "##{@ticket.id} (http://#{@request.host}/helpdesk/tickets/#{@ticket.id}) - rspec testing" }
  end


  def update_params(integrated_resource)
    { :ticket_data => "##{@ticket.id} (http://#{@request.host}/helpdesk/tickets/#{@ticket.id}) - rspec testing",
      :local_integratable_id => @ticket.id, 
      :local_integratable_type => "issue-tracking", 
      :remote_key => "#{integrated_resource.remote_integratable_id}", 
      :application_id => @installed_application.application_id }
  end

  def notify_params(integrated_resource)
    {
      "webhookEvent" => "jira:issue_updated", 
      "timestamp" => DateTime.now.strftime('%Q').to_i, 
      "issue" => {
        "key" => integrated_resource.remote_integratable_id, 
        "fields" => {
          "status" => {
            "name" => "Done"
          }
        }
      }, 
      "auth_key" => @installed_application.configs_auth_key, 
      "user" => {
        "emailAddress" => @installed_application.configs_username, "displayName" => @agent.name
      }, 
      "changelog" => {
        "id" => "10300", "items" => [
          {"field" => "resolution","fieldtype" => "jira","fieldId" => "resolution","from" => nil,"fromString" => nil,"to" => "10000","toString" => "Done"}, 
          {"field" => "status","fieldtype" => "jira","fieldId" => "status","from" => "10001","fromString" => "Selected for Development","to" => "10002","toString" => "Done"}
        ]
      },
      format: :json
    }
  end

  def get_array_custom_field_value(arr_custom_field_type, allowed_values)
    temp_array = []
    temp_array.push("Example Label") if arr_custom_field_type == "com.atlassian.jira.plugin.system.customfieldtypes:labels"
    temp_array.push({ "name" => "sathappan@freshdesk.com" }) if arr_custom_field_type == "com.atlassian.jira.plugin.system.customfieldtypes:multiuserpicker" 
    temp_array.push({ "name" => "users" }) if arr_custom_field_type == "com.atlassian.jira.plugin.system.customfieldtypes:multigrouppicker"
    temp_array.push({ "name" => "1.0" }) if arr_custom_field_type == "com.atlassian.jira.plugin.system.customfieldtypes:multiversion"
    if arr_custom_field_type == "com.atlassian.jira.plugin.system.customfieldtypes:multiselect"
      allowed_values.each do |allowed_value_hash|
        temp_array.push({ "value" => allowed_value_hash["value"] })
      end
    end
    temp_array
  end

  def get_custom_field_value(custom_field_type, schema_custom = nil, schema_allowed_values = nil)
    value = rand(10) if custom_field_type == "number"
    value = get_array_custom_field_value(schema_custom, schema_allowed_values) if custom_field_type == "array"
    value = "Some random string " if custom_field_type == "string"
    value
  end

  #returns an array of the form
  #[ "customfield_10008" => [ {"value" => "red" }, {"value" => "blue" }, {"value" => "green" }]
  # "customfield_10009" => [ {"name" => "jsmith" }, {"name" => "bjones" }, {"name" => "tdurden" }]
  # "customfield_10006" => ["examplelabel1", "examplelabel2"],
  # "customfield_10004" => "example text" ,
  # "customfield_10005" => 10 ]
  def get_custom_fields(project_id = "10000", type_id = "100001") #should call this only once, costly API call and gets blocked on short successive calls.
    custom_fields_arr = []
    field_data = {
      :username => @installed_application[:configs][:inputs]['username'],
      :password => "opmanager123",
      :domain => @installed_application[:configs][:inputs]['domain'],
      :rest_url => "rest/api/latest/issue/createmeta?expand=projects.issuetypes.fields&projectIds="+project_id+"&issuetypeIds="+type_id,
      :method => "get",
      :content_type => "application/json"
    }
    request_proxy = HttpRequestProxy.new
    custom_data = request_proxy.fetch(field_data, nil)
    custom_data_json = ActiveSupport::JSON.decode(custom_data[:text])
    unless custom_data_json["projects"][0]["issuetypes"].blank?
      custom_data_json["projects"][0]["issuetypes"][0]["fields"].each do |field_key, field_value|

        if field_value["required"] == true && field_value["schema"]["customId"]
          custom_field_id = "customfield_"+"#{field_value['schema']['customId']}"
          custom_field_value = get_custom_field_value(field_value["schema"]["type"], field_value["schema"]["custom"], field_value["allowedValues"])
          custom_fields_arr.push({ custom_field_id => custom_field_value })
        end
      end
    end
    custom_fields_arr
  end
end