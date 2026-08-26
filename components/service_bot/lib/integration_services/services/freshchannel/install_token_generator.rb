# frozen_string_literal: true
# For initializer sample stucture, please refer below
# { channel_type: 'zoom',
#   installation_url: <channel_specific url>,
#   redirect_url: <redirect_url>,
#   request_id: <request_id>,
#   domain: <account.full_domain>,
#   authorization: <channel_specifc auth> }

class IntegrationServices::Services::Freshchannel::InstallTokenGenerator
  def self.gchat_version(params)
    if params[:is_admin_user].nil? || params[:is_admin_user] || Account.current.gchat_app.blank?
      ServiceBot.gchat_install_version
    else
      ServiceBot::Gchat::CurrentSpace.new.version
    end
  end

  CHANNEL_MAP = {
    slack: {
      name: 'slack',
      dev_pod: SERVICE_BOT_CONFIG[:freshchannel][:share_pod_name].presence || AppConfig[:base_domain][Rails.env],
      version:  ->(params) { (params[:is_admin_user].nil? || params[:is_admin_user] || Account.current.slack_app.blank?) ? ServiceBot.slack_install_version : ServiceBot::Slack::CurrentWorkspace.new(workspace_id: params[:workspace_id]).version }
    },
    msteams: {
      name: 'MS_TEAMS',
      dev_pod: FRESHCHANNEL_CONFIG[:pod].upcase,
      version: ->(params) { (params[:is_admin_user].nil? || params[:is_admin_user] || Account.current.msteams_app.blank?) ? ServiceBot.ms_teams_install_version[1..] : ServiceBot::Msteams::CurrentTenant.new(tenant_id: params[:workspace_id]).version[1..] }
    },
    gchat: {
      name: 'GCHAT',
      dev_pod: SERVICE_BOT_CONFIG[:freshchannel][:share_pod_name].presence || AppConfig[:base_domain][Rails.env],
      version: ->(params) { IntegrationServices::Services::Freshchannel::InstallTokenGenerator.gchat_version(params) }
    },
    zoom: {
      name: 'zoom',
      dev_pod: AppConfig[:base_domain][Rails.env],
      version: ->(_params) { nil }
    }
  }.with_indifferent_access

  CHANNEL_PROPERTIES = {
    slack: {
      create_channel: -> (params) { params[:create_channel] || Account.current.slack_app.blank? },
      channel_id: ->(params) { ServiceBot::Slack::CurrentWorkspace.new(workspace_id: params[:workspace_id]).channel_id },
      is_beta: ->(install_version) { install_version.to_i > ::ServiceBot::SLACK_STABLE_VERSION.to_i },
      is_admin_bypass: -> { true },
      enable_multi_arch: -> { false }
    },
    gchat: {
      create_channel: ->(_params) { Account.current.gchat_app.blank? },
      channel_id: ->(_params) { ServiceBot::Gchat::CurrentSpace.new.channel_id },
      is_beta: ->(install_version) { install_version.to_i > ::ServiceBot::GCHAT_STABLE_VERSION.to_i },
      is_admin_bypass: -> { true },
      enable_multi_arch: -> { false }
    },
    zoom: {
      create_channel: ->(_) { true },
      is_beta: ->(_install_version) { nil },
      is_admin_bypass: -> { false },
      enable_multi_arch: -> { false }
    },
    msteams: {
      create_channel: ->(_params) { Account.current.msteams_app.blank? },
      channel_id: ->(params) { ServiceBot::Msteams::CurrentTenant.new(tenant_id: params[:workspace_id]).channel_id },
      is_beta: ->(install_version) { install_version.to_i > ::ServiceBot::MS_TEAMS_STABLE_VERSION[1..].to_i },
      is_admin_bypass: -> { true },
      enable_multi_arch: -> { WorkspaceStrategies::Helpers::ServiceBot.fetch(:multi_msteams_tenant?) }
    }
  }.with_indifferent_access

  def initialize(params:)
    @account = Account.current
    @params = params
    @channel_type = params[:channel_type]
    @redirect_url = params[:redirect_url]
    @request_id = params[:request_id]
    @domain = params[:domain]
    @installation_url = params[:installation_url]
    @authorization = params[:authorization]
    @is_admin_user = params[:is_admin_user]
    @portal = @account.main_portal
  end

  def call
    install_token
  end

  private

  def install_token
    http_call.body['state']
  end

  def http_call
    VirtualAgent::FreshchannelProxy.new(
      request_method: :post,
      url: @installation_url,
      headers: headers,
      body: payload,
      params: query_params,
      handler_type: :freshchannel).call
  end

  def headers
    {
      'ACCOUNT_ID' => @account.id,
      'ORGANISATION_ID' => @account.organisation_from_cache&.org_uid,
      'AUTHORIZATION' => SERVICE_BOT_CONFIG[@channel_type][:authorization],
      'RequestId' => @request_id,
      'Content-Type' => 'application/json'
    }
  end

  def payload
    payload_map = {
      'version' => version,
      'installer_email_id' => User.current.email,
      'provider_unique_id' => SERVICE_BOT_CONFIG[@channel_type][:app_id],
      'channel_type' => CHANNEL_MAP[@channel_type][:name],
      'domain' => @domain,
      'account_name' => @account.name,
      'cname' => @portal.portal_url.to_s, # freshchannel does not support null update, so sending as ""
      'redirect_url' => @redirect_url,
      'pod' => pod,
      'is_msp' => @account.msp_enabled?,
      'is_admin' => User.current.privilege?(:admin_tasks),
      'create_channel' => create_channel?
    }
    is_beta_version = CHANNEL_PROPERTIES[@channel_type][:is_beta].call(version)
    enable_multi_arch = CHANNEL_PROPERTIES[@channel_type][:enable_multi_arch].call
    payload_map['is_beta'] = is_beta_version unless is_beta_version.nil?
    payload_map['is_admin'] = @is_admin_user if CHANNEL_PROPERTIES[@channel_type][:is_admin_bypass].call
    # Enable multi-tenant architecture for MSP + MS Teams
    payload_map['enable_multi_arch'] = enable_multi_arch if enable_multi_arch
    payload_map
  end

  def installed_app(app)
    @_intalled_app ||= @account.installed_app_data(app)
  end

  def create_channel?
    CHANNEL_PROPERTIES[@channel_type][:create_channel].call(@params)
  end

  def query_params
    return nil if CHANNEL_PROPERTIES[@channel_type][:create_channel].call(@params)
    channel_id = CHANNEL_PROPERTIES[@channel_type][:channel_id].call(@params)
    return nil if channel_id.blank?
    { channel_id: channel_id, workspace_id: @params[:workspace_id] }
  end

  def pod
    Rails.env.production? ? SERVICE_BOT_CONFIG[:freshchannel][:pod_map][PodConfig['CURRENT_POD']] : CHANNEL_MAP[@channel_type][:dev_pod]
  end

  def version
    @_version ||= CHANNEL_MAP[@channel_type][:version].call(@params)
  end
end
