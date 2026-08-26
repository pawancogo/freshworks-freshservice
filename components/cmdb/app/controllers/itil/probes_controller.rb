class Itil::ProbesController < Itil::DiscoveriesController

  include Helpdesk::ToggleEmailNotification
  include Cmdb::Client::DiscoveryErrors
  include Cmdb::Probe::Util
  include ProbeAdUserSyncParentFeatureConcern

  skip_before_action :check_privilege
  before_action :check_advanced_itam, only: [:add_config_items, :asset_audit, :report_urls, :fetch_oids], if: -> { Account.current.itam_advanced? || Account.current.itam_powered_from_device42? }
  before_action :probe_registration_privilege, only: :register
  before_action :probe_operations_privilege, except: :register
  before_action :identify_discovery_type, only: [:log_crash, :refresh_token]
  before_action :set_crashed_status, only: [:log_crash]
  before_action :validate_oid_version, only: [:fetch_oids]
  before_action :set_active_status, except: [:register, :remove_probe, :log_crash, :sccm_error_report]
  before_action :identify_flow, only: [:add_config_items]

  after_action  :update_data_trends, except: [:register, :download_latest, :fetch_oids, :discovery_configurations, :log_health_report, :sccm_error_report, :asset_audit]

  attr_accessor :error_msg

  def register
    disable_if_probe_exist
    @probe = current_account.probes.new(params[:probe])
    response_json = @probe.save ? { success: true } :
      { success: false, error_code: ERROR_CODES_BY_KEY[:other_exceptions],
        errors: @probe.errors }
    response.headers["AccessKey"] = get_probe.jwt_access_key if response_json[:success]
    response_json[:itam_advanced] = true if current_account.itam_advanced?
    update_data_trends() if response_json[:success]
    Rails.logger.error "Error in Probe - register for the account #{current_account.id}. Message: #{@probe.errors.full_messages}" unless response_json[:success]
    render :json => response_json
  end

  def update_probe
    response_json = get_probe.update(params[:probe]) ? { success: true, probe_id: get_probe.id } :
      { success: false, error_code: ERROR_CODES_BY_KEY[:other_exceptions],
        errors: get_probe.errors.full_messages }
    @error_msg = {action: action, error_code: ERROR_CODES_BY_KEY[:other_exceptions], errors: response_json[:errors]} unless response_json[:success]
    render :json => response_json
  end

  def remove_probe
    response_json = get_probe.update(deleted: true, reports_configuration: nil) ? { success: true, probe_id: get_probe.id } :
      { success: false, error_code: ERROR_CODES_BY_KEY[:other_exceptions],
        errors: get_probe.errors.full_messages }
    @error_msg = {action: action, error_code: ERROR_CODES_BY_KEY[:other_exceptions], errors: response_json[:errors]} unless response_json[:success]
    render :json => response_json
  end

  def add_user
    uuid = SecureRandom.uuid
    payload_path = "#{Cmdb::Discovery::Constants::PROBE_USER_PAYLOAD_PATH}/#{current_account.id}/#{uuid}"
    CloudAdapter::Storage.store(payload_path, params.to_json, S3_CONFIG[:assets_discovery_bucket])
    SidekiqWorker.enqueue(Cmdb::ProbeWorker, { uuid: uuid, probe_id: get_probe.id, sync: 'user' })
    response = { success: true, message: 'User info has been enqueued successfully.' }
  rescue => e
    Rails.logger.error "Error in Probe - add_user. UUID: #{uuid}, Message: #{ e.message }"
    @error_msg = {action: action, errors: e.message}
    response = { success: false }
  ensure
    render json: response
  end

  def add_config_items
    uuid = SecureRandom.uuid
    if can_queue_job?
      store_in_s3("#{Cmdb::Discovery::Constants::PROBE_ASSET_PAYLOAD_PATH}/#{current_account.id}/#{uuid}", params.to_json, S3_CONFIG[:assets_discovery_bucket])
      SidekiqWorker.enqueue(Cmdb::ProbeWorker, { uuid: uuid, probe_id: get_probe.id, sync: 'asset', is_sccm_request: sccm_request?, is_cloud_discovery: @is_cloud_discovery, asset_id: @cloud_asset&.id, process_sw: @process_sw })
      response = { success: true, message: 'Asset info has been enqueued successfully.' }
    else
      response = { success: true, message: 'Criteria not matched to enqueue asset info.'}
    end
  rescue => e
    Rails.logger.error "Error in Probe - add_config_items. UUID: #{uuid}, Message: #{ e.message }"
    @error_msg = {action: action, errors: e.message}
    response = { success: false }
  ensure
    render json: response
  end

  def ad_user_fields_mapping    
    mapping = Cmdb::AdUserFieldMapping.find(get_probe.ad_user_field_mapping_id) || Cmdb::AdUserFieldMapping.default_mappings.first    
    render :json => {:success => true, :data => mapping.ad_user_attributes, :mapping_changed => get_probe.field_mapping_changed? ? true : false }   
  rescue => e
    @error_msg = {action: action, error_code: ERROR_CODES_BY_KEY[:other_exceptions], errors: e.message}
    render :json => {:success => false, :error_code => ERROR_CODES_BY_KEY[:other_exceptions], :errors => e.message}   
  end

  def asset_audit
    if current_account.features_included?(:discovery_daily_audit)
      Cmdb::Client::LastAuditDateUpdater.new(params, get_probe.id, :probe).update_date
      response = { success: true, message: 'Asset identification info has been enqueued successfully' }
      render json: response
    else
      render json: { success: false, message: 'Discovery Last Audit Update feature is not present in the account' }
    end
  end
    
  def synchoronize    
    if valid_sync?
      user_sync_done if (params['type'] == 'user' && !get_probe.sccm?)
      get_probe.update(last_refreshed: Time.zone.now)# This updation of last refreshed can be removed once the versions below 4.14.0 are deprecated
    else
      raise "unknown action"
    end
    render :json => {:success => true}    
  rescue => e
    @error_msg = {action: action, error_code: ERROR_CODES_BY_KEY[:other_exceptions], errors: e.message}
    render :json => {:success => false, :error_code => ERROR_CODES_BY_KEY[:other_exceptions], :errors => e.message}   
  end

  def check_for_update
    # Compares with latest version of probe (in probe-manifest.json) and returns a boolean whether a new update is available or not
    probe_current_version = request.headers['HTTP_PROBEVERSION'] || get_probe.version
    render json: { success: true, update_available: latest_version?(probe_current_version), latest_version: manifest_version }
  rescue => e
    @error_msg = {action: action, error_code: ERROR_CODES_BY_KEY[:other_exceptions], errors: e.message}
    render json: { success: false, error_code: ERROR_CODES_BY_KEY[:other_exceptions], errors: e.message}
  end

  def download_latest
    send_data(CloudAdapter::Storage.read(probe_src , Cmdb::ProbeDetails::BUCKET), { filename: probe_filename })
  end

  def fetch_oids
    if CloudAdapter::Storage.exists?(oid_src(params[:version]), Cmdb::ProbeDetails::BUCKET)
      oid_data = CloudAdapter::Storage.read(oid_src(params[:version]) , Cmdb::ProbeDetails::BUCKET)
      render json: {success: true, csv_data: oid_data}
    else
      render json: {success: false, reason: "OIDs were not found"}
    end
  end

  def discovery_configurations
    response_json = { snmp_discovery_skip_match_ip: current_account.features_included?(:snmp_discovery_skip_match_ip), discovery_daily_audit: current_account.features_included?(:discovery_daily_audit),
                      native_discovery_cloud_recon_v2: current_account.native_discovery_cloud_recon_v2?, itam_advanced: current_account.itam_advanced? }
    refresh_probe if reports_version?
    stop_scheduled_report if reports_version? && current_account.itam_advanced?
    add_reports_configuration(response_json) if reports_version?
    render json: response_json
  end

  def report_urls
    response_json = { success: true, urls: {} }
    begin
      files_arr = []
      if params[:files].present?
        JSON.parse(params[:files]).each do |file_for|
          files_arr << Cmdb::Discovery::Constants::PROBE_LOG_FILES[file_for.to_sym]
        end
        folder = Cmdb::Discovery::Constants::PROBE_LOG_DUMP_FOLDER
      else
        files_arr = Cmdb::Discovery::Constants.const_get("#{Itil::Probe::TYPE.invert[get_probe.configuration_type]&.to_s.upcase}_PROBE_REPORT_FILES")
        folder = Cmdb::Discovery::Constants::PROBE_EMAIL_REPORTS_FOLDER
      end
      files_arr.each do |file|
        response_json[:urls][file] = construct_url(folder, file)
      end
    rescue => e
      Rails.logger.error("Couldn't create presigned URL for Account ID: #{current_account.id}, Probe ID: #{get_probe.id}. Here's why: #{e.message}")
      @error_msg = { action: action, error_code: ERROR_CODES_BY_KEY[:other_exceptions], errors: e.message }
      response_json = { success: false, errors: e.message }
    end
    render json: response_json
  end

  def log_errors
    SidekiqWorker.enqueue(Cmdb::ProbeErrorLogger, { probe_id: get_probe.id, device_error_logs: params[:device_errors_uploaded], agent_task_logs: params[:agent_tasks_uploaded] })
    render json: { success: true, message: 'ProbeErrorLogger has been enqueued successfully' }
  rescue => e
    Rails.logger.error("ProbeErrorLogger not enqueued for Account ID: #{Account.current.id}, Probe ID: #{get_probe.id}, Error: #{e.message}")
    @error_msg = { action: action, error_code: ERROR_CODES_BY_KEY[:other_exceptions], errors: e.message }
    render json: { success: false }
  end

  def log_health_report
    FsLogger.discovery("id:#{get_probe.id}, ver:#{get_probe.version}, acc:#{current_account.id}, type:P, os_type:#{get_probe.host_os}, error_code:0, data:#{params[:report].to_json}")
    update_is_auto_upgrade_disabled(params[:report][:auto_upgrade_disabled]) if params[:report].key?(:auto_upgrade_disabled)
    render json: {success: true}
  end

  def update_is_auto_upgrade_disabled(auto_upgrade_disabled)
    get_probe.update(is_auto_upgrade_disabled: auto_upgrade_disabled)
  end

  def sccm_error_report
    if probe_error_report_enabled?
      SidekiqWorker.enqueue(Cmdb::SccmErrorReport, { probe_id: get_probe.id, errors: params[:errors] } )
      response = { success: true, message: 'SCCM error info has been enqueued successfully' }
    else
      response = { success: false, status: 403, message: 'Probe error report not enabled' }
    end
    get_probe.update(status: Itil::Probe::STATUS[:config_error])
    render json: response
  end

