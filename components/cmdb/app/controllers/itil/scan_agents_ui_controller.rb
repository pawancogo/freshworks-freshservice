require 'open-uri'

class Itil::ScanAgentsUiController < Admin::AdminController
  
  include Cmdb::ScanAgentsUtil
  include Cmdb::Discovery::Constants
  include GlobalOnlyModuleValidationConcern
  include GettingStarted::AccountOnboardingConcern
  
  before_action { |c| c.requires_feature :cmdb }
  
  before_action :load_items, only: [:uninstall]
  before_action :check_os_type, only: [:agent_exist, :dload_agent, :start_dload, :registration_token]
  after_action :save_onboarding_progress, only: [:index], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service

  def index
    sa_filter = ScanAgentsFilter.new(0).filter
    @items_count = scoper.where(sa_filter[:conditions]).count()
    respond_to do |format|
      format.html
    end
  end

  def filter_scan_agents
    args = {:account => current_account,:params => params,:view_context => view_context}
    data_fetcher = params[:sSearch].blank? ? ScanAgentsData.new(args) : ScanAgentsSearchData.new(args)
    @scan_agents = data_fetcher.get_data
    total_entries = @scan_agents.pop
    render :json => { :iTotalRecords => total_entries, :iTotalDisplayRecords => total_entries, :sEcho => params[:sEcho].to_i, :aaData => @scan_agents }.to_json
  end

  def uninstall
    current_account.scan_agents.where(id:@items).update_all(uninstalled: true)
    render :json => { :success => true }
  end

  def agent_exist
    render json: { exist: CloudAdapter::Storage.exists?("#{current_account.id}/fs-#{@os_type}-agent-#{cdn_latest_agent_version(@os_type)}.#{@extension}", S3_CONFIG[:assets_discovery_bucket])}
  end

  def dload_agent
    send_data(CloudAdapter::Storage.read("#{current_account.id}/fs-#{@os_type}-agent-#{cdn_latest_agent_version(@os_type)}.#{@extension}", S3_CONFIG[:assets_discovery_bucket]), {filename: "fs-#{@os_type}-agent-#{cdn_latest_agent_version(@os_type)}.#{@extension}"})
  end

  def start_dload
    SidekiqWorker.enqueue(Cmdb::DiscoveryDownloadsWorker, { os_type: @os_type, src: agent_installer_src, src_bucket: Cmdb::ProbeDetails::CDN_ORIGIN_BUCKET, version: cdn_latest_agent_version(@os_type), discovery_type: AGENT_DISCOVERY_TYPE })
    render :json => {:success => true}
  end

  def registration_token
    key = current_account.registration_key(:agent, @os_type)
    render json: {key: key}
  end

  def regenerate_registration_token
    if params[:os_type].eql?('windows')
      current_account.account_additional_settings.update_additional_settings({"#{REG_TOKEN_REGENERATED_EPOCH_KEYS_IN_ACCOUNT_ADDITIONAL_SETTINGS[:windows_agent]}": Time.now.utc.to_i})
      response_msg = { success: true }
    else
      response_msg = { success: false, message: 'Registration token can be only regenerated for windows' }
    end
    render json: response_msg
  end

  private

  def load_items
    if params[:ids]
      @items = params[:ids]
    else
      @items = [params[:id]]
    end
  end

  def scoper
    current_account.scan_agents.permissible_through_config_items(User.current)
  end

  def check_os_type
    @os_type = params[:os_type]
    if Cmdb::Discovery::Constants::INSTALLERS.keys.include? @os_type
      @extension = Cmdb::Discovery::Constants::INSTALLERS[@os_type]
    else
      render :json => {:success => false, :error => t('denied_operation')}
    end
  end

  def agent_installer_src
    @os_type.eql?('linux') ? LINUX_INSTALLER_SCRIPT : cdn_agent_src(@os_type)
  end

end
