module SupportCisMethods
  include Cmdb::CmdbHelper

  def render_requester_cis(module_type, is_mobile_req = false)
    associations = [:ci_type, :user, :department, :agent, :location, :group]
    render json: scoper.includes(associations).order(:name).map { |item| item.to_mob_json_search()['config_item'] } and return if is_mobile_req
    render json: { success: true }.merge(requester_assets_response(module_type.to_s))
  end

  def render_all_cis_with_fields(module_type)
    render json: { success: false } and return unless attach_any_assets?(module_type)
    search_results = Cmdb::SearchAssetAssociation.new(module_type, :requester_portal, params).search_assets_with_fields
    render json: { success: false, err_msg: I18n.t('common.something_went_wrong') } and return if search_results.nil?
    search_results[:success] = true
    render json: search_results
  end

  def render_search_assets
    search_data_hash = { sSearch: params[:sSearch], iSortCol_0:  es_index_vs_colname(params[:iSortCol_0]), sSortDir_0: params[:sSortDir_0] }
    items = Cmdb::ConfigItem.search_assets_for_mobile(current_account, search_data_hash, (params[:page] || 1), (params[:per_page] || 30))
    render json: { results: items.map { |item| item.to_mob_json_search()['config_item'] } }
  end

  def requester_assets_response(module_type)
    util_obj = Cmdb::AssetAssociationUtil.new(module_type, :requester_portal)
    if params[:include_meta]
      asset_list, total_asset_count = util_obj.asset_fields_data(user_assets_options.merge(include_total_count: true), {user_id: User.current.id})
      {
        assets: asset_list,
        meta: {
          labels: util_obj.fields_labels,
          total_count: total_asset_count
        }
      }
    else
      {
        assets: util_obj.asset_fields_data(user_assets_options, {user_id: User.current.id})
      }
    end
  end

  private

  def display_ids_to_exlude
    return nil if params[:display_ids_to_exclude].blank? || !params[:display_ids_to_exclude].is_a?(Array)
    params[:display_ids_to_exclude][0...MAX_IDS_TO_EXCLUDE].map { |display_id| display_id.to_i }
  end

  def user_assets_options
    { page: params[:page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page], per_page: params[:per_page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page], request_uuid: request.uuid, display_ids_to_exclude: display_ids_to_exlude }
  end

  def scoper
    current_user.config_items.active
  end

  def get_asset_field_id(module_type)
    if module_type == :ticket
      'helpdesk_ticket_cmdb_requests_attributes_item_ids'.freeze
    elsif module_type == :change
      'change_cmdb_requests_attributes_item_ids'.freeze
    end
  end

  def attach_any_assets?(module_type)
    if module_type == :ticket
      Helpdesk::TicketField.is_attach_ci_visible?(current_account) and Helpdesk::TicketField.portal_ci_search_enabled?(current_account)
    elsif module_type == :change
      Itil::ChangeField.attach_assets?(current_account.id) and Itil::ChangeField.attach_all?(current_account.id)
    end
  end

  def build_search_query(search_term)
    conditions = " (name:'#{search_term}' OR asset_tag:'#{search_term}')"
    msp_enabled? ? (department_ids = fetch_department_ids) : (return conditions) # Returning conditions when MSP is not enabled
    return nil if department_ids.empty? # MSP enabled but requester has no department assigned to him
    conditions << " AND (department_id:#{department_ids.join(" OR department_id:")} )"
  end

  def fetch_department_ids
    current_user.departments.pluck(:id)
  end

  def get_asset_list(conditions)
    begin
      fq_builder = Freshquery::Builder.new.query do |builder|
        builder[:account_id]    = current_account.id
        builder[:context]       = :filter_asset_api
        builder[:types]         = ['configitem']
        builder[:es_models]     = {'configitem' => { model:'Cmdb::ConfigItem' }}
        builder[:query]         = "\"#{conditions}\"" # FQL expects the query to be surrounded by double quotes
      end
      search_results = fq_builder.response
      search_results.valid? ? search_results.items : 'invalid'.freeze # FQL gives error when special character like single quote is given in the search string.
    rescue => e
      Rails.logger.error "Error while fetching all cis from portal using FQL - #{e.message} - #{e.backtrace.first}"
      NewRelic::Agent.notice_error(e, {custom_params: {description: 'Error while fetching all cis from portal using FQL'}})
    end
  end
end