private

  def require_json_response_on_feature_absence?
    true
  end

  def allowed_permit_action?
    [:register, :update_probe].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    %i(host_name host_os ip_address serial_number configuration_type location_id version name description)
  end

  def permit_cname
    :probe
  end

  def get_probe
    @probe ||= set_probe
  end

  def set_probe
    access_key = request.headers['AccessKey']
    raise MissingAuthorizationHeadersError unless access_key.present?
    @payload_id = JSON.parse(jwt_decode64(access_key.split('.')[1]))['id']
    @probe = current_account.probes.where({ id: @payload_id }).first
  end

  def reports_version?
    probe_version = request.headers['HTTP_PROBEVERSION'] || get_probe.version
    Gem::Version.new(probe_version) >= PROBE_REPORT_VERSION# version '4.14.0' is the version from which reports configration is applicable
  end

  def add_reports_configuration(hash)
    hash[:send_error_report] = get_probe.reports_configuration.try(:[], "send_error_report") || {}
    hash[:send_scan_report] = scan_report_configuration
  end

  def scan_report_configuration
    scan_report_config = get_probe.reports_configuration.try(:[], "send_scan_report") || {}
    return scan_report_config if scan_report_config.blank? || !scan_report_config.try(:[], "is_enabled")
    report_time = scan_report_config['report_at'].in_time_zone('UTC')
    scan_report_config['report_at'] = "#{parse_time(report_time.hour)}:#{parse_time(report_time.min)}"
    scan_report_config
  end

  def parse_time(value)
    value.to_s.rjust(2, '0')
  end

  def disable_if_probe_exist
    #currently hostname will be used as a only search criteria to identify Host. serial_number has been introduced along with the Probe version 1.11. Search along with serial_number changes should be done in future.
    probe = current_account.probes.visible.find_by(host_name: params[:probe][:host_name])
    if probe
      params[:probe][:location_id] = probe.location_id
      probe.update(deleted: true, reports_configuration: nil)
    end
  end

  def s3_path(folder, file)
    "#{folder}/#{current_account.id}/#{get_probe.id}/#{file}"
  end

  def construct_url(folder, file)
    CloudAdapter::Storage.url_for(s3_path(folder, file), S3_CONFIG[:assets_discovery_bucket], { action: :put, expires_in: 300 })
  end

  def probe_operations_privilege
    begin
      unless get_probe.try(:is_active?)
        err_msg = ( @probe.nil? || @probe.deleted ) ? { code: ERROR_CODES_BY_KEY[:discovery_type_deleted], msg: "deleted" } : { code: ERROR_CODES_BY_KEY[:discovery_type_disabled], msg: "disabled" }
        error_msg = { action: action, error_code: err_msg[:code], errors: "This Freshservice probe is #{err_msg[:msg]}." }
        update_data_trends(error_msg)
        render json: { success: false, error_code: err_msg[:code], errors: "This Freshservice probe is #{err_msg[:msg]}." } and return
      end
      access_key = request.headers['AccessKey']
      JWT.decode access_key, get_probe.jwt_access_key_secret
    rescue JWT::DecodeError => e
      Rails.logger.error "discovery probe access failure - #{e.message}"
      error_msg = { action: action, error_code: ERROR_CODES_BY_KEY[:other_exceptions], errors: e.message }
      update_data_trends(error_msg)
      render json: { success: false, error_code: ERROR_CODES_BY_KEY[:other_exceptions], errors: "error while authenticating - #{e.message}" }
    rescue MissingAuthorizationHeadersError => e
      Rails.logger.error "discovery probe access failure - #{e.message}"
      error_msg = { action: action, error_code: ERROR_CODES_BY_KEY[:discovery_type_disabled], errors: e.message }
      update_data_trends(error_msg)
      render json: { success: false, error_code: ERROR_CODES_BY_KEY[:discovery_type_disabled], errors: 'Autorization Headers Missing' } and return
      # General rescue is not needed as of now; we may need this in future with respect to probe changes
      # rescue => e
      # Rails.logger.error "discovery probe access failure - #{e.message}"
      # NewRelic::Agent.notice_error(e)
      # render json: { success: false, error_code: ERROR_CODES_BY_KEY[:discovery_type_disabled], errors: "error while authenticating - #{e.message}" } and return
    end
  end

  def refresh_probe
    get_probe.update(last_refreshed: Time.zone.now)
  end

  def stop_scheduled_report
    return if get_probe.reports_configuration.try(:[], 'send_scan_report').blank? || !get_probe.reports_configuration['send_scan_report']['is_enabled']
    get_probe.reports_configuration['send_scan_report'] = {}
    get_probe.save
  end

  def validate_oid_version
    probe_version = request.headers['HTTP_PROBEVERSION'] || get_probe.version
    return if Gem::Version.new(probe_version) < Gem::Version.new('4.8.0') # version '4.8.0' is the least version from which versioned-devices-csv is applicable
    if params[:version].blank?
      render json: { success: false, reason: "version cannot be blank" }
    elsif params[:version].to_i > MAX_OID_VERSION || params[:version].to_i < MIN_OID_VERSION
      render json: { success: false, reason: "version must be within #{MIN_OID_VERSION} - #{MAX_OID_VERSION}" }
    end
  end

  def sccm_request?
    request.headers['HTTP_SCCM'] && "true".eql?(request.headers['SCCM'])
  end

  def user_sync_done
    SidekiqWorker.enqueue(Cmdb::AdUsersImportStatusNotification, {:probe_id => get_probe.id})
  end

  def valid_sync?
    params[:type] && params[:sync] && ['user','device'].include?(params['type']) && params['sync'].eql?('done')
  end

  %w(active crashed).each do |status_name|
    define_method("set_#{status_name}_status") do
      get_probe.update(status: Itil::Probe::STATUS[status_name.to_sym]) if get_probe.status != Itil::Probe::STATUS[status_name.to_sym]
    end
  end

  def can_queue_job?
    !@is_cloud_discovery || (!cloud_discovery_client.more_than_one_asset_matched && discovery_enabled_for_cloud_asset? && @retry_method.eql?('no_retry')) # @retry_method can be removed after migrating cloud assets into Hardware for all customers
  end

  def discovery_enabled_for_cloud_asset?
    return true unless @cloud_asset
    discovery_enabled = @cloud_asset.is_discovery_enabled? && @cloud_asset.is_active?
    Rails.logger.info("Discovery disabled for the cloud asset with id - #{@cloud_asset.id} for the account - #{current_account.id}") unless discovery_enabled
    discovery_enabled && present_in_archived_workspace?(@cloud_asset)
  end

  def cloud_discovery_client
    @cloud_discovery_client ||= Cmdb::Client::ProbeCloudVirtualAssetDiscovery.new({ account: current_account, item: params['items'].last, probe: get_probe})
  end
end
