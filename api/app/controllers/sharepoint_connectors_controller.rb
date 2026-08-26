class SharepointConnectorsController < ApiApplicationController
  skip_before_action :load_object
  skip_before_action :set_current_account, :check_privilege, :check_session,
                     :check_day_pass_usage_with_user_time_zone, :set_cache_buster,
                     only: [:callback]
  before_action :check_feature, only: [:index, :sites, :update, :sync_history, :sync_details, :export]
  before_action :check_feature_with_redirect, only: [:oauth]
  SHAREPOINT_MKP_PATH = '/a/admin/marketplace/gallery/rd/a/federated/sharepoint/edit'
  def oauth
    redirect_to(current_account.sharepoint_integration ? SHAREPOINT_MKP_PATH : sharepoint_oauth_url)
  end

  def callback
    callback_handler.call
    redirect_to callback_handler.redirect_url
  end

  def index
    render_data(sharepoint_connectors_json)
  end

  def sites
    render_data(sharepoint_sites_json)
  end

  def update
    if sharepoint_connector.installed?
      sharepoint_connector.update_datasource(params)
      render_data(sharepoint_connector_json)
    else
      render_base_error(:not_found, :not_found)
    end
  end

  def sync_history
    render_data(sync_history_response)
  end

  def sync_details
    render_data(sharepoint_connector.sync_details(params))
  end

  def export
    export_response = Sharepoint::Export::ExportHandler.new({
        connector: sharepoint_connector,
        sync_id: params[:sync_id]}
      ).call
    export_response[:headers].each do |name, value|
      response.set_header(name, value)
    end if export_response[:headers]
    render_data(export_response[:body])
  end

  private

  def sync_history_response
    current_account.mee_sharepoint_sync_logs? ? {
      sync_history:  sharepoint_connector.sync_history_with_processed_status,
      meta: last_sync
    } : {
      sync_history:  sharepoint_connector.cached_sync_history,
    }
  end
  def last_sync
    {
      last_sync: sharepoint_connector.cached_sync_history&.sort_by { |record| record['start_time'] }&.last
    }
  end
  def check_feature
    return if current_account.sharepoint? && current_account.features_included?(:virtual_agent)
    render_request_error(:feature_not_available, :forbidden)
  end

  def check_feature_with_redirect
    return if current_account.sharepoint?
    redirect_to '/a/admin/marketplace/gallery?err_msg=sharepoint.feature_not_available'
  end

  def sharepoint_connector_json
    SharepointConnectorsBlueprint.render_as_json(sharepoint_connector, view: :index)
  end

  def sharepoint_connector
    @_sharepoint_connector ||= Sharepoint::Connector.new(id: params[:id])
  end

  def sharepoint_sites_json
    SharepointConnectorsBlueprint.render_as_json(
      sharepoint_connector.non_personal_sites(skip_token: params[:skip_token]),
      view: :sites,
      root: :sites,
      meta: { skip_token: sharepoint_connector.next_page_skip_token },
      sharepoint_connector_id: params[:id]
    )
  end

  def sharepoint_connectors_json
    SharepointConnectorsBlueprint.render_as_json(sharepoint_connectors, view: :index, root: :sharepoint_connectors)
  end

  def sharepoint_connectors
    Sharepoint::Connector.all
  end

  def callback_handler
    @_callback_handler ||= Sharepoint::CallbackHandler.new(params: params)
  end

  def sharepoint_oauth_url
    Sharepoint::OauthUrl.new(request: request).call
  end
end
