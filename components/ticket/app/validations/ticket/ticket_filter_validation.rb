# frozen_string_literal: true
class Ticket::TicketFilterValidation < FilterValidation
  include FilterHelper
  attr_accessor :filter, :requester_id, :email, :updated_since, :type, :asset_type,
                :order_by, :order_type, :conditions, :requester, :status, :cf, :include, :include_array, :cmdb_requests_attributes, :action, :item_ids, :item_id, :query, :asset_id, :cmdb_req_id, :cmdb_req, :requested_for_id, :requested_for_email, :workspace_id, :created_by, :fallback

  validates :requester_id, :requested_for_id, :created_by, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validate :verify_requester, if: -> { errors[:requester_id].blank? && (requester_id || email) }
  validates :email, :requested_for_email, data_type: { rules: String }
  validates :fallback, data_type: {rules: String}, custom_inclusion: { in: ["db"]}
  validate :validate_filter
  validates :type, custom_inclusion: { in: proc { |x| x.ticket_field_types } }
  validates :updated_since, date_time: true
  validates :order_by, custom_inclusion: { in: proc { |x| x.sort_field_options } }
  validates :order_type, custom_inclusion: { in: ::Ticket::ApiTicketConstants::ORDER_TYPE }
  validates :status, array: { custom_inclusion: { in: proc { |x| x.account_statuses }, ignore_string: :allow_string_param, detect_type: true } }
  validate :verify_cf_data_type, if: -> { cf.present? }
  validates :include, data_type: { rules: String }
  validate :validate_include, if: -> { errors[:include].blank? && include }
  validate :search_query, if: -> { @query }
  validate :verify_requested_for, if: -> { errors[:requested_for_id].blank? && (requested_for_id || requested_for_email) }
  validates :asset_type, required: false, custom_inclusion: { in: Cmdb::AssetAssociationConstants::ASSOCIATION_TYPE }

  validates :item_ids, data_type: { rules: Array , allow_nil: false}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { %i(associate_assets associate_impacted_services).include?(action) }
  validates :item_id, required: true, data_type: { rules: Integer, allow_nil: false }, if: -> { action.eql?(:replace_asset) }
  validates :cmdb_req_id, required: true, data_type: { rules: Integer, greater_than: 0, allow_nil: false }, if: -> { action.eql?(:detach_asset) }

  validate :validate_item_ids, if: -> { errors[:item_ids].blank? && errors[:item_id].blank? && ::Ticket::ApiTicketConstants::UPDATE_ASSET_ROUTES.include?(action) }
  validate :validate_detach_asset_params, if: -> { errors[:cmdb_req_id].blank? && action.eql?(:detach_asset) }
  validate :validate_workspace_id, if: -> { Workspace.multi_workspace_mode? && workspace_id }
  validate :verify_created_by, if: -> { errors[:created_by].blank? && created_by }
  validate :validate_fallback, if: -> { fallback && errors[:fallback].blank? }

  def initialize(request_params, item = nil, allow_string_param = true)
    @email = request_params.delete('email') if request_params.key?('email') # deleting email and replacing it with requester_id
    @requested_for_email = request_params.delete('requested_for_email') if request_params.key?('requested_for_email')
    if @email
      @requester = requester_by_email(@email)
      request_params['requester_id'] = @requester.try(:id) if @requester
    end
    if @requested_for_email
      @requested_for = requester_by_email(@requested_for_email)
      request_params['requested_for_id'] = @requested_for.id if @requested_for
    end
    @created_by_id = request_params.delete('created_by') if request_params.key?('created_by') # de
    request_params['ticket_type'] = request_params['type'] if request_params.key?('type')
    @conditions = (request_params.keys & ::Ticket::ApiTicketConstants::INDEX_FILTER_FIELDS)
    filter_name = fetch_filter(request_params)
    @conditions = @conditions - ['filter'] + [filter_name].compact
    @query = request_params['query']
    super(request_params, item, allow_string_param)
    @status = status.to_s.split(',') if request_params.key?('status')
    @ticket = item if item
    @single_quote = {}
  end

  def validate_fallback
    errors.add(:fallback, :"Advanced query hash is not allowed/filter should be a default filter") unless (filter.nil? || ::Ticket::TicketsFilter.default_and_featured_views.any? { |f| f[:id].eql?(filter) }) && @advanced_query_hash.blank? && ['created_at', nil].include?(@order_by)
  end

  def verify_requester
    # This validation will not query again if @email is set
    requester = @email ? @requester : Account.current.all_users.where(id: @requester_id).first
    errors.add(find_attribute, :"can't be blank") unless requester
  end

  def verify_created_by
    created_by_user = Account.current.all_users.where(id: @created_by_id).first
    errors.add(find_attribute, :"can't be blank") unless created_by_user
  end

  def verify_cf_data_type
    cf.collect do |x|
      if instance_values.key?(x) && !instance_values[x].is_a?(String)
        errors.add(x, :data_type_mismatch, data_type: 'String')
      end
    end
  end

  def find_attribute
    @email ? :email : :requester_id
  end

  # if there are any filters(such as requester_id or company_id) at all in query params, fetch filter query value. else return default filter.
  def fetch_filter(request_params)
    @conditions.present? ? request_params[:filter] : 'default'
  end

  def account_statuses
    @statuses = Helpdesk::TicketStatus.status_objects_from_cache(Account.current).map(&:status_id)
  end

  def sort_field_options
    # ticket object is not present hence added global ws context here.
    context = Workspace.multi_workspace_mode? ? (Account.current.workspaces_from_cache_by_display_ids[workspace_id.to_i] || Account.current.global_workspace_from_cache) : Workspace.primary_workspace
    ::Ticket::TicketsFilter.fetch_sort_options(context)
  end

  def validate_include
    valid_includes = private_api? ? ::Ticket::ApiTicketConstants::SIDE_LOADING_PRIVATE_API : ::Ticket::ApiTicketConstants::SIDE_LOADING
    @include_array = include.split(',').map!(&:strip)
    invalid_includes = (@include_array - valid_includes) if @include_array.present?
    return unless invalid_includes.present?
    errors.add(:include, :not_included, list: valid_includes.join(', '))
  end

  def search_query
    encode_single_quote
    resp = Freshquery::Runner.instance.validate_and_transform_es_query_new_arch('ticket', @query.to_json)
    return @query = decode_fql_query_param_string(resp.terms, true) if resp.valid?
    er_msgs = resp.errors.messages
    er_msgs.each { |field_name, msgs| errors.add(field_name, message: msgs.join(',')) unless msgs.empty? }
  end

  def validate_item_ids
    asset_display_ids = item_ids ? item_ids.take(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]) : [item_id]
    permissible_cis = allowed_assets(asset_display_ids)
    invalid_cis = get_invalid_ci_ids(asset_display_ids, permissible_cis)
    existing_ci_ids = get_existing_ci_ids
    valid_ci_ids = permissible_ci_ids(permissible_cis) - existing_ci_ids
    errors.add(:item_ids, :invalid_item_ids) and return unless invalid_cis.blank? && valid_ci_ids.present?
    return if action.eql?(:associate_impacted_services) && impacted_services_limit_exceeded?(valid_ci_ids.length + existing_ci_ids.length)
    self.item_ids = @ticket.loaner_service_request? ? valid_ci_ids.first : valid_ci_ids
  end

  def get_invalid_ci_ids(ci_ids_from_params, permissible_cis)
    permissible_ci_ids_arr = Account.current.itam_powered_from_device42? ? permissible_cis.map { |ci| ci['device_id'] } : permissible_cis.map(&:display_id)
    ci_ids_from_params.reject { |ci_id| permissible_ci_ids_arr.include?(ci_id) }
  end

  def get_existing_ci_ids
    action.eql?(:associate_impacted_services) ? @ticket.cmdb_impacted_services.map(&:item_id) : @ticket.cmdb_requests.map(&:item_id)
  end

  def permissible_ci_ids(permissible_cis)
    if Account.current.itam_powered_from_device42?
      permissible_cis&.first.present? ? [permissible_cis.first['device_id']] : []
    else
      permissible_cis.map(&:id)
    end
  end

  def impacted_services_limit_exceeded?(count)
    return false if count <= Ticket::ApiTicketConstants::TICKET_IMPACTED_SERVICES_LIMIT
    errors.add(:item_ids, :impacted_services_limit_exceeded, code: :impacted_services_limit_exceeded)
    true
  end

  def validate_detach_asset_params
    cmdb_req = @ticket.loaner_service_request? ? @ticket.requested_catalog_items.first.cmdb_requests.find_by(id: cmdb_req_id) : Cmdb::AssetAssociationConstants::SERVICE_REQ_TYPE_IDENTIFIER.eql?(asset_type) ? @ticket.cmdb_impacted_services.find_by(id: cmdb_req_id) : @ticket.cmdb_requests.find_by(id: cmdb_req_id)
    errors.add(:item_id, :invalid_item_id) and return if cmdb_req.blank?
    self.cmdb_req = cmdb_req
  end

  def ticket_field_types
    ticket_types_esm_essential
  end

  def ticket_types_esm_essential
    Account.current.esm_cloud_type? ? ::TicketConstants::ESSENTIAL_TICKET_TYPES : ::Ticket::ApiTicketConstants::ESM_TICKET_TYPES
  end

  private

  def allowed_assets(asset_display_ids)
    if action.eql?(:associate_assets)
      Account.current.config_items.permissible(User.current).active.where(display_id: asset_display_ids).select(:id, :display_id)
    elsif action.eql?(:associate_impacted_services)
      Account.current.config_items.services.permissible(User.current).active.where(display_id: asset_display_ids).select(:id, :display_id)
    else
      # only replace_asset comes here for now
      fetch_loaner_ci(asset_display_ids)
    end
  end

  def fetch_loaner_ci(asset_display_ids)
    Account.current.itam_powered_from_device42? ? allowed_ci(asset_display_ids) : Account.current.config_items.permissible(User.current).active.loaner.where(display_id: asset_display_ids).select(:id, :display_id)
  end

  def allowed_ci(asset_display_ids)
    ci = Itam::Services::Cmdb::ConfigItemsReader.new.list({devices: asset_display_ids})
    return ci[:devices] unless ci.empty? || ci['errors'].present? || (ci[:devices]&.first&.dig('usage_type')&.downcase != Catalog::ItemConstants::ITEM_TYPE_BY_KEY[2].to_s)
    Rails.logger.info("Error while validating D42 CI for account #{@current_account.id}| ci_id #{avail_asset} | D42 response: #{ci} | error: #{ci['errors']}") if ci['errors'].present?
    []
  end

  def validate_filter
    return unless filter
    if Current.private_api?
      return if ::Ticket::TicketsFilter.default_and_featured_views.any? { |f| f[:id].eql?(filter) }
      return if ::Ticket::TicketsFilter.default_dashboard_hidden_views.any? { |f| f[:id].eql?(filter) }
      return if Account.current.ticket_filters.my_ticket_filters(User.current).any? { |f| f.id == filter.to_i }
      errors.add(:filter, :invalid_filter)
    else
      return if ::Ticket::ApiTicketConstants::FILTER.include?(filter)
      errors.add(:filter, :not_included, list: 'new_and_my_open,watching,spam,deleted,archived')
    end
  end

  def requester_by_email(email)
    Account.current.user_emails.user_for_email(email)
  end

  def verify_requested_for
    requested_for_user, error_key_param = if @requested_for_email
                                            [@requested_for, :requested_for_email]
                                          else
                                            [Account.current.all_users.find_by(id: @requested_for_id), :requested_for_id]
                                          end
    errors.add(error_key_param, :"can't be blank") unless requested_for_user
  end

  def validate_workspace_id
    valid_workspace_id = Account.current.workspaces_from_cache_by_display_ids.key?(workspace_id.to_i)
    errors.add(:workspace_id, :invalid_workspace) unless valid_workspace_id
  end
end
