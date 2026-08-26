class Integrations::JiraWebhook
  include Integrations::Jira::Api
  
  attr_accessor :updated_entity_type, :notification_cause, :updated_time, :params, :options

  def initialize(params,http_request_proxy = nil, options = {})
    if(http_request_proxy)  
      @installed_app = params
      @http_request_proxy = http_request_proxy
      self.options = options
    else
      self.params = params
      self.parse_jira_webhook(params)
    end
  end

  def register_webhooks
    current_url = @installed_app.account.url_protocol+"://"+@installed_app.account.full_domain +
                   "/integrations/jira_issue/notify?auth_key="+@installed_app[:configs][:inputs][:auth_key]
    req_data = {
          "name" => "#{AppConfig["app_name"]} webhook",
          "url"  =>  current_url,
          "events" =>  [
              # "jira:issue_created",
              "jira:issue_updated",
              # "jira:issue_deleted",
              # "jira:worklog_updated"
              "comment_created"
          ],
          "excludeIssueDetails" => false
        }
    webhook_data = construct_params_for_http(:register_webhooks)
    webhook_data[:body] = req_data.to_json
    make_rest_call(webhook_data, nil)
  end

  def delete_webhooks
    all_webhooks = available_webhooks
    all_webhooks.each do |webhook|
      if webhook["url"].include?("/#{Account.current.full_domain}/integrations/jira_issue/notify")
        webhook_delete = construct_params_for_http(:delete_webhooks,webhook["self"].split('/')[-1],options)
        make_rest_call(webhook_delete, nil)
      end
    end
  end

  def create_webhooks
    delete_webhooks
    register_webhooks
  end

  def available_webhooks
    webhook_data = construct_params_for_http(:available_webhooks,nil,options)
    res_data = make_rest_call(webhook_data, nil)
    unless(res_data[:exception])
      res_data[:json_data]
    else
      []
    end
  end

  def parse_jira_webhook(params)
    epoch_time = params["timestamp"].to_i / 1000
    self.updated_time = Time.at(epoch_time.to_i)
    # self.updated_fields = params["updatedFields"]

    parse_matches = /(jira):(issue)?_?(.*)/.match(params["webhookEvent"])
    unless(parse_matches.blank?)
      if(parse_matches[3] == "updated") # Pure issue related change.
        if(params["changelog"] && params["changelog"]["items"].collect{ |m| m["field"]}.include?("status"))
            self.params["updated_entity_type"] = self.updated_entity_type = "issue"
            self.params["notification_cause"] = self.notification_cause = "added when status is changed"
        elsif(params["comment"])
            self.params["updated_entity_type"] = self.updated_entity_type = "comment"
            self.params["notification_cause"] = self.notification_cause = (params["comment"]["created"]==params["comment"]["updated"]) ? "added" : "edited"
        end
      end
    end
  end
  # rubocop:disable PerceivedComplexity
  # rubocop:disable CyclomaticComplexity
  def update_local(installed_application, remote_integratable_id, selected_key = nil)
    notify_values = []
    config_options = installed_application.configs[:inputs]
    comment_sync = config_options["jira_comment_sync"]
    account = installed_application.account
    if comment_sync == "Persist scope from JIRA"
      comment_sync = (self.params["comment"] && self.params["comment"]["visibility"] && self.params["comment"]["visibility"]["value"]) ? "add_private_note_in_fd" : "add_public_note_in_fd"
    end
    if selected_key && selected_key["toString"]
      resource = installed_application.integrated_resources.find_by(remote_integratable_id: remote_integratable_id)
      return resource.update_attribute('remote_integratable_id',selected_key["toString"])
    elsif comment_sync != "none" && !params["comment"].blank?
      self.params["installed_application_id"] = installed_application.id
      notify_values = get_notify_values_for_pcr_modules(account, 'comment', comment_sync, config_options)
      if self.params["comment"]["author"]
        email = self.params["comment"]["author"]["emailAddress"]
        name =  self.params["comment"]["author"]["displayName"]
      end
    elsif self.params["updated_entity_type"] == "issue" and self.params["notification_cause"] != "updated" # Any notification other than update notification will be propagated to Freshdesk.  Even if we encouter any non-status related notification the same status will be updated one more time in Freshdesk, which is ok.
      notify_values = get_notify_values_for_pcr_modules(account, 'status', config_options["jira_status_sync"], config_options)
      if self.params["user"]
        email = self.params["user"]["emailAddress"]
        name =  self.params["user"]["displayName"]
      end
    end
    create_a_contact(installed_application,email,name) if email && name
    Rails.logger.debug "update_local #{notification_cause}, #{updated_entity_type}, #{notify_values}, installed_application #{installed_application}"
    obj_mapper = Integrations::ObjectMapper.new(installed_application)

    params["admin"] = account.account_managers.first
    notify_values.each do |notify_value| 
      self.params["comment"] = "" unless params["comment"]
      status_mapping = nil
      case notify_value.to_sym
      when :update_status_in_fd
        status_mapping = config_options[:status][:ticket_mapping]
      when :update_status_in_problem
        status_mapping = config_options[:status][:problem_mapping]
      when :update_status_in_change
        status_mapping = config_options[:status][:change_mapping]
      when :update_status_in_release
        status_mapping = config_options[:status][:release_mapping]
      else
      end
      if notify_value
        data = obj_mapper.map_it(installed_application.account_id, notify_value, params, :theirs_to_ours, [:fetch, :map, :update], status_mapping)
        @inline_attachment_ids = obj_mapper.instance_variable_get(:@inline_attachment_ids)
        data
      end
      #if params["comment"] && data  && (data.is_a?(Helpdesk::Note) or data.is_a?(Itil::Note) or data.is_a?(Helpdesk::ExternalNote))  && data.id
      #  self.params["note_id"] = data.id
      #end
    end
  end

  def create_a_contact(installed_app,email,name)
    # substring check for global jira email masked visibility mode 
    email.sub!(' dot ', ".")
    email.sub!(' at ', "@")
    account = installed_app.account
    user = account.user_emails.user_for_email(email)
    unless user
      create_params = { name: name, email: email, active: true, helpdesk_agent: false }
      user = UserCreateService.new({user_params: create_params}).call
      if user
       else
          puts "unable to save the contact:: #{user.errors.inspect}"
       end   
    end
     user
  end

  private

  def change_public_note?(module_name, comment_sync, account)
    allowed_syncs = %w[add_public_note_in_fd add_status_as_public_note_in_fd].deep_freeze
    (module_name == 'change'.freeze && account.portal_config?(:request_for_change) && allowed_syncs.include?(comment_sync))
  end

  def get_notify_values_for_pcr_modules(account, sync_type, comment_sync, config_options)
    pcr_notify_values = []
    pcr_notify_values.push(comment_sync) if comment_sync != 'none'
    return pcr_notify_values unless account.features_included?(:itil_modules)
    %w[problem change release].each do |module_name|
      config_option_name = (sync_type == 'comment'.freeze) ? "jira_comment_sync_in_#{module_name}" : "jira_itil_#{module_name}_status_sync"
      next unless config_options[config_option_name] && config_options[config_option_name] != "none"
      notify_value = config_options[config_option_name]
      if change_public_note?(module_name, comment_sync, account)
        notify_value = (sync_type == 'comment'.freeze) ? 'add_public_note_in_change'.freeze : 'add_status_as_public_note_in_change'.freeze
      end
      pcr_notify_values.push(notify_value)
    end
    pcr_notify_values
  end
