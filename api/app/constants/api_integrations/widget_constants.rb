# frozen_string_literal: true
module ApiIntegrations
  module WidgetConstants
    # Add respective modules when needed
    MODULE_MAPPING = [
      [1, 'tickets', '::Ticket::TicketBlueprint'],
      [2, 'problems', '::Problem::ProblemBlueprint'],
      [3, 'changes', '::Change::ChangeBlueprint', 'itil_changes'],
      [4, 'releases', '::Release::ReleaseBlueprint']
    ]
    MODULE_NAME_BY_ID = MODULE_MAPPING.each_with_object({}) { |i, h| h[i[0]] = i[1] }.freeze
    MODEL_NAME_BY_ID = MODULE_MAPPING.each_with_object({}) { |i, h| h[i[0]] = i[3] || i[1] }.freeze
    MOD_BLUEPRINT_BY_ID = MODULE_MAPPING.each_with_object({}) { |i, h| h[i[0]] = i[2] }.freeze
    APPS_WITH_NOTE_KEY = %w(jira freshbooks quickbooks workflow_max harvest)

    # Follow same format for defining constants "#{installed_app.application.name.upcase}_CONFIG_KEYS"
    FRESHBOOKS_CONFIG_KEYS = %w(api_url api_key freshbooks_note)
    JIRA_CONFIG_KEYS = %w(domain title username customFieldId jira_note on_prem)
    HARVEST_CONFIG_KEYS = %w(domain harvest_note)
    SUGARCRM_CONFIG_KEYS = %w(domain)
    SALESFORCE_CONFIG_KEYS = %w(instance_url contact_fields lead_fields contact_labels lead_labels account_labels account_fields)
    LOGMEIN_CONFIG_KEYS = %w(title company_id)
    PIVOTAL_TRACKER_CONFIG_KEYS = %w(webhooks_applicationid pivotal_update)
    WORKFLOW_MAX_CONFIG_KEYS = %w(api_key account_key workflow_max_note)
    BOMGAR_CONFIG_KEYS = %w(title user_name bomgar_url)
    SFB_CONFIG_KEYS = %w(clientid tenantid)
    QUICKBOOKS_CONFIG_KEYS = %w(oauth_token token_renewal_date company_id quickbooks_note)
    PAGERDUTY_CONFIG_KEYS = %w(api_key)
    CTI_CONFIG_KEYS = %w(click_to_dial)
    OFFICE365_CONFIG_KEYS = %w(allow_schedule_meeting)
    # App configs constants
    WF_MAX_API_URL = 'https://api.workflowmax.com'
    QUICKBOOKS_SANDBOX_DOMAIN_URL = 'https://sandbox-quickbooks.api.intuit.com'
    QUICKBOOKS_DOMAIN_URL = 'https://quickbooks.api.intuit.com'
    WIDGET_APPS_LIST = YAML::load_file(File.join(Rails.root, 'config', 'widget_apps_list.yml')).with_indifferent_access.deep_freeze
  end
end
