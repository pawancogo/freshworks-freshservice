# frozen_string_literal: true
module Va::OrchestrationConstants
  config = Psych.load_file("#{Rails.root}/config/marketplace.yml")[Rails.env].deep_symbolize_keys!

  ISSUER = 'wf_mkp_action'
  WEBREQUEST_ISSUER = 'wf_webrequest'
  MKP_POD_SPECIFIC_KEY = config[:mkp_wf_jwt_key]
  MKP_WORKFLOW_ISS = config[:mkp_wf_iss]
  MKP_WORKFLOW_TENANT = config[:mkp_tenant_name]
  MKP_WF_ACTION_URL = config[:mkp_wf_action_url]
  MKP_GLOBAL_KEY = config[:mkp_wf_installations_key]
  WF_ACTION_TIMEOUT = 20
  MKP_API_V2 = config[:mkp_api_v2_url] # global endpoint to fetch apps
  MKP_API_INSTALLATIONS = config[:mkp_api_v2_installation] # pod specific endpoint to fetch installed apps
  MKP_API_APPS = config[:mkp_api_v2_apps]
  WF_ACTION_CB = FreshRequest::RedisUrlCb.new(
    max_failures: 3,
    trip_off_interval: 20,
    auto_on_after: 20,
    redis_client: $redis_integrations,
    namespace: 'WF_ACTION'
  )
  FAILED_ERR = { error: 'failed to fetch apps' }
  DEVOPS_CATEGORY_PARAMS = { 'type' => 'marketplace', 'product' => 'freshservice', 'category_id' => DevopsPlatform::Public::Constants::MKP_CATEGORY_ID.to_s, 'state' => 'live', 'per_page' => 50 }
  INSTALLED_APP_PARAMS = {'app_type' => 'marketplace'}
  ORC_CATEGORY = { 'id' => 136, 'name' => 'Orchestration Apps' }
  DEFAULT_ACCOUNT_ID = 0
  # List of apps currently supporting New Orchestration Flow for timeout issue .
  ORCH_NEW_FLOW_APPS_MAP = { 'okta_-_orch' => :okta, 'microsoft_active_directory_-_orch' => :microsoftad, 'onelogin_-_orch' => :onelogin, 'powershell_-_orch' => :powershell, 'jumpcloud_-_orch' => :jumpcloud, 'box_-_orch' => :box, 'jira_-_orch' => :jira,
  'azure_ad_-_orch' => :azuread, 'gsuite_-_orch' => :gsuite, 'google_calendar_-_orch' => :gcalendar, 'google_drive_-_orch' => :gdrive, 'zoom_-_orch' => :zoom, 'asana_-_orch' => :asana, 'azure_devops_-_orch' => :azuredevops, 'google_chat_-_orch' => :googlechat,
  'github_-_orch' => :github, 'webex_teams_-_orch' => :webexteams, 'gitlab_-_orch' => :gitlab, 'google_cloud_functions_-_orch' => :gcpfunctions, 'smartsheet_-_orch' => :smartsheet, 'google_cloud_storage_-_orch' => :googlecloudstorage, 'gcp_-_orch' => :gcp,
  'ms_onedrive_-_orch' => :msonedrive, 'google_sheets_-_orch' => :googlesheets, 'docusign_-_orch' => :docusign, 'trello_-_orch' => :trello, 'twilio_-_orch' => :twilio, 'adobe_sign_-_orch' => :adobesign, 'aws_ec2_-_orch' => :awsec2, 'aws_lambda_-_orch' => :awslambda,
  'freshdesk_support_desk_-_orch' => :freshdesk, 'bitbucket_-_orch' => :bitbucket, 'freshdesk_contact_center_-_orch' => :freshdeskcontactcenter, 'workplace_-_orch' => :workplace, 'azure_cloud_-_orch' => :azurecloud, 'slack_-_orch' => :slack, 'jenkins_-_orch' => :jenkins,
  'ssh_-_orch' => :ssh, 'aws_cloudformation_-_orch' => :awscft, 'aws_iam_-_orch' => :awsiam, 'aws_s3_-_orch' => :awss3, 'dropbox_-_saas_management' => :dropbox, 'ms_exchange_-_orch' => :msexchange, 'azure_blob_storage' => :azureblob, 'salesforce_-_orch' => :salesforce }
  ORCH_FLOW_APP_PWDS = { 'powershell_-_orch' => %w(server_password) , 'ssh_-_orch' => %w(password pem_key sudo_password) }
  # Production app ids, aws discovery = 44703, azure discovery = 44705, gcp discovery = 84627, vmware discovery = 45617
  CLOUD_APPS_MAP = { 'vmware_vcenter_cloud_discovery' => :vmware_discovery, 'aws_cloud_discovery' => :aws_discovery, 'google_cloud_discovery_3' => :gcp_discovery, 'azure_cloud_discovery' => :azure_discovery }
  ORCH_CONFIG_TYPES = {
    1 => 'static'.freeze,
    2 => 'dynamic'.freeze
    }.deep_freeze
  # Orchestration apps that support BOTH Hagrid Flow (new) and Old Orchestration Flow, enabled via flag.
  HAGRID_AND_ORCH_FLOW_APPS_FLAG_MAP = {
    'ms_teams_-_orch'.freeze => 'itam_msteams_hagrid_orch'.freeze,
  }.deep_freeze

  # Orchestration apps that support ONLY Hagrid Flow.
  HAGRID_ONLY_FLOW_APPS = {
    'automox_-_orch'.freeze => true
  }.deep_freeze
end
