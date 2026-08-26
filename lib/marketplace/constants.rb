module Marketplace::Constants

  PRODUCT_ID = MarketplaceConfig::TENANT_ID
  PRODUCT_NAME = 'freshservice'
  PLG_FILENAME = 'build/index.html'
  DEVELOPED_BY_FRESHSERVICE = 'freshservice'
  EXTENSION_SORT_TYPES = ['latest','popular']
  ADDON_ID_PREFIX = 'marketplaceapp_'
  ACCOUNT_ADDON_APP_UNITS = 1
  IPARAM_IFRAME = 'config/iparams_iframe.html'.freeze
  OAUTH_IPARAM = 'config/oauth_iparams.html'.freeze
  AGENT_OAUTH = 'agent_oauth'.freeze
  SECURE_IPARAMS = 'secure_iparams'.freeze
  OAUTH_IPARAMS = 'oauth_iparams'.freeze
  # These are the secure iparams key when a native app is installed and send to the marketplace.
  # This is to avoid exposing the sensitive data in the marketplace installation apis.
  SECURE_IPARAMS_CONFIG_KEYS = ["inputs.oauth_token", "inputs.refresh_token", "inputs.api_key", "inputs.password", "inputs.session_id", "inputs.auth_key", "inputs.oauth_token_secret", "inputs.app_key", "inputs.integration_keys", "inputs.integrator_key"].freeze

  EXTENSION_TYPES = [ 
    [:plug,               1],    
    [:theme,              2],
    [:ni,                 4],
    [:external_app,       5],
    [:custom_app,         6]
  ]

  EXTENSION_TYPE = Hash[EXTENSION_TYPES.map { |i| [i[0], i[1]] }]

  APP_TYPES = [
    [:regular,               1],
    [:custom,                2],
    [:hidden,                3],
  ]

  APP_TYPE = Hash[APP_TYPES.map { |i| [i[0], i[1]] }]

  DEFAULT_EXTENSION_TYPES = "#{EXTENSION_TYPE[:plug]},#{EXTENSION_TYPE[:ni]},#{EXTENSION_TYPE[:external_app]}"

  INSTALLED_LIST_EXTENSION_TYPES = "#{EXTENSION_TYPE[:plug]},#{EXTENSION_TYPE[:ni]},#{EXTENSION_TYPE[:custom_app]}".freeze

  FORM_FIELD_TYPES = [
    [:text, 1],
    [:dropdown, 2]
  ]

  FORM_FIELD_TYPE = Hash[FORM_FIELD_TYPES.map { |i| [i[0], i[1]] }]

  DISPLAY_PAGE_OPTIONS = [
    [:integrations_list, 0],
    [:ticket_details_page, 1],
    [:contact_details_page, 2]
  ]

  DISPLAY_PAGE = Hash[DISPLAY_PAGE_OPTIONS.map { |i| [i[0], i[1]] }]

  EXTENSION_STATUSES = [
    [:disabled, 0],
    [:enabled,  1]
  ]

  EXTENSION_STATUS = Hash[EXTENSION_STATUSES.map { |i| [i[0], i[1]] }]

  API_PERMIT_PARAMS = [ :type, :category_id, :display_name, :installation_type,
                        :query, :version_id, :extension_id]
                        
  MKP_ROUTES =[
    [:db, "db"]
  ]

  MKP_ROUTE = Hash[MKP_ROUTES.map { |i| [i[0], i[1]] }]

  ADDON_TYPES_ARRAY = [
    [:agent, 1],
    [:account, 2]
  ]

  ADDON_TYPES = Hash[ADDON_TYPES_ARRAY.map { |i| [i[0], i[1]] }]

  IFRAME_PERMIT_PARAMS =  { 
                            :user => { "name" => "u_name", "email" => "u_email", "single_access_token" => "u_sat", "time_zone" => "u_tz" },
                            :account => { "domain" => "a_domain", "time_zone" => "a_tz" }
                          }

  IFRAME_USER_PERMIT_PARAMS = Hash[IFRAME_PERMIT_PARAMS[:user].keys.map { |i| ["user_#{i}", i] }]

  IFRAME_ACCOUNT_PERMIT_PARAMS = Hash[IFRAME_PERMIT_PARAMS[:account].keys.map { |i| ["account_#{i}", i] }]
  
  IFRAME_ALLOWED_ENC_ALGO = [ "RSA1_5", "RSA-OAEP", "RSA-OAEP-256" ]

  IFRAME_DEFAULT_ENC_ALGO = "RSA-OAEP"

  IFRAME_ALLOWED_ENC_TYPE = [ "A128CBC-HS256", "A192CBC-HS384", "A256CBC-HS512", "A128GCM", "A192GCM", "A256GCM" ]

  IFRAME_DEFAULT_ENC_TYPE = "A128CBC-HS256"

  IFRAME_DEFAULT_COMP_ALGO = "DEF"

  UNINSTALL_IN_PROGRESS = 5
  
  CLONED_APP_LIST = %w(jira freshbooks logmein harvest google_calendar salesforce sugarcrm pivotal_tracker surveymonkey dropbox workflow_max google_analytics google_contacts quickbooks slack cti box office365 google_drive msteams service_bot_slack sharepoint)

  PROBLEM_ATTRIBUTES = ["category", "display_id", "created_at", "due_by", "group_id", "impact", "item_category", "known_error", "owner_id", "updated_at", "priority", "requester_id", "status", "sub_category", "subject"]
  CHANGE_ATTRIBUTES = ["category", "approval_status", "created_at", "change_type", "display_id", "group_id", "impact", "item_category", "updated_at", "owner_id", "planned_end_date", "planned_start_date", "priority", "requester_id", "risk", "status", "sub_category", "subject", "risk_type"]
  TICKET_ATTRIBUTES = ["category", "cc_email", "created_at", "deleted", "display_id", "due_by", "frDueBy", "fr_escalated", "group_id", "updated_at", "isescalated", "item_category", "owner_id", "priority", "requester_id", "responder_id", "source", "Spam", "status", "sub_category", "subject", "ticket_type", "urgent"]
  ITTASK_ATTRIBUTES = ["closed_at", "created_at", "deleted", "description", "display_id", "due_date", "group_id", "owner_id", "status", "ticket_id", "title", "updated_at", "user_id", "notify_time"]
  CONFIGITEM_ATTRIBUTES = %w(agent_id created_at display_id impact name user_id updated_at source_asset_ids)
end
