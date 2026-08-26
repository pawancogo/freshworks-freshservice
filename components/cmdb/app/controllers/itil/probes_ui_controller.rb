class Itil::ProbesUiController < Admin::AdminController
  include GlobalOnlyModuleValidationConcern
  include Cmdb::Discovery::Constants
  include Cmdb::Probe::Util
  include ProbeAdUserSyncParentFeatureConcern

  before_action :load_probe, only: [:activate, :deactivate, :destroy, :update_location, :update_user_field_mapping, :update_managed_by, :update]

  def index
    @items = current_account.probes.visible.includes(:user, :location, :ad_user_field_mapping)
    load_report_specific_properties
    respond_to do |format|
      format.html
    end
  end

  def activate    
    @item.update(active: true, status: Itil::Probe::STATUS[:enabled])
    redirect_to itil_probes_ui_index_path
  end

  def registration_token
    key = current_account.registration_key(:probe, 'windows')
    render json: {key: key}
  end

  def regenerate_registration_token
    current_account.account_additional_settings.update_additional_settings({ "#{REG_TOKEN_REGENERATED_EPOCH_KEYS_IN_ACCOUNT_ADDITIONAL_SETTINGS[:probe]}": Time.now.utc.to_i })
    head :ok
  end

  def deactivate
    @item.update(active: false, status: Itil::Probe::STATUS[:disabled], reports_configuration: nil)
    redirect_to itil_probes_ui_index_path
  end

  def destroy    
    @item.update(deleted: true, reports_configuration: nil)
    respond_to do |format|
      format.html { redirect_back(fallback_location: root_path) }
    end
  end

  def update_user_field_mapping   
    @item.update_attribute(:ad_user_field_mapping_id, params[:ad_user_field_mapping_id]) if(params[:ad_user_field_mapping_id].to_i != @item.ad_user_field_mapping_id)   
    head :ok
  end

  def update_location    
    params[:location_id] = nil if params[:location_id].blank?   
    @item.update_attribute(:location_id, params[:location_id]) if(params[:location_id].to_i != @item.location_id)   
    head :ok
  end

  def update_managed_by
    params[:managed_by] = nil if params[:managed_by].blank?
    @item.update_attribute(:managed_by, params[:managed_by]) if(params[:managed_by].to_i != @item.managed_by)
    head :ok
  end

  def update
    is_updated = Cmdb::ProbeUpdateService.new({ item: @item, payload: params[cname] }).call
    is_updated ? (head :ok) : (render json: { success: false, errors: @item.errors&.full_messages })
  end

  def installer_exist
    render json: { exist: CloudAdapter::Storage.exists?("#{current_account.id}/fs-windows-#{PROBE_DISCOVERY_TYPE}-#{cdn_manifest_version}.msi", S3_CONFIG[:assets_discovery_bucket])}
  end

  def download_probe
    version = cdn_manifest_version
    send_data(CloudAdapter::Storage.read("#{current_account.id}/fs-windows-#{PROBE_DISCOVERY_TYPE}-#{version}.msi", S3_CONFIG[:assets_discovery_bucket]), { filename: probe_filename(version: version) })
  end

  def prep_probe_installer
    SidekiqWorker.enqueue(Cmdb::DiscoveryDownloadsWorker, { os_type: 'windows', src: cdn_probe_src, src_bucket: Cmdb::ProbeDetails::CDN_ORIGIN_BUCKET, version: cdn_manifest_version, discovery_type: PROBE_DISCOVERY_TYPE })
    render json: { success: true }
  end

  private

  def load_probe
    @item = current_account.probes.visible.find(params[:id])
  end

  def allowed_permit_action?
    [:update].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    [
      :location_id, :managed_by, :ad_user_field_mapping_id,
      send_error_report: [:is_enabled],
      send_inactive_report: [:is_enabled, :report_days],
      send_scan_report: [:is_enabled, :report_at, :report_day, :reports_frequency],
      reports_user_ids: []
    ]
  end

  def permit_cname
    :probes_ui
  end

  def load_report_specific_properties
    @items.each do |probe|
      user_ids = probe.reports_configuration['reports_user_ids']
      probe.reports_users = Account.current.users.where(id: user_ids)
                              .joins('INNER JOIN user_emails ON user_emails.account_id = users.account_id AND user_emails.user_id = users.id AND user_emails.primary_role = 1')
                              .select('users.id, users.name, user_emails.email').map { |user| { id: user.id, name: user.name, email: user.email } }
      next unless probe.reports_configuration.dig('send_scan_report', 'is_enabled') && probe.reports_configuration.dig('send_scan_report', 'report_at').present?
      probe.report_time_in_user_zone # convert report time to user's time zone
    end
  end

  def cname
    controller_name.singularize
  end
end