end

# Issue resolved with comment - {"id"=>"issue_resolved", "user_id"=>"navaneeth@freshdesk.com", "timestamp"=>1344316846181, "controller"=>"integrations/jira_issue", "user"=>"navaneeth@freshdesk.com", "comment"=>{"id"=>10925, "body"=>"resolve issue", "author"=>"navaneeth@freshdesk.com"}, "action"=>"notify", "issue"=>{"status"=>"Resolved", "key"=>"TST-2", "summary"=>"Mail signature sent in wrong format.", "reporterName"=>"navaneeth@freshdesk.com"}}
# Issue reopened with comment - {"id"=>"issue_reopened", "user_id"=>"navaneeth@freshdesk.com", "timestamp"=>1344316805340, "controller"=>"integrations/jira_issue", "user"=>"navaneeth@freshdesk.com", "comment"=>{"id"=>10924, "body"=>"reopen issue", "author"=>"navaneeth@freshdesk.com"}, "action"=>"notify", "issue"=>{"status"=>"Reopened", "key"=>"TST-2", "summary"=>"Mail signature sent in wrong format.", "reporterName"=>"navaneeth@freshdesk.com"}}
# Issue closed without comment - {"id"=>"issue_closed", "user_id"=>"navaneeth@freshdesk.com", "timestamp"=>1344316772790, "controller"=>"integrations/jira_issue", "user"=>"navaneeth@freshdesk.com", "action"=>"notify", "issue"=>{"status"=>"Closed", "key"=>"TST-2", "summary"=>"Mail signature sent in wrong format.", "reporterName"=>"navaneeth@freshdesk.com"}}
# Issue type udated - {"id"=>"issue_updated", "updatedFields"=>[{"name"=>"issuetype", "oldValue"=>"Bug", "newValue"=>"Improvement"}], "user_id"=>"navaneeth@freshdesk.com", "timestamp"=>1344317336290, "controller"=>"integrations/jira_issue", "user"=>"navaneeth@freshdesk.com", "action"=>"notify", "issue"=>{"status"=>"Resolved", "key"=>"TST-2", "summary"=>"Mail signature sent in wrong format.", "reporterName"=>"navaneeth@freshdesk.com"}}
# Issue priority updated - {"id"=>"issue_updated", "updatedFields"=>[{"name"=>"priority", "oldValue"=>"Major", "newValue"=>"Critical"}], "user_id"=>"navaneeth@freshdesk.com", "timestamp"=>1344317375407, "controller"=>"integrations/jira_issue", "user"=>"navaneeth@freshdesk.com", "action"=>"notify", "issue"=>{"status"=>"Resolved", "key"=>"TST-2", "summary"=>"Mail signature sent in wrong format.", "reporterName"=>"navaneeth@freshdesk.com"}}
# Comment Add - {"id"=>"issue_commented", "user_id"=>"navaneeth@freshdesk.com", "timestamp"=>1344316605213, "controller"=>"integrations/jira_issue", "user"=>"navaneeth@freshdesk.com", "comment"=>{"id"=>10923, "body"=>"Adding comment.", "author"=>"navaneeth@freshdesk.com"}, "action"=>"notify", "issue"=>{"status"=>"Resolved", "key"=>"TST-2", "summary"=>"Mail signature sent in wrong format.", "reporterName"=>"navaneeth@freshdesk.com"}}
# Comment Edit - {"id"=>"issue_comment_edited", "user_id"=>"navaneeth@freshdesk.com", "timestamp"=>1344316686504, "controller"=>"integrations/jira_issue", "user"=>"navaneeth@freshdesk.com", "comment"=>{"id"=>10923, "body"=>"Editing comment.", "author"=>"navaneeth@freshdesk.com"}, "action"=>"notify", "issue"=>{"status"=>"Resolved", "key"=>"TST-2", "summary"=>"Mail signature sent in wrong format.", "reporterName"=>"navaneeth@freshdesk.com"}}
#params["issue"]["fields"]["status"]["name"] status change
#["webhookEvent", "issue", "timestamp", "action", "user", "controller", "comment"]
#params["comment"]["body"]
# params["issue"]["key"]

