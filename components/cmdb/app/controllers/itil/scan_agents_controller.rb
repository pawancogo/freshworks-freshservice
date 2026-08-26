class Itil::ScanAgentsController < Itil::DiscoveriesController
  before_action { |c| c.requires_feature(:cmdb, true) }

	include Cmdb::Client::DiscoveryErrors
	include Cmdb::Discovery::Constants
	include Cmdb::ScanAgentsUtil

	skip_before_action :check_privilege

  before_action :check_advanced_itam, only: [:register, :add_device, :refresh_token, :update_version, :get_manifest_agent, :get_manifest_mac_agent, :get_manifest_linux_agent, :check_for_update], if: -> { Account.current.itam_advanced? }
  before_action :validate_os_type, only: [:register]
  before_action -> { agent_registration_privilege(params[:type])  }, only: [:register]
	before_action :agent_operations_privilege, except: :register
	before_action :identify_discovery_type, only: [:log_crash, :refresh_token]
	before_action :load_agent_info, only: [:check_for_update, :download_latest, :add_device]
	before_action :check_threshold, only: [:add_device], unless: -> { Account.current.itam_rate_limit? }
  before_action :identify_flow, only: [:add_device]
	after_action :set_response_header, only: [:add_device, :update_version, :log_crash]
  after_action :update_data_trends, except: [:register, :download_latest, :add_usage_data]

  attr_accessor :error_msg

	def register
		type = Itil::ScanAgent::OS_TYPES[params[:type].to_sym]
		if old_agent
			# To avoid duplication if agent is uninstalled and installed in a machine
			old_agent.config_item_id,old_agent.uninstalled,old_agent.status = nil, true, Itil::ScanAgent::STATUS_CODES[:uninstalled_successfully]
			old_agent.save!
		end
		serial_no = params[:serial_number].strip if params[:serial_number].present?
		# To avoid duplication when a machine is formatted with agent and then new agent installed after installing new os in that machine
		Itil::ScanAgent.where('serial_number = ? and config_item_id is not null', serial_no).update_all('config_item_id=NULL') if serial_no
		@scan_agent = current_account.scan_agents.new(serial_number: params['serial_number'].strip, os_type: type, version: params[:version])
		response_hash = @scan_agent.save ? { success: true } : { success: false, error_code: ERROR_CODES_BY_KEY[:other_exceptions], errors: @scan_agent.errors }
		response.headers['AccessKey'] = scan_agent.access_key
    update_data_trends() if response_hash[:success]
    Rails.logger.error "Error in Scan Agent - register for the account  #{current_account.id}. Message: #{@scan_agent.errors.full_messages}" unless response_hash[:success]
    render json: response_hash
	end

  def add_device
    uuid = SecureRandom.uuid
		asset = scan_agent.config_item
    is_discovery_enabled = asset.present? ? asset.is_discovery_enabled? && asset.is_active? && present_in_archived_workspace?(asset) : true
    response = { success: true, retry: @retry_method }
    uuid = SecureRandom.uuid
    if is_discovery_enabled
      enqueue_scan_agent_job(uuid)
      response[:message] = 'Data has been enqueued successfully.'
    else
      Rails.logger.info("Discovery Disabled for the asset with id - #{asset.id} for the account - #{current_account.id}")
      response[:message] = 'Discovery is disabled for the asset'
    end
  rescue => e
    Rails.logger.error "Error in Scan Agent - add_device. UUID: #{uuid}, Message: #{e.message}"
    @error_msg = { action: action, errors: e.message }
    response = { success: false }
  ensure
    render json: response
  end

  def update_status
    assign_auto_upgrade_status if params[:auto_upgrade_status].present?
    assign_status if params[:status].present?

    @response_hash ||= scan_agent.save ? { success: true } : { success: false, errors: scan_agent.errors }
    @error_msg = { action: action, errors: @response_hash[:errors] } unless @response_hash[:success]
    render json: @response_hash
  end

	def update_version
		scan_agent.version = params[:version] if params[:version]
		response ||= scan_agent.save ? {:success => true } : {:success => false, :errors => scan_agent.errors}
    @error_msg = { action: action, errors: response[:errors] } unless response[:success]
  	render :json => response
	end

	  %w(windows linux mac).each do |os_type|
	  	define_method("get_manifest_#{os_type}_agent") do
	  		render :json => {:success => true , :url => manifest_s3_url(os_type) }
	  	end
	  end
	  # we can remove this alias when we stop support the agent < 2.0
	  alias_method "get_manifest_agent", "get_manifest_windows_agent"

  def check_for_update
    # Compares with latest version of agent (using agent-manifest.json) and returns a boolean whether a new update is available or not
    render json: { success: true, update_available: update_available?, latest_version: latest_agent_version(@os_tpye) }
  rescue => e
    @error_msg = { action: action, error_code: ERROR_CODES_BY_KEY[:other_exceptions], errors: e.message }
    render json: { success: false, error_code: ERROR_CODES_BY_KEY[:other_exceptions], errors: e.message}
  end

  def download_latest
    send_data(CloudAdapter::Storage.read(agent_src(@os_type), Cmdb::ProbeDetails::BUCKET), { filename: "fs-#{@os_type}-agent-#{@agent_version}.#{Cmdb::Discovery::Constants::INSTALLERS[@os_type]}" })
  end

  def add_usage_data
    SidekiqWorker.enqueue(Cmdb::SoftwareUsageWorker, { params: params, scan_agent_id: scan_agent.id})
    render json: { success: true, message: 'Software usage info has been enqueued successfully.'}
  end

	private

  def validate_os_type
    head :ok unless Itil::ScanAgent::OS_TYPES.key?(params[:type]&.to_sym)
  end

  def assign_auto_upgrade_status
    key = params[:auto_upgrade_status]&.to_sym
    scan_agent.auto_upgrade_status = Itil::ScanAgent::AUTO_UPGRADE_STATUS[key] if Itil::ScanAgent::AUTO_UPGRADE_STATUS.key?(key)
  end

  def assign_status
    status = params[:status]&.to_i
    if Itil::ScanAgent::STATUS_CODES.value?(status)
      scan_agent.status, scan_agent.uninstalled, scan_agent.config_item_id = status, true, nil
    else
      @response_hash = { success: false , errors: 'Invalid Status Code'.freeze }
    end
  end

  def enqueue_scan_agent_job(uuid)
    payload_path = "#{SCAN_AGENT_ASSET_PAYLOAD_PATH}/#{current_account.id}/#{uuid}"
    CloudAdapter::Storage.store(payload_path, params.to_json, S3_CONFIG[:assets_discovery_bucket])
    # should not enqueue worker for cloud discovery if asset is not associated to scan agent
    args = { uuid: uuid, scan_agent_id: scan_agent.id, is_cloud_discovery: @is_cloud_discovery, process_sw: @process_sw }
    SidekiqWorker.enqueue(Cmdb::ScanAgentWorker, args) if can_queue_scan_agent_job?
  end

  def can_queue_scan_agent_job?
    !agent_queued?(scan_agent.id) && !cloud_discovery_client.more_than_one_asset_matched && @retry_method.eql?('no_retry') # @retry_method can be removed after migrating cloud assets into Hardware for all customers
  end

  def cloud_asset_linked?
    @cloud_asset.present?
  end
		
		def manifest_s3_url(os_type)
			CloudAdapter::Storage.url_for("#{Cmdb::ProbeDetails.const_get("#{os_type.upcase}_AGENT_FOLDER")}/#{Cmdb::ProbeDetails::AGENT_MANIFEST}",
        						Cmdb::ProbeDetails::BUCKET)
		end

		def agent_operations_privilege
		  begin
		  		access_key = request.headers['AccessKey']
				@payload_id = JSON.parse(jwt_decode64(access_key.split('.')[1]))['id']
				head :ok and return unless scan_agent
				JWT.decode access_key, scan_agent.access_key_secret
				perform_agent_operation
      rescue => e
        error_msg = {action: action, errors: e.message}
        update_data_trends(error_msg)
		  		Rails.logger.error "discovery agent access failure - #{e.message}"
				head :ok
		  end
		end

		def scan_agent
			@scan_agent ||= Itil::ScanAgent.find_by(id: @payload_id)
		end

		def set_response_header
		  response.headers["RegistrationKey"] = current_account.registration_key(:agent, Itil::ScanAgent::OS_TYPES.invert[scan_agent.os_type].to_s) unless current_account.registration_key(:agent, Itil::ScanAgent::OS_TYPES.invert[scan_agent.os_type].to_s).eql?(request.headers["RegistrationKey"])
		  response.headers["AccessKey"] = scan_agent.access_key if request.headers["AccessKey"] != scan_agent.access_key
		end

		def old_agent
			@old_agent ||= begin
				if request.headers['AgentIdentifier']
					agent_access_key = request.headers['AgentIdentifier']
					old_agent_id = JSON.parse(jwt_decode64(agent_access_key.split('.')[1]))['id'] rescue nil
					Itil::ScanAgent.find_by(id: old_agent_id) if old_agent_id
				end
			end
		end


		def perform_agent_operation
			if scan_agent.status == 1
				head :ok
			elsif scan_agent.uninstalled && !action_name.eql?("update_status")
				scan_agent.update_attribute(:status, Itil::ScanAgent::STATUS_CODES[:uninstallation_triggered])
    			render :json => {success: false, uninstall: true}
  			end
		end

		def update_available?
		  Gem::Version.new(@agent_version) < Gem::Version.new(latest_agent_version(@os_type))
		end

		def load_agent_info
			@os_type = Itil::ScanAgent::OS_TYPES.key(scan_agent.os_type).to_s
			@agent_version = request.headers['HTTP_AGENTVERSION'] || scan_agent.version
		end

  def check_threshold
    # It is a temp fix.  Once the software uniqueness is done in the mac agent, we can remove this code on itam_rate_limit cleanup.
    render json: {success: true, message: 'Data process limit for mac exceeded.'} if(@os_type == 'mac' && @scan_agent.config_item_id.present? && @scan_agent.updated_at > (Time.now - 1.day))
  end

  def cloud_discovery_client
    @cloud_discovery_client ||= Cmdb::Client::ScanAgentCloudVirtualAssetDiscovery.new({ account: current_account, item: params['items'].last, scan_agent: scan_agent})
  end
end
