if Integrations::Application.count == 0
  # Populate freshbooks
  freshbooks_app = Integrations::Application.seed(:name) do |s|
    s.name = "freshbooks"
    s.display_name = "integrations.freshbooks.label"  
    s.description = "integrations.freshbooks.desc"
    s.account_id = 0
    s.listing_order = 2
    s.options = {
        :direct_install => true,
        :keys_order => [:title, :api_url, :api_key, :freshbooks_note], 
        :title => { :type => :text, :required => true, :label => "integrations.freshbooks.form.widget_title", :default_value => "Freshbooks"},
        :api_url => { :type => :text, :required => true, :label => "integrations.freshbooks.form.api_url", :info => "integrations.freshbooks.form.api_url_info", :validator_type => "url_validator" }, 
        :api_key => { :type => :text, :required => true, :label => "integrations.freshbooks.form.api_key", :info => "integrations.freshbooks.form.api_key_info" },
        :freshbooks_note => { :type => :text, :required => false, :label => "integrations.freshbooks.form.freshbooks_note", :info => "integrations.freshbooks.form.freshbooks_note_info", :default_value => "#{AppConfig['app_name']} Ticket # {{ticket.id}}" },
        :oauth_url => "/auth/freshbooks?origin=id%3D{{account_id}}%26portal_id%3D{{portal_id}}",
        :edit_url => "/integrations/freshbooks/edit"
    }
    s.application_type = "freshbooks"
  end
  
  Integrations::Widget.seed(:application_id, :name) do |s|
    s.name = "freshbooks_timeentry_widget"
    s.description = "freshbooks.widgets.timeentry_widget.description"
    s.script = %{
      <div id="freshbooks_widget" api_url="{{freshbooks.api_url}}" title="{{freshbooks.title}}">
        <div class="content"></div>
      </div>
      <script type="text/javascript">
        CustomWidget.include_js(LAB_URL_LIST.integration_urls.freshbooks);
        freshbooksBundle={ k:"{{freshbooks.api_key}}",o:"{{freshbooks.oauth_token}}",company_id:"{{freshbooks.company_id}}",account_id:"{{freshbooks.account_id}}", application_id:"{{application.id}}", integrated_resource_id:"{{integrated_resource.id}}", remote_integratable_id:"{{integrated_resource.remote_integratable_id}}", freshbooksNote:"{{freshbooks.freshbooks_note | escape_html}}", ticketId:"{{ticket.display_id}}", agentEmail:"{{agent.email}}", reqEmail:"{{requester.email}}"};
       </script>}
    s.application_id = freshbooks_app.id
  end
  
  
  # Populate harvest
  harvest_app = Integrations::Application.seed(:name) do |s|
    s.name = "harvest"
    s.display_name = "integrations.harvest.label"  
    s.description = "integrations.harvest.desc"
    s.account_id = 0
    s.listing_order = 3
    s.options = {
        :keys_order => [:title, :domain, :harvest_note], 
        :title => { :type => :text, :required => true, :label => "integrations.harvest.form.widget_title", :default_value => "Harvest"},
        :domain => { :type => :text, :required => true, :label => "integrations.harvest.form.domain", :info => "integrations.harvest.form.domain_info", :rel=> "ghostwriter", :autofill_text => ".harvestapp.com", :validator_type => "domain_validator" }, 
        :harvest_note => { :type => :text, :required => false, :label => "integrations.harvest.form.harvest_note", 
                            :info => "integrations.harvest.form.harvest_note_info", :default_value => "#{AppConfig['app_name']} Ticket # {{ticket.id}}" }}
    s.application_type = "harvest"
  end
  
  Integrations::Widget.seed(:application_id, :name) do |s|
    s.name = "harvest_timeentry_widget"
    s.description = "harvest.widgets.timeentry_widget.description"
    s.script = %{
      <div id="harvest_widget" title="{{harvest.title}}">
        <div class="content"></div>
      </div>
      <script type="text/javascript">
        CustomWidget.include_js(LAB_URL_LIST.integration_urls.harvest);
        harvestBundle={domain:"{{harvest.domain}}", application_id:"{{application.id}}", integrated_resource_id:"{{integrated_resource.id}}", remote_integratable_id:"{{integrated_resource.remote_integratable_id}}", harvestNote:"{{harvest.harvest_note | escape_html}}", ticketId:"{{ticket.display_id}}", agentEmail:"{{agent.email}}", reqEmail:"{{requester.email}}"};
       </script>}
    s.application_id = harvest_app.id
  end
  
  
  # Populate Google contacts
  google_contacts_app = Integrations::Application.seed(:name) do |s|
    s.name = "google_contacts"  # Do not change the name.
    s.display_name = "integrations.google_contacts.label" 
    s.description = "integrations.google_contacts.desc"
    s.account_id = 0
    s.listing_order = 4
    s.options = { 
                  :keys_order => [:account_settings], 
                  :account_settings => {:type => :custom, 
                      :partial => "/integrations/applications/google_accounts", 
                      :required => false, :label => "integrations.google_contacts.form.account_settings", 
                      :info => "integrations.google_contacts.form.account_settings_info" }
                 }
    s.application_type = "google_contacts"
  end

  # Populate Chrome Connector
  chrome_connector_app = Integrations::Application.seed(:name) do |s|
    s.name = "chrome-connector"
    s.display_name = "integrations.chrome-connector.label" 
    s.description = "integrations.chrome-connector.desc"
    s.account_id = 0
    s.listing_order = 41
    s.options = { 
                  :keys_order => [:account_settings], 
                  :account_settings => {:type => :custom, 
                      :partial => "/integrations/applications/chrome_connector", 
                      :required => false, :label => "integrations.chrome-connector.form.account_settings", 
                      :info => "integrations.chrome-connector.form.account_settings_info" }
                 }
    s.application_type = "chrome-connector"
  end

  # Populate JIRA
  jira_app = Integrations::Application.seed(:name) do |s|
    s.name = "jira"  # Do not change the name.
    s.display_name = "integrations.jira.label" 
    s.description = "integrations.jira.desc"
    s.account_id = 0
    s.listing_order = 5
    s.options = {
                  :keys_order => [:title, :domain, :username, :password, :jira_note, :sync_settings], 
                  :title => { :type => :text, :required => true, :label => "integrations.jira.form.widget_title", :default_value => "Atlassian Jira"},
                  :domain => { :type => :text, :required => true, :label => "integrations.jira.form.domain", :info => "integrations.jira.form.domain_info", :validator_type => "url_validator" }, 
                  :jira_note => { :type => :text, :required => false, :label => "integrations.jira.form.jira_note", :css_class => "hide",
                                      :info => "integrations.jira.form.jira_note_info", :default_value => "#{AppConfig['app_name']} {{item.claz_name}} # {{item.id}} - {{item.description_text}}" },
                  :username => { :type => :text, :required => true, :label => "integrations.jira.form.username" },
                  :password => { :type => :password, :label => "integrations.jira.form.password" },
                  :sync_settings => {:type => :custom, 
                         :partial => "/integrations/applications/jira_sync_settings", 
                         :required => false, :label => "integrations.google_contacts.form.account_settings", 
                         :info => "integrations.google_contacts.form.account_settings_info" },
                  :after_save => {:clazz => "Integrations::JiraUtil", :method => "install_jira_biz_rules"}
                }
    s.application_type = "jira"            
  end

  Integrations::Widget.seed(:application_id, :name) do |s|
    s.name = "jira_widget"
    s.description = "jira.widgets.jira_widget.description"
    s.script = %{
      <div id="jira_widget">
        <div class="content"></div>
      </div>
      <script type="text/javascript">
        CustomWidget.include_js(LAB_URL_LIST.integration_urls.atlassian_jira);
        jiraBundle={domain:"{{jira.domain}}", application_id:"{{application.id}}",current_user_email:"{{current_user.email}}", integrated_resource_id:"{{integrated_resource.id}}", remote_integratable_id:"{{integrated_resource.remote_integratable_id}}", localIssueModule:"helpdesk/tickets.itil/problems.itil/changes.itil/releases", localIssueId:"{{item.human_display_id}}",localIssue_url:"{{item.public_url}}", localIssue_rawId:"{{item.raw_id}}", localIssueSubject:"{{item.subject | h}}", agentEmail:"{{agent.email}}", reqEmail:"{{requester.email}}", username:"{{jira.username}}", custom_field_id:"{{jira.customFieldId}}" };</script>
       </script>}
    s.application_id = jira_app.id
  end

  status_change_biz_rule = VaRule.seed(:account_id, :name) do |s|
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.rule_type = Va::Config::APP_BUSINESS_RULE
    s.name = "fd_status_sync"
    s.match_type = "any"
    s.filter_data = [
        { :name => "any", :operator => "is", :value => "any", :action_performed=>{:entity=>"Helpdesk::Ticket", :action=>:update_status} } ]
    s.action_data = [
        { :name => "Integrations::JiraUtil", :value => "status_changed" } ]
    s.active = true
    s.description = 'This rule will update the JIRA status when linked ticket status is affected.'
  end

  status_change_jira_biz_rule = Integrations::AppBusinessRule.seed do |s|
    s.application = jira_app
    s.va_rule = status_change_biz_rule
  end

  status_change_biz_rule = VaRule.seed(:account_id, :name) do |s|
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.rule_type = Va::Config::APP_BUSINESS_RULE
    s.name = "itil_problem_status_sync"
    s.match_type = "any"
    s.filter_data = [
        { :name => "any", :operator => "is", :value => "any", :action_performed=>{:entity=>"Itil::Problem", :action=>:update_status} } ]
    s.action_data = [
        { :name => "Integrations::JiraUtil", :value => "status_changed" } ]
    s.active = true
    s.description = 'This rule will update the JIRA status when linked problem status is affected.'
  end

  status_change_jira_biz_rule = Integrations::AppBusinessRule.seed do |s|
    s.application = jira_app
    s.va_rule = status_change_biz_rule
  end

  status_change_biz_rule = VaRule.seed(:account_id, :name) do |s|
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.rule_type = Va::Config::APP_BUSINESS_RULE
    s.name = "itil_change_status_sync"
    s.match_type = "any"
    s.filter_data = [
        { :name => "any", :operator => "is", :value => "any", :action_performed=>{:entity=>"Itil::Change", :action=>:update_status} } ]
    s.action_data = [
        { :name => "Integrations::JiraUtil", :value => "status_changed" } ]
    s.active = true
    s.description = 'This rule will update the JIRA status when linked change status is affected.'
  end

  status_change_jira_biz_rule = Integrations::AppBusinessRule.seed do |s|
    s.application = jira_app
    s.va_rule = status_change_biz_rule
  end

  status_change_biz_rule = VaRule.seed(:account_id, :name) do |s|
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.rule_type = Va::Config::APP_BUSINESS_RULE
    s.name = "itil_release_status_sync"
    s.match_type = "any"
    s.filter_data = [
        { :name => "any", :operator => "is", :value => "any", :action_performed=>{:entity=>"Itil::Release", :action=>:update_status} } ]
    s.action_data = [
        { :name => "Integrations::JiraUtil", :value => "status_changed" } ]
    s.active = true
    s.description = 'This rule will update the JIRA status when linked release status is affected.'
  end

  status_change_jira_biz_rule = Integrations::AppBusinessRule.seed do |s|
    s.application = jira_app
    s.va_rule = status_change_biz_rule
  end

  comment_add_biz_rule = VaRule.seed(:account_id, :name) do |s|
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.rule_type = Va::Config::APP_BUSINESS_RULE
    s.name = "fd_comment_sync"
    s.match_type = "any"
    s.filter_data = [
        { :name => "any", :operator => "is", :value => "any", :action_performed=>{:entity=>"Helpdesk::Note", :action=>:create} } ]
    s.action_data = [
        { :name => "Integrations::JiraUtil", :value => "comment_added" } ]
    s.active = true
    s.description = 'This rule will add a comment in JIRA when a reply/note is added in the linked ticket.'
  end

  comment_add_jira_biz_rule = Integrations::AppBusinessRule.seed do |s|
    s.application = jira_app
    s.va_rule = comment_add_biz_rule
  end  

  comment_add_biz_rule = VaRule.seed(:account_id, :name) do |s|
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.rule_type = Va::Config::APP_BUSINESS_RULE
    s.name = "itil_comment_sync"
    s.match_type = "any"
    s.filter_data = [
        { :name => "any", :operator => "is", :value => "any", :action_performed=>{:entity=>"Itil::Note", :action=>:create} } ]
    s.action_data = [
        { :name => "Integrations::JiraUtil", :value => "comment_added" } ]
    s.active = true
    s.description = 'This rule will add a comment in JIRA when a reply/note is added in the linked itil issue.'
  end

  comment_add_jira_biz_rule = Integrations::AppBusinessRule.seed do |s|
    s.application = jira_app
    s.va_rule = comment_add_biz_rule
  end  

  #Google Analytics

  google_analytics_app = Integrations::Application.seed(:name) do |s|
    s.name = "google_analytics"  # Do not change the name.
    s.display_name = "integrations.google_analytics.label" 
    s.description = "integrations.google_analytics.desc"
    s.account_id = 0
    s.listing_order = 6
    s.options = { 
                  :keys_order => [:google_analytics_settings], 
                  :google_analytics_settings => {:type => :custom, 
                      :partial => "/integrations/applications/google_analytics", 
                      :required => false, :label => "integrations.google_analytics.form.google_analytics_settings", 
                      :info => "integrations.google_analytics.form.google_analytics_settings_info" }
                }
    s.application_type = "google_analytics"            
  end

  #Sugar CRM

  sugarcrm_app = Integrations::Application.seed(:name) do |s|
    s.name = "sugarcrm"
    s.display_name = "integrations.sugarcrm.label"
    s.description = "integrations.sugarcrm.desc" 
    s.account_id = 0
    s.listing_order = 7
    s.options = {
        :keys_order => [:domain, :username, :password], 
        :domain => { :type => :text, :required => true, :label => "integrations.sugarcrm.form.domain", :info => "integrations.sugarcrm.form.domain_info", :validator_type => "url_validator" }, 
        :username => { :type => :text, :required => true, :label => "integrations.sugarcrm.form.username" },
        :password => { :type => :password, :label => "integrations.sugarcrm.form.password", :encryption_type => "md5" }
    }
    s.application_type = "sugarcrm"
  end

  Integrations::Widget.seed(:application_id, :name) do |s|
    s.name = "sugarcrm_widget"
    s.description = "sugarcrm.widgets.sugarcrm_widget.description"
    s.script = %{
      <div id="sugarcrm_widget" class="integration_widget crm_contact_widget">
        <div class="content"></div>
        <div class="error name hide"></div>
        </div>
      <script type="text/javascript">
        CustomWidget.include_js(LAB_URL_LIST.integration_urls.sugarcrm);
        sugarcrmBundle={domain:"{{sugarcrm.domain}}", reqEmail:"{{requester.email}}", username:"{{sugarcrm.username}}", password:"{{sugarcrm.password}}"} ;
       </script>
    }
    s.application_id = sugarcrm_app.id
  end


  # Populate Workflow MAX
  wfmax_app = Integrations::Application.seed(:name) do |s|
    s.name = "workflow_max"  # Do not change the name.
    s.display_name = "integrations.workflow_max.label" 
    s.description = "integrations.workflow_max.desc"
    s.account_id = 0
    s.listing_order = 8
    s.options = {
                  :keys_order => [:title, :api_key, :account_key, :workflow_max_note], 
                  :title => { :type => :text, :required => true, :label => "integrations.workflow_max.form.widget_title", :default_value => "Workflow MAX"},
                  :api_key => { :type => :text, :required => true, :label => "integrations.workflow_max.form.api_key", :info => "integrations.workflow_max.form.api_key_info" },
                  :account_key => { :type => :text, :required => true, :label => "integrations.workflow_max.form.account_key", :info => "integrations.workflow_max.form.account_key_info" },
                  :workflow_max_note => { :type => :text, :required => false, :label => "integrations.workflow_max.form.workflow_max_note", 
                                      :info => "integrations.workflow_max.form.workflow_max_note_info", :default_value => "#{AppConfig['app_name']} Ticket # {{ticket.id}}" }
                }
    s.application_type = "workflow_max"            
  end

  Integrations::Widget.seed(:application_id, :name) do |s|
    s.name = "workflow_max_timeentry_widget"
    s.description = "workflow_max.widgets.timeentry_widget.description"
    s.script = %{
      <div id="workflow_max_widget" title="{{workflow_max.title}}">
        <div class="content"></div>
      </div>
      <script type="text/javascript">
        CustomWidget.include_js(LAB_URL_LIST.integration_urls.workflow_max);
        workflowMaxBundle={ k:"{{workflow_max.api_key}}", a:"{{workflow_max.account_key}}", api_url:"https://api.workflowmax.com" , application_id:"{{application.id}}", integrated_resource_id:"{{integrated_resource.id}}", remote_integratable_id:"{{integrated_resource.remote_integratable_id}}", workflowMaxNote:"{{workflow_max.workflow_max_note | escape_html}}", ticketId:"{{ticket.display_id}}", agentEmail:"{{agent.email}}", reqEmail:"{{requester.email}}"};
      </script>}
    s.application_id = wfmax_app.id
  end

  #Populate Salesforce
  salesforce_app = Integrations::Application.seed(:name) do |s|
    s.name = "salesforce"
    s.display_name = "integrations.salesforce.label"
    s.description = "integrations.salesforce.desc" 
    s.account_id = 0
    s.listing_order = 9
    s.options = {:direct_install => true, :oauth_url => "/auth/salesforce?origin=id%3D{{account_id}}", :edit_url => "/integrations/salesforce/edit"}
    s.application_type = "salesforce"
  end

  #Populate Gmail
  gmail_app = Integrations::Application.seed(:name) do |s|
    s.name = "gmail"
    s.display_name = "integrations.gmail.label"
    s.description = "integrations.gmail.desc" 
    s.account_id = 0
    s.options = {
      oauth_url: "/auth/gmail?origin=id%3D{{account_id}}%26user_id%3D{{user_id}}"
    }
    s.application_type = "hidden"
  end

  #Populate Outlook
  outlook_app = Integrations::Application.seed(:name) do |s|
    s.name = "outlook"
    s.display_name = "integrations.outlook.label"
    s.description = "integrations.outlook.desc" 
    s.account_id = 0
    s.options = {
      oauth_url: "/auth/outlook?origin=id%3D{{account_id}}%26user_id%3D{{user_id}}"
    }
    s.application_type = "hidden"
  end

  Integrations::Widget.seed(:application_id, :name) do |s|
    s.name = "salesforce_widget"
    s.description = "salesforce.widgets.salesforce_widget.description"
    s.script = %{
      <div id="salesforce_widget" class="integration_widget crm_contact_widget">
        <div class="content"></div>
        <div class="salesforce-name error hide"></div>
        </div>
      <script type="text/javascript">
        CustomWidget.include_js(LAB_URL_LIST.integration_urls.salesforce);
        salesforceBundle={domain:"{{salesforce.instance_url}}", reqEmail:"{{requester.email}}", token:"{{salesforce.oauth_token}}", contactFields:"{{salesforce.contact_fields}}", leadFields:"{{salesforce.lead_fields}}", reqName:"{{requester.name}}"} ;
      </script>}
    s.application_id = salesforce_app.id
  end

  #LogMeIn

  logmein_app = Integrations::Application.seed(:name) do |s|
    s.name = "logmein"
    s.display_name = "integrations.logmein.label"
    s.description = "integrations.logmein.desc" 
    s.account_id = 0
    s.listing_order = 10
    s.options = {
      :keys_order => [:title, :company_id, :password], 
      :title => { :type => :text, :required => true, :label => "integrations.logmein.form.widget_title", :default_value => "LogMeIn Rescue"},
      :company_id => { :type => :text, :required => true, :label => "integrations.logmein.form.company_id", :info => "integrations.logmein.form.logmein_company_info" },
      :password => { :type => :password, :label => "integrations.logmein.form.password", :info => "integrations.logmein.form.logmein_sso_pwd_info" }
    }
    s.application_type = "logmein"
  end

  Integrations::Widget.seed(:application_id, :name) do |s|
    s.name = "logmein_widget"
    s.description = "logmein.widgets.logmein_widget.description"
    s.script = %{
      <div class="clearfix"><h3 class="title pull-left">{{logmein.title | encode_html}} </h3><div class="class="integrations-logmein_logo pull-right"></div></div>
      <div id="logmein_widget">
        <div class="content"></div>
        <div class="error hide"></div>
      </div>
      <script type="text/javascript">
        CustomWidget.include_js(LAB_URL_LIST.integration_urls.logmein);
        logmeinBundle={ticketId:"{{ticket.id}}", installed_app_id:"{{installed_app_id}}", agentId:"{{agent.id}}", accountId: "{{account_id}}", reqName:"{{requester.name}}", secret:"{{secret}}", pincode:"{{cache.pincode}}", pinTime:"{{cache.pintime}}", ssoId:"{{agent.email}}", companyId:"{{logmein.company_id}}", authcode:"{{logmein.authcode}}"} ;
      </script>}
    s.application_id = logmein_app.id
  end
  
  # Google Calendar
  googlecalendar_app = Integrations::Application.seed(:name) do |s|
    s.name = "google_calendar"
    s.display_name = "integrations.google_calendar.label"  
    s.description = "integrations.google_calendar.desc"
    s.account_id = 0
    s.options = {
      :direct_install => true,
      :oauth_url => "/auth/google_calendar?origin=pid%3D{{portal_id}}%26app_name%3Dgoogle_calendar%26id%3D{{account_id}}",
      :edit_url => '/integrations/google_calendar/edit',
      :user_specific_auth => true,
      :auth_config => {
        :clazz => 'Integrations::GoogleCalendarEmailFinder',
        :method => 'find_and_store_user_registered_email'
      }
    }
    s.listing_order = 19
    s.application_type = "google_calendar"
  end

  # Dropbox
  dropbox_app = Integrations::Application.seed(:name) do |s|
    s.name = 'dropbox'
    s.display_name = "integrations.dropbox.label"
    s.description = "integrations.dropbox.desc"
    s.account_id = 0
    s.listing_order = 20
    s.options = {:app_key=>{:required=>:true,:type=>:text,:label=>"integrations.dropbox.form.app_key",:info=>"integrations.dropbox.form.app_key_info"},:keys_order=>[:app_key]}
    s.application_type = 'dropbox'
  end

  surveymonkey_app = Integrations::Application.seed(:name) do |s|
    s.name = "surveymonkey"
    s.display_name = "integrations.surveymonkey.label"
    s.description = "integrations.surveymonkey.desc" 
    s.account_id = 0
    s.listing_order = 21
    s.options = {
        :keys_order => [:settings], 
        :direct_install => true,
        :settings => { 
          :partial => 'integrations/surveymonkey/edit',
          :type => :custom,
          :required => false,
          :label => 'integrations.surveymonkey.form.survey_settings',
          :info => 'integrations.surveymonkey.form.survey_settings_info'
        },
        :configurable => true,
        :oauth_url => "/auth/surveymonkey?origin=id%3D{{account_id}}",
        :before_save => {
          :clazz => 'Integrations::SurveyMonkey',
          :method => 'sanitize_survey_text'
        },
        :after_save => {
          :clazz => 'Integrations::SurveyMonkey',
          :method => 'delete_cached_status'
        },
        :after_destroy => {
          :clazz => 'Integrations::SurveyMonkey',
          :method => 'delete_cached_status'
        }
    }
    s.application_type = "surveymonkey"
  end

  pivotal_tracker_app = Integrations::Application.seed(:name) do |s|
    s.name = "pivotal_tracker"
    s.display_name = "integrations.pivotal_tracker.label"
    s.description = "integrations.pivotal_tracker.desc"
    s.account_id = 0
    s.listing_order = 23
    s.options = {
        :keys_order => [:api_key, :pivotal_update],
        :api_key => { 
            :type => :text, :required => true, 
            :label => "integrations.pivotal_tracker.api_key", 
            :info => "integrations.pivotal_tracker.api_key_info"
        },
        :pivotal_update => { :type => :checkbox, :label => "integrations.pivotal_tracker.pivotal_updates" }
      }
    s.application_type = "pivotal_tracker"
  end

  yammer_app = Integrations::Application.seed(:name) do |s|
      s.name = "yammer"
      s.display_name = "integrations.yammer.label"
      s.description = "integrations.yammer.desc"
      s.listing_order = 24
      s.options = {
          :direct_install => true, 
          :oauth_url => "/yammer/install"
        }
      s.application_type = "yammer"
      s.account_id = 0
  end

  box_app = Integrations::Application.seed(:name) do |s|
      s.name = "box"
      s.display_name = "integrations.box.label"
      s.description = "integrations.box.desc"
      s.listing_order = 27
      s.options = { :direct_install => true, 
          :oauth_url => "/auth/box?origin=id%3D{{account_id}}%26portal_id%3D{{portal_id}}%26app_name%3Dbox%26user_id%3D{{user_id}}", 
          :user_specific_auth => true,
          :return_uri => "/integrations/box/choose" }
      s.application_type = "box"
      s.account_id = 0
  end

  skype_freshplug = Integrations::Application.seed(:name) do |s|
      s.name = "skype"
      s.display_name = "Skype"
      s.description = "Call with requester"
      s.options = {}
      s.account_id = 0 
      s.application_type = "freshplug"
  end

 
  custom_widget = Integrations::Widget.seed(:name) do |s|
    s.name = "skype_widget"
    s.description = "Call with requester"
    s.display_in_pages_option = ["helpdesk_tickets_show_page_side_bar"]
    s.script = "<script src=\"https://s3.amazonaws.com/general_public/skype_methods.js\"></script>\r\n<script src=\"https://s3.amazonaws.com/general_public/skype_analytics.js\"></script>\r\n\r\n<script type=\"text/javascript\">\r\n  jQuery(document).ready(function(){\r\n    setTimeout(function(e){\r\n    \tvar skypeCall = jQuery('#SkypeButton_Call_paraElement a').clone();\r\n    \tjQuery('.can-make-calls').after(skypeCall);\r\n    },3100)\r\n  \t\r\n  });\r\n</script>\r\n<div id=\"SkypeButton_Call\">\r\n  <script type=\"text/javascript\">\r\n    jQuery(document).ready(function(e){\r\n      var pattern = /[\\\\\\/,]+/;\r\n      setTimeout(function(){ Skype.ui({\r\n        \"name\": \"call\",\r\n        \"element\": \"SkypeButton_Call\",\r\n        \"participants\": [jQuery('.can-make-calls').text().split(pattern)[0]],\r\n        \"imageSize\": 32,\r\n        \"class\" : \"skypeCallButton\"\r\n      });\r\n     },3000)\r\n\r\n   })\r\n    \r\n  </script>\r\n</div>\r\n\r\n<style>\r\n  .can-make-calls + a img{margin:0 0 0 5px !important;vertical-align:0 !important;}\r\n  .widget[id^=\"skype\"]{display:none;}\r\n</style>"
    s.application_id = skype_freshplug.id
  end

  bomgar_app = Integrations::Application.seed(:name) do |s|
    s.name = "bomgar"
    s.display_name = "integrations.bomgar.label"
    s.description = "integrations.bomgar.desc"
    s.account_id = 0
    s.listing_order = 23
    s.options = {
        :keys_order => [:title,:bomgar_url,:user_name,:password],
        :title => { :type => :text, :required => true, :label => "integrations.bomgar.form.widget_title"},
        :bomgar_url => { :type => :text, :required => true, :label => "integrations.bomgar.form.bomgar_url",:info => "integrations.bomgar.form.bomgar_url_info" },
        :user_name => { :type => :text, :required => true, :label => "integrations.bomgar.form.user_name",:info => "integrations.bomgar.form.user_name_info" }, 
        :password => { :type => :password, :required => true, :label => "integrations.bomgar.form.password",:info => "integrations.bomgar.form.password_info" }
    }
    s.application_type = "bomgar"
  end

  pagerduty = Integrations::Application.seed(:name) do |s|
    s.name = "pagerduty"
    s.display_name = "integrations.pagerduty.label"
    s.description = "integrations.pagerduty.desc"
    s.account_id = 0
    s.listing_order = 28
    s.options = { 
      :direct_install => true,
      :pre_install => true, 
      :oauth_url => "https://app.pagerduty.com/install/integration?app_id={{app_id}}&redirect_url={{protocol}}://{{integration_url}}/pagerduty/callback?account_params={{account_id}}!!{{user_id}}&version=2", 
      :user_specific_auth => true
     }
    s.application_type = "pagerduty"
  end

  

  box_app = Integrations::Application.seed(:name) do |s|
    s.name = "box"
    s.display_name = "integrations.box.label"
    s.description = "integrations.box.desc"
    s.account_id = 0
    s.listing_order = 27
    s.options = {:direct_install => true, :oauth_url => "/auth/box?origin=id%3D{{account_id}}%26portal_id%3D{{portal_id}}%26user_id%3D{{user_id}}", :user_specific_auth => true}
    s.application_type = "box" 
  end 

  quickbooks = Integrations::Application.seed(:name) do |s|
    s.name = "quickbooks"
    s.display_name = "integrations.quickbooks.label"
    s.description = "integrations.quickbooks.desc"
    s.account_id = 0
    s.listing_order = 31
    s.options = {
      :direct_install => true,
      oauth_url: "/auth/quickbooks_oauth2?origin=id%3D{{account_id}}",
      :configurable => true,
      :keys_order => [:settings],
      :settings => {
        :type => :custom,
        :required => false,
        :partial => "itil/integrations/applications/invoice_timeactivity_settings",
        :label => "integrations.quickbooks.form.account_settings"
      }
    }
    s.application_type = "quickbooks"
  end

  slack_v2 = Integrations::Application.seed(:name) do |s|
    s.name = "slack"
    s.display_name = "integrations.slack_v2.label"
    s.description = "integrations.slack_v2.desc"
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.listing_order = 32
    s.options = {:direct_install => true,
                 :auth_url => "/integrations/slack_v2/oauth",
                 :edit_url => "/integrations/slack_v2/edit",
                 :after_destroy => {
                    :clazz => "Integrations::Slack::Slackv2Util",
                    :method => "remove_slack"
                  },
                 :after_create => {
                    :clazz => "Integrations::Slack::Slackv2Util",
                    :method => "add_slack"
                  },
                 :after_save => {
                    :clazz => "Integrations::Slack::Slackv2Util",
                    :method => "send_notification"
                  }
                }
    s.application_type = "slack_v2"
  end

  docusign = Integrations::Application.seed(:name) do |s|
    s.name = "docusign"
    s.display_name = "integrations.docusign.label"
    s.description = "integrations.docusign.desc" 
    s.account_id = 0
    s.listing_order = 31
    s.options = {
      :keys_order => [:username, :password],
      :username => {:type => :text, :required => true, :label => "integrations.docusign.form.widget_username", :placeholder => "some@example.com"},
      :password => {:type => :password, :required => true, :label => "integrations.docusign.form.widget_password"}
    }
    s.application_type = "docusign"
  end

  office365 = Integrations::Application.seed(:name) do |s|
    s.name = "office365"
    s.display_name = "integrations.office365.label"
    s.description = "integrations.office365.desc"
    s.account_id = 0
    s.listing_order = 35
    s.options = {
     :direct_install => true,
     :edit_url => "/integrations/office_calendar/edit",
     :oauth_url => "/auth/office365?origin=id%3D{{account_id}}%26portal_id%3D{{portal_id}}%26user_id%3D{{user_id}}"
    }
    s.application_type = "office365"
  end

  sfb = Integrations::Application.seed(:name) do |s|
    s.name = "sfb"
    s.display_name = "integrations.sfb.label" 
    s.description = "integrations.sfb.desc"
    s.listing_order = 23
    s.options = {
      :clientid=> {:required=>:true,:type=>:text,:label=>"integrations.sfb.form.clientid",:info=>"integrations.sfb.form.app_key_info"},
      :tenantid=> {:required=>:true,:type=>:text,:label=>"integrations.sfb.form.tenantid",:info=>"integrations.sfb.form.tenant_key_info"},
      :keys_order=>[:clientid,:tenantid],
      }
    s.account_id = 0
    s.application_type = "sfb"
  end


  cti = Integrations::Application.seed(:name) do |s|
      s.name = "cti"
      s.display_name = "integrations.cti_admin.label"
      s.description = "integrations.cti_admin.desc"
      s.listing_order = 45
      s.options = {
        :direct_install => true,
        :edit_url => "/integrations/cti_admin/edit",
        :oauth_url => "/integrations/cti_admin/edit"
      }
      s.application_type = "cti"
      s.account_id = 0
  end
  
  google_drive = Integrations::Application.seed(:name) do |s|
    s.name = "google_drive"
    s.display_name = "integrations.google_drive.label"
    s.description = "integrations.google_drive.desc"
    s.listing_order = 46
    s.options = {
      :keys_order => [:client_id, :api_key],
      :client_id => {:type => :text, :required => :true, :label => "integrations.google_drive.form.oauth_client_id"},
      :api_key => {:type => :text, :required => :true, :label => "integrations.google_drive.form.api_key"}
    }
    s.application_type = "google_drive"
    s.account_id = 0
  end

  Integrations::Application.seed(:name) do |s|
    s.name = "freshcaller"
    s.display_name = "freshcaller.display_name"
    s.description = "freshcaller.desc"
    s.options = {}
    s.application_type = "hidden"
    s.account_id = 0
  end

  jamf_app = Integrations::Application.seed(:name) do |s|
    s.name = "jamf"
    s.display_name = "integrations.jamf.label" 
    s.description = "integrations.jamf.desc"
    s.account_id = 0
    s.listing_order = 42
    s.options = { :keys_order => [:domain, :username, :password, :user_update, :sync_settings], 
                  :domain => { :type => :text, :required => true, :label => "integrations.jamf.form.domain", :info => "integrations.jamf.form.domain_info", :validator_type => "url_validator", :placeholder => "Enter your Jamf URL" },
                  :username => { :type => :text, :required => true, :label => "integrations.jamf.form.username", :placeholder => "Enter your username" },
                  :password => { :type => :password, :required => true, :label => "integrations.jamf.form.password", placeholder: "Enter your password" },
                  :user_update => {:type => :checkbox, :label => "integrations.jamf.form.user_update"},
                  :sync_settings => { :type => :custom, 
                                    :partial => "/integrations/applications/jamf_sync_status", 
                                    :required => false, :label => "integrations.google_contacts.form.account_settings" },
                  :after_commit => {:clazz => "Integrations::JamfUtil", :method => "create_webhooks_and_run_sync"},
                  :before_save => {:clazz => "Integrations::JamfUtil", :method => "check_authenticity"},
                  :before_destroy => {:clazz => "Integrations::JamfUtil", :method => "remove_webhooks"}
                  }
    s.application_type = "jamf"
  end

  barcode_customization = Integrations::Application.seed(:name) do |s|
    s.name = "asset_label_designer"
    s.display_name = "integrations.asset_label_designer.label"
    s.description = "integrations.asset_label_designer.desc"
    s.listing_order = 47
    s.options = {
      :keys_order=>[
        :label_settings
      ],
      :label_settings=>{
        :type=> :custom,
        :partial=> "/integrations/applications/asset_label_designer",
        :label=> "integrations.asset_label_designer.form.account_settings" 
      },
      :before_save => {:clazz => "Integrations::AssetLabelDesignerUtil", :method => "validate_dimensions"}
    }
    s.application_type = "assetLabelDesigner"
    s.account_id = 0
  end

  msteams = Integrations::Application.seed(:name) do |s|
    s.name = "msteams"
    s.display_name = "integrations.msteams.label"
    s.description = "integrations.msteams.desc"
    s.account_id = 0
    s.listing_order = 48
    s.options = {
     :direct_install => true,
     :edit_url => "/integrations/msteams/edit",
     :oauth_url => "/auth/msteams?origin=id%3D{{account_id}}%26portal_id%3D{{portal_id}}%26user_id%3D{{user_id}}",
     :user_specific_auth => true,
     :after_create => {
        :clazz => "Integrations::Msteams::BotMessenger",
        :method =>  "push_auth_key_to_bot"
        },
     :before_destroy => {
        :clazz => "Integrations::Msteams::BotMessenger",
        :method =>  "remove_auth_key_from_bot"
      },  
     after_destroy: {
       clazz: 'Integrations::Collaboration',
       method: 'remove_all_collaborations'
      }
    }
    s.application_type = "msteams"
  end

  freshrelease = Integrations::Application.seed(:name) do |s|
    s.name = "freshrelease"
    s.display_name = "freshrelease.display_name"
    s.description = "freshrelease.desc"
    s.account_id = 0
    s.listing_order = 49
    s.options = {}
    s.application_type = "hidden"
  end

  Integrations::Application.seed(:name) do |s|
    s.name = "freshchat"
    s.display_name = "freshchat.display_name"
    s.description = "freshchat.desc"
    s.options = {}
    s.application_type = "hidden"
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
  end
  okta = Integrations::Application.seed(:name) do |s|
    s.name = 'okta'
    s.display_name = 'integrations.okta.label'
    s.description = 'integrations.okta.desc'
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.listing_order = 50
    s.options = {
      direct_install: true,
      uri: '/integrations/okta_accounts?install_app=true',
      edit_url: '/integrations/okta_accounts',
      after_destroy: {
        clazz: 'Integrations::SaasDiscoveryCallbackUtil',
        method: 'clear_okta_accounts'
      }
    }
    s.application_type = 'freshplug'
  end

  azure_ad = Integrations::Application.seed(:name) do |s|
    s.name = 'azure_ad'
    s.display_name = 'integrations.azure_ad.label'
    s.description = 'integrations.azure_ad.desc'
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.listing_order = 51
    s.options = {
      direct_install: true,
      uri: '/integrations/azure_ad_accounts?install_app=true',
      edit_url: '/integrations/azure_ad_accounts',
      after_destroy: {
        clazz: 'Integrations::SaasDiscoveryCallbackUtil',
        method: 'clear_azure_ad_accounts'
      }
    }
    s.application_type = 'freshplug'
  end

  gsuite = Integrations::Application.seed(:name) do |s|
    s.name = 'gsuite'
    s.display_name = 'integrations.gsuite.label'
    s.description = 'integrations.gsuite.desc'
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.listing_order = 52
    s.options = {
      direct_install: true,
      uri: '/integrations/gsuite_accounts?install_app=true',
      edit_url: '/integrations/gsuite_accounts',
      after_destroy: {
        clazz: 'Integrations::SaasDiscoveryCallbackUtil',
        method: 'clear_gsuite_accounts'
      }
    }
    s.application_type = 'freshplug'
  end

  service_bot_slack = Integrations::Application.seed(:name) do |s|
    s.name = 'service_bot_slack'
    s.display_name = 'integrations.servicebot.slack.label'
    s.description = 'integrations.servicebot.slack.description'
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.listing_order = 53
    s.options = {
      direct_install: true,
      auth_url: '/integrations/service_bot/slack/oauth',
      edit_url: '/integrations/service_bot/slack/edit',
      after_destroy: {
        clazz: 'Integrations::Collaboration',
        method: 'remove_all_collaborations'
      }
    }
    s.application_type = 'slack'
  end

  Integrations::Application.seed(:name) do |s|
    s.name = 'freshdesk'
    s.display_name = 'integrations.freshdesk.display_name'
    s.description = 'integrations.freshdesk.desc'
    s.options = {}
    s.application_type = Integrations::Constants::HIDDEN
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
  end

  Integrations::Application.seed(:name) do |s|
    s.name = 'zoom'
    s.display_name = 'integrations.zoom.label'
    s.description = 'integrations.zoom.description'
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.options = {
      direct_install: true,
      auth_url: '/integrations/zoom/oauth',
      edit_url: '/integrations/zoom/edit'
    }
    s.application_type = Integrations::Constants::HIDDEN
  end

  Integrations::Application.seed(:name) do |s|
    s.name = 'sharepoint'
    s.display_name = 'integrations.sharepoint.label'
    s.description = 'integrations.sharepoint.description'
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.listing_order = 54
    s.options = {
      direct_install: true,
      auth_url: '/api/_/sharepoint/oauth',
      edit_url: '/a/federated/sharepoint/edit'
    }
    s.application_type = 'sharepoint'
  end

  Integrations::Application.seed(:name) do |s|
    s.name = "one_drive"
    s.display_name = "integrations.one_drive.label"
    s.description = "integrations.one_drive.desc"
    s.listing_order = 55  # latest listing order
    s.options = {
      keys_order: [:client_id],
      client_id: {
        type: 'text',
        required: true,
        label: 'integrations.one_drive.form.client_id',
        info: 'integrations.one_drive.form.client_id_info'
      }
    }
    s.application_type = 'one_drive'
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
  end

  Integrations::Application.seed(:name) do |s|
    s.name = 'service_bot_gchat'
    s.display_name = 'integrations.servicebot.gchat.label'
    s.description = 'integrations.servicebot.gchat.description'
    s.account_id = Integrations::Constants::SYSTEM_ACCOUNT_ID
    s.listing_order = 56 # latest listing order
    s.options = {
      direct_install: true,
      auth_url: '/integrations/service_bot/gchat/oauth',
      edit_url: '/a/admin/gchat/settings'
    }
    s.application_type = 'gchat'
  end
end
