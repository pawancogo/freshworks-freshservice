class Sharepoint::CallbackHandler
  def initialize(params:)
    @params = params
    @state = JSON.parse BaseRedis.get_key("SHAREPOINT_STATE_#{params[:state]}")
  rescue StandardError
    @errors = Struct.new(:full_messages).new(['sharepoint.token_expired'])
  end

  def call
    return if @errors.present?
    Sharding.select_shard_of(@state['account_id']) do
      account.make_current
      validator.valid? && sharepoint_connector.create_datasource
    end
  rescue ActiveRecord::RecordNotFound
    @errors = Struct.new(:full_messages).new(['sharepoint.token_invalid'])
  end

  def redirect_url
    if errors.present?
      "https://#{@state['request_host']}/a/admin/marketplace/gallery?err_msg=#{errors.full_messages.first}"
    else
      "https://#{@state['request_host']}/a/admin/marketplace/gallery/rd/a/federated/sharepoint/edit?auth=success"
    end
  end

  def errors
    @errors ||= validator.errors
  end

  private

  def application
    @_application ||= Integrations::Application.find_by(name: 'sharepoint')
  end

  def validator
    @_validator ||= Sharepoint::CallbackValidator.new(query_params: @params, tenant_id: tenant_id)
  end

  def account
    @_account ||= Account.fetch_by_id(@state['account_id'])
  end

  def sharepoint_connector
    new_sharepoint_connector.config_data = {
      tenant_id: tenant_id,
      installed_by: @state['user_id'],
      domain: domain
    }.with_indifferent_access
    new_sharepoint_connector
  end

  def new_sharepoint_connector
    @_new_sharepoint_connector ||= begin
      integrated_resource = installed_application.integrated_resources.new(remote_integratable_id: tenant_id)
      Sharepoint::Connector.new(resource: integrated_resource)
    end
  end

  def domain
    sites.find {|site| !site[:isPersonalSite] && site[:displayName] }[:siteCollection][:hostname]
  end

  def sites
    @_sites ||= Sharepoint::Api::Sites.new(tenant_id: tenant_id).call[:value]
  end

  def installed_application
    @_installed_application ||= account.sharepoint_integration || new_installed_application
  end

  def new_installed_application
    account.installed_applications.build(application: application)
  end

  def token_body
    @_token_body ||= Sharepoint::Api::RefreshToken.new(params: @params).call
  end

  def access_token
    token_body['access_token']
  end

  def tenant_id
    return unless @params[:code]
    @_tenant_id ||= (JSON.parse Base64.decode64(access_token.split('.')[1]))['tid']
  end
end
