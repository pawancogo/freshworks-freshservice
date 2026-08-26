class Itil::DiscoveriesController < ApplicationController

  include Cmdb::Discovery::Constants
  include Cmdb::Client::DiscoveryErrors
  include Itil::ServiceAuth
  include DiscoveryAuthenticationConcern

  attr_accessor :error_msg

	skip_before_action :check_session, :remove_pjax_param, :check_account_restriction,
	:ensure_proper_protocol, :check_account_state, :check_day_pass_usage, :verify_authenticity_token

	def log_crash
		Rails.logger.error "*** #{@cont_name.humanize} (#{@version}) has crashed for the Account '#{current_account.full_domain}' (#{current_account.id}) with the trace : #{params[:Exception] || 'N/A'} ."
		opt_hash = {:expected => true, :custom_params => { :account_id => current_account.id, :description => "#{@cont_name.humanize} (#{@version}) has crashed." }.merge(params) }
    @agent ? agent_crash_props(opt_hash) : probe_crash_props(opt_hash)
    update_data_trends(params[:Exception], true)
    SidekiqWorker.enqueue(Cmdb::ProbeCrashReport, { account_id: current_account.id, probe_id: opt_hash[:probe_id], crash_params: params }) if !@agent && probe_error_report_enabled?
		NewRelic::Agent.notice_error("Discovery Crash Report : \r\n" + params[:Exception].to_s,opt_hash) unless (@agent && ignorable_exception?(params[:Exception]))
		FsLogger.discovery(log_crash_props(opt_hash)) # Writing to discovery.log for observation through Baikal
		render :json => { success: true }
	end

  def update_data_trends(last_error_msg = nil, is_crash_error = false)
    return unless @probe || (self.class.eql?(Itil::ScanAgentsController) && scan_agent)
    trend = @probe ? Itil::ProbeDataTrend.find_or_create_by(probe_id: @probe.id , version: @probe.version) : Itil::ScanAgentDataTrend.find_or_create_by(scan_agent_id: scan_agent.id , version: scan_agent.version)
    if is_crash_error
      trend.update(crash_error: last_error_msg, crash_count: (trend.crash_count + 1))
    elsif last_error_msg.present? || @error_msg.present?
      trend.update(last_error: last_error_msg || @error_msg)
    end
    report_error(trend.errors.full_messages.join(',')) if trend.errors.present?
  rescue => e
    report_error(e.message)
  end

  def refresh_token
    payload = {}
    begin
      payload[:success] = true
      payload[:account_full_domain] = "https://#{current_account.full_domain}"
      payload[:portal_url] = "https://discovery-#{current_pod}.#{AppConfig[:base_domain][Rails.env]}"
      payload.merge!(access_keys)
    rescue => e
      @error_msg = {action: action, errors: e.message}
      Rails.logger.error "Error while generating discovery common tokens in account #{ Account.current.id }, message: #{ e.message }"
      payload = { success: false, message: 'Refresh token failed' }
    end
    render json: payload
  end

	private

  def check_advanced_itam
    response = { success: false, message: 'ITAM basic features are not accessible when ITAM advanced mode is enabled'}
    response[:uninstall] = true if controller_name.eql?('scan_agents')
    render json: response
  end

  def identify_flow
    device_data_identifier = controller_name.eql?('scan_agents') ? Cmdb::Client::DeviceDataProcessIdentifier.new(params, nil, scan_agent, cloud_discovery_client) : Cmdb::Client::DeviceDataProcessIdentifier.new(params, get_probe, nil, cloud_discovery_client)
    device_data_identifier.call
    @is_cloud_discovery = device_data_identifier.is_cloud_discovery
    @cloud_asset = device_data_identifier.cloud_asset
    @process_sw = device_data_identifier.process_sw
    @retry_method = device_data_identifier.retry_method
  end

  def present_in_archived_workspace?(asset)
    if asset.workspace_archived?
      Rails.logger.error("Could not update archived ci #{asset.id} through discovery for account #{current_account.id}")
      return false
    end
    true
  end

	def log_crash_props(opt_hash) # Check whether probe or agent is crashed and pass the required attributes to the logger type:SA for Scan Agent and type:P for Probe
		@agent ? "id:#{opt_hash[:scan_agent_id]}, ver:#{opt_hash[:scan_agent_version]}, acc:#{current_account.id}, type:SA, os_type:#{opt_hash[:os_type]}, error_code:#{params[:ErrorCode]}, data:#{params.to_json}" : "id:#{opt_hash[:probe_id]}, ver:#{opt_hash[:probe_version]}, acc:#{current_account.id}, type:P, os_type:#{get_probe.host_os}, error_code:0, data:#{params.to_json}"
	end

  def report_error(error_message)
    log_message = "Error in updating #{@probe ? 'probe' : 'scan agent'} data trends: #{error_message}"
    Rails.logger.error log_message
    NewRelic::Agent.notice_error log_message
  end

  def agent_crash_props(opt_hash)
    opt_hash[:scan_agent_id] = scan_agent.id
    opt_hash[:os_type] = Itil::ScanAgent::OS_TYPES.key(scan_agent.os_type).to_s
    opt_hash[:scan_agent_version] = @version
  end

  def probe_crash_props(opt_hash)
    opt_hash[:probe_id] = get_probe.id
    opt_hash[:probe_version] = @version
  end

	def access_keys
		keys = {}
		if @agent
			keys[:registration_key] = current_account.registration_key(:agent, 'windows')
			keys[:access_key] = scan_agent.access_key # To-Do: Remove access key here and in the client side as well
		else
			keys[:registration_key] = current_account.registration_key(:probe, 'windows')
			keys[:access_key] = get_probe.jwt_access_key # To-Do: Remove access key here and in the client side as well
		end
		keys
	end

	def current_account
		return Account.current if Account.current.present?
		# current account is set via subscription_system.rb in application_controller for all endpoints
		# in newer version and for backwards compatibility in older versions
		return super if request.headers['HTTP_HOST'].split('.').first != "discovery-#{current_pod}"
		begin
			registration_key = request.headers['HTTP_REGISTRATIONKEY']
			account_id = JSON.parse(jwt_decode64(registration_key.split('.')[1]))['account_id']
			return Account.fetch_by_id(account_id).make_current if account_id
		rescue => e
			Rails.logger.error("Error while decoding JWT token through Discovery domain at #{controller_name.titleize} controller - #{e.inspect}")
			raise ActiveRecord::RecordNotFound and return
		end
	end

  def current_pod
    CommonConstants::POD_NAME_REGION_MAP[PodConfig['CURRENT_POD']]
  end

  def probe_error_report_enabled?
    get_probe.reports_configuration.key?('send_error_report') && get_probe.reports_configuration['send_error_report']['is_enabled']
  end

	def identify_discovery_type
		@cont_name = controller_name.singularize
		@agent = (@cont_name.to_sym == :scan_agent) ? true : false
		@version = @agent ? scan_agent.version : get_probe.version
	end

  	def ignorable_exception? exception
  		exception.present? && SCAN_AGENT_EXCEPTION_IGNORE_LIST.any? { |e| exception.include?(e) }
  	end

end