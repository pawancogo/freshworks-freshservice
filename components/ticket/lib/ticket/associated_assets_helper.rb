# frozen_string_literal: true
module Ticket::AssociatedAssetsHelper
  def impacted_services
    cmdb_requests = @item.cmdb_impacted_services.includes(item: [:agent, :group])
    render_view(Asset::RequestBlueprint, cmdb_requests, :ok, { view: :associated_impacted_services, root: :associated_impacted_services })
  end

  private

  def get_associated_assets(req_item)
    # req_item will be present only for loaned service request, it will be nil for all other cases.
    cmdb_requests = attached_cmdb_requests(req_item)
    application_requests = attached_application_requests(req_item) if (req_item || @item).respond_to?(:application_requests)
    frame_asset_resp(cmdb_requests, application_requests)
  end

  def attached_cmdb_requests(req_item = nil, item = @item)
    (req_item || item).cmdb_requests.exclude_archived_ws({ join_table: :item, association_name: 'cmdb_config_items'}).includes(:requestable, item: [:user, :ci_type]).all
  end

  def attached_application_requests(req_item = nil, item = @item)
    (req_item || item).application_requests.includes(:requestable, :item)
  end

  def frame_asset_resp(cmdb_requests, application_requests)
    associated_assets = Asset::RequestBlueprint.render_as_hash(cmdb_requests || [], { view: :associated_cis }) || []
    associated_assets += Asset::RequestBlueprint.render_as_hash(application_requests || [], { view: :associated_apps })
    @json_response = {}
    @json_response[:associated_assets] = associated_assets
    add_ci_type_in_meta if @item.loaner_service_request?
    @json_response = @json_response.to_json
    render '/json_response'
  end

  def add_ci_type_in_meta
    ci_type = @item.requested_catalog_items.exclude_archived_ws({ join_table: :item, association_name: 'catalog_items' }).first.item.ci_type
    @json_response[:meta] = {ci_type_id: ci_type.id, ci_type_label: ci_type.label} if ci_type
  end
end
