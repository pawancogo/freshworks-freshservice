# frozen_string_literal: true
class Ticket::RequestItemsController < Ticket::ApplicationController

  include Bot::ItemMethods
  include Catalog::ItemApiMethods
  include BusinessRules::ExecControllerMethods
  include Support::Catalog::Items::Access
  include Helpdesk::Utils::LocaleMethods
  include Ticket::RequestItemsConstants
  include Ticket::AssetAvailabilityConcern
  include Ticket::BrCustomValidationExclusionConcern
  include BusinessRules::ModelHelper
  include ArchivalConcern
  include Helpdesk::CatalogUtility
  include GettingStarted::AccountOnboardingConcern
  include CloudFilesHelper

  around_replica_for(actions: %i[index show categories applicable_workspaces])

  before_action :validate_mutual_exclusivity, :validate_parent_ticket, :validate_child_ticket, :verify_item_permission, :load_catalog_object, :check_add_requester, :load_requester, :validate_params, :sanitize_params, :validate_parent_business_rules, only: [:create]

  before_action(only: [:create]) do |c|
    c.validate_business_rules(:agent, :new_form, create_sr_params_for_br, nil, new_sr_for_br, false, nil, context: :catalog_item, api_version: :v2) unless WorkspaceStrategies::Helpers::ServiceCatalog.fetch('skip_sr_business_rules?')
  end
  before_action :handle_validation_errors, only: [:create]

  before_action :set_locale, only: [:index, :show, :additional_items, :categories]
  before_action :verify_agent_visbility, only: [:show, :create]
  before_action :validate_filter_params, only: [:index, :categories, :additional_items]
  before_action :load_category, :load_objects, only: [:index]
  skip_before_action :load_object, only: [:children, :applicable_workspaces]
  before_action :load_object_for_applicable_workspaces, only: [:applicable_workspaces]
  before_action :load_categories, only: [:categories]
  after_action :save_onboarding_progress, only: [:create], if: -> { @item.workspace_id != Workspace::PRIMARY_WORKSPACE_DISPLAY_ID && can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service

  ##
  # In this class we have used @item for service catalog item instead of
  # requested item as per api guidelines due dependency over order_placed method of Bot::Methods
  # @service_request is being used here for requested_item

  # In options[:translate] not included flag check, to support label in choices  even if the flag is not enabled
  def show
    options = { view: :private_api_show, root: :service_item }
    options[:translate] = true if !is_native_mobile?
    render_view(Catalog::ItemBlueprint, @item, 200, options)
  end

  def index
    preload_item_translations
    render_items
  end

  def categories
    options = { root: :service_categories}
    options[:view] = (translations_supported? && !is_native_mobile?) ? :private_api : :public_api
    options[:category_translation_contexts] = Catalog::Category.preload_category_translations(@categories) if options[:view].eql?(:private_api)
    category_hierarchy_enabled = params[:category_hierarchy].to_s.to_bool
    options[:parent_ids] = @categories_with_hierarchy[:parent_ids] if Account.current.should_show_hierarchy? && category_hierarchy_enabled
    options[:category_hierarchy] = category_hierarchy_enabled
    render_view(Catalog::CategoryBlueprint, @categories, 200, options)
  end

  def children
    page = params[:page] || 1
    per_page = 30
    child_item_info = ServiceObjects::Catalog::FetchCategoryChildrenService.call(
      category_id: params[:id],
      scoper: ::Account.current.catalog_categories_v2,
      page: page,
      per_page: per_page,
      is_non_admin_portal: true,
      is_native_mobile: is_native_mobile?,
      applicable_to_workspace_id: construct_applicable_to_workspace_id(params[:applicable_to_workspace_id], true)
     )
    render_data(child_item_info)
  end

  def additional_items
    items = additional_items_scoper
    preload_additional_tem_translations(items)
    render_items(items, additional_items: true)
  end

  def applicable_workspaces
    # Get workspaces associated with the service item using database scope for efficiency
    workspaces_scope = get_item_applicable_workspaces_scope

    # Apply search filter if provided
    workspaces_scope = apply_search_filter_to_scope(workspaces_scope) if params[:search].present?

    # Apply pagination using standard pagy_countless pattern
    pagy_obj, paginated_workspaces = pagy_countless(workspaces_scope, page: page, items: per_page)

    # Render response in the required format
    render_applicable_workspaces_response(paginated_workspaces, pagy_obj)
  end

  def create
    if ticket_created?
      render_service_request_json
    else
      err_message = @service_request.errors.full_messages
      err_message << @association.errors.full_messages if (parent_ticket || @child_ticket) && @association.errors.present?
      err_message = err_message.flatten.join(',')
      render_errors({:service_request => err_message})
    end
  end

  def verify_item_permission
    return render_request_error :access_denied, 403 unless child_ticket_creation_permission?
    super
  end

  def child_ticket_creation_permission?
    return true unless params[cname][:parent_ticket_id] || params[cname][:child_ticket_id]

    return User.current.privilege?(:edit_ticket_properties, @parent_ticket) if params[cname][:parent_ticket_id]

    return true unless current_account.itsm_parent_association?

    User.current.privilege?(:edit_ticket_properties, @child_ticket)
  end

  private

  def build_object
    # code here
  end

  def load_object(items = scoper)
    @item = items.find_by(display_id: params[:id])
    log_and_render_404 unless @item
  end

  def load_object_for_applicable_workspaces
    @item = current_account.catalog_items.find_by(display_id: params[:id])
    log_and_render_404 unless @item
  end

  def set_locale
    return if !translations_supported? || (preview? && !params[:lang])
    return super unless params[:lang]
    I18n.locale = Language.by_code(params[:lang]).present? ? params[:lang] : I18n.default_locale # in preview we recieve perffered language in params
  end

  def preload_additional_tem_translations(items = @items)
    return unless translations_supported?
    Catalog::Item.preload_full_translations(items: items, user_language: I18n.locale)
  end

  def preload_item_translations(items = @items)
    return unless translations_supported?
    Catalog::MultiLingual::ItemTranslation.load_translations_excluding_fields(items: items, user_language: I18n.locale)
  end

  def scoper
    return active_items if preview?
    return active_items.visible.loaner if loaner_items?
    active_items.visible
  end

  def active_items
    current_account.catalog_items.active
  end

  def validate_url_params
    params.permit(*ApiConstants::DEFAULT_PARAMS, *ALLOWED_SHOW_FIELDS)
  end

  def preview?
    params[:view].eql?(PREVIEW)
  end

  def loaner_items?
    action.eql?(:availability)
  end

  def validate_filter_params
    params.permit(*ApiConstants::DEFAULT_PARAMS, *ApiConstants::PAGINATE_FIELDS, *permitted_params)
    @item_filter = Ticket::RequestItemFilterValidation.create(params)
    render_errors(@item_filter.errors, @item_filter.error_options) unless @item_filter.valid?
  end

  def permitted_params
    case params[:action].to_sym
    when :index
      WorkspaceStrategies::Helpers::ServiceCatalog.fetch('permitted_index_params')
    when :categories
      WorkspaceStrategies::Helpers::ServiceCatalog.fetch('permitted_categories_params')
    when :additional_items
      WorkspaceStrategies::Helpers::ServiceCatalog.fetch('permitted_additional_items_params')
    end
  end

  def load_category
    return unless @item_filter.category_id
    @category = current_account.catalog_categories.find_by(id: params[:category_id])
    render_errors({category_id: "Invalid category"}) unless @category
  end

  def verify_agent_visbility
    access_denied if item_not_visible?(@item) && (params[:action].eql?('create') || !requested_item_accessible?)
  end

  def requested_item_accessible?
    return false if params[:requested_item_id].blank?
    requested_item = current_account.requested_catalog_items.find(params[:requested_item_id])
    @item.id.eql?(requested_item.item_id) && requested_item.service_request.accessible_in_helpdesk?(current_user)
  end

  def load_objects
    @items = Catalog::Item.frequently_requested(workspace_id: construct_applicable_to_workspace_id(params[:applicable_to_workspace_id], true)).distinct and return if @item_filter.frequently_requested?
    @items = Catalog::Item.search_item(current_account, @category, params[:search_term], build_scope, page, per_page, true)
  end

  def build_scope
    # Scope can be accepted from params if required in future. Currently for add item/new service request we are not showing drafts and apply agent visibility.
    scope = { only_published: true, visibility_filter: true }
    if @item_filter.restrict_loaner_and_bundle?
      scope[:item_type] = Catalog::ItemConstants::NON_LOANER_TYPES
      scope[:non_bundle] = true
    end
    scope[:non_create_child] = true if @item_filter.restrict_create_child?
    scope[:non_bundle] = true if @item_filter.restrict_bundle?
    scope[:workspace_id] = params[:workspace_id] if params[:workspace_id].present?
    if params[:applicable_to_workspace_id].present?
      scope[:applicable_to_workspace_id] = construct_applicable_to_workspace_id(params[:applicable_to_workspace_id], true)
    elsif Account.current.msp_account_with_client_acl?
      scope[:applicable_to_workspace_id] = construct_applicable_to_workspace_id(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, true)
    end
    scope
  end

  def translations_supported?
    private_api?
  end

  def additional_items_scoper
    if params[:applicable_to_workspace_id].present?
      params[:applicable_to_workspace_id] = construct_applicable_to_workspace_id(params[:applicable_to_workspace_id], true)
    elsif Account.current.msp_account_with_client_acl?
      params[:applicable_to_workspace_id] = construct_applicable_to_workspace_id(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, true)
    end
    @item_filter.search_term.present? ? super.search_by_name(params[:search_term]) : super
  end

  def load_categories
    if Account.current.should_show_hierarchy? && !is_native_mobile? && params[:category_hierarchy].to_s.to_bool
      applicable_to_workspace_id = @item_filter.applicable_to_workspace_id_present? ? @item_filter.applicable_to_workspace_id : (Account.current.msp_account_with_client_acl? ? Workspace::GLOBAL_WORKSPACE_DISPLAY_ID : nil)
      @categories_with_hierarchy = global_categories_hierarchy_info(@item_filter.include_draft?, construct_applicable_to_workspace_id(applicable_to_workspace_id, true))
      @categories = @categories_with_hierarchy[:categories].distinct
    else
      @categories = global_categories(current_user, @item_filter.include_draft?)
      if @item_filter.applicable_to_workspace_id_present?
        @categories = @categories.client_applicable(construct_applicable_to_workspace_id(@item_filter.applicable_to_workspace_id, true)).distinct
      elsif Account.current.msp_account_with_client_acl?
        @categories = @categories.client_applicable(construct_applicable_to_workspace_id(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, true)).distinct
      end
    end
    @categories = @categories.send(categories_scope) if categories_scope
    user_workspace_ids = Workspace.fetch_accessible_workspace_ids
    @categories = @categories.where(workspace_id: user_workspace_ids) if user_workspace_ids.present? && WorkspaceStrategies::Helpers::ServiceCatalog.fetch('access_to_workspace?')
  end

  def categories_scope
    if @item_filter.restrict_loaner_and_bundle?
      :restrict_loaner_and_bundle
    elsif @item_filter.restrict_create_child?
      :restrict_create_child
    elsif @item_filter.restrict_bundle?
      :restrict_bundle
    end
  end

  def page_params
    { page: page, per_page: per_page }
  end

  def feature_name
    FeatureConstants::SERVICE_CATALOG
  end

  def ticket_created?
    if current_account.itsm_parent_association?
      if params[cname][:parent_ticket_id]
        order_placed && associate_parent
      elsif params[cname][:child_ticket_id]
        order_placed && associate_child
      else
        order_placed
      end
    else
      # Old flow: only parent_ticket_id (associate parent) or plain order_placed
      params[cname][:parent_ticket_id] ? (order_placed && associate_parent) : order_placed
    end
  end

  def associate_parent
    @association = parent_ticket.minor_tickets_association.build(minor_ticket_id: @service_request.id)
    @association.save
  end

  def associate_child
    @association = @child_ticket.association(:major_tickets_association).build(major_ticket_id: @service_request.id)
    @association.save
  end

  def load_catalog_object
    return render_errors({:service_item_id => :invalid_value}) unless params[:item_id]
    load_item
  end

  def check_add_requester
    render_errors({ email: :missing_field }) and return unless params.key?(:email)
    return unless private_api? && current_account.agent_cannot_add_requester?
    return unless check_user_presence(:email)
    check_user_presence(:requested_for) if params.key?(:requested_for)
  end

  def check_user_presence(param_key)
    parsed_email = parse_email_text(params[param_key])
    user = UserEmail.user_for_email(parsed_email[:email])
    render_errors({ param_key => :invalid_value }) unless user
    user
  end

  def load_requester
    @requester ||= User.get_user_with_email(params[:email], false, params[:workspace_id]) || current_user
  end

  def load_item
    @item ||= current_account.catalog_items.accessible_to_client(params[:workspace_id]).active.visible.find_by(display_id: params[:item_id])
    log_and_render_404 unless @item
  end

  def validate_mutual_exclusivity
    return unless current_account.itsm_parent_association?
    return unless params[cname][:parent_ticket_id].present? && params[cname][:child_ticket_id].present?
    render_errors({ service_request: 'Cannot provide both parent_ticket_id and child_ticket_id' })
  end

  def validate_parent_ticket
    ticket_id = params[cname][:parent_ticket_id]
    return unless ticket_id
    parent_ticket || fetch_archived_entity(ticket_id) || render_request_error(:invalid_id, :not_found, id: ticket_id)
  end

=begin
  TODO: we should refactor this method only to return parent_ticket instead of validating for permission
    or other workflow conditions. The validate_parent_ticket method should be calling two methods to
    load parent_ticket and validate it instead of a single parent_ticket method to do both =end
=end
  def parent_ticket
    @parent_ticket ||= current_account.tickets.visible.find_by(display_id: params[cname][:parent_ticket_id])
    @parent_ticket = nil if @parent_ticket&.service_request? && (@parent_ticket.closed? || @parent_ticket.resolved?)

    @parent_ticket = nil if @parent_ticket.present? && !current_user.has_ticket_permission?(@parent_ticket)

    @parent_ticket
  end

  def validate_child_ticket
    return unless current_account.itsm_parent_association?
    ticket_id = params[cname][:child_ticket_id]
    return unless ticket_id
    child_ticket
    @child_ticket = fetch_archived_entity(ticket_id) if @child_ticket.blank?
    return render_request_error(:invalid_child_ticket, 404, id: ticket_id) unless @child_ticket
    return render_request_error(:ticket_already_has_parent, 400) if @child_ticket.minor_ticket?
    return render_request_error(:ticket_is_already_parent, 400) if @child_ticket.major_ticket?
    return if private_api?
    return unless @child_ticket.service_request? && @child_ticket.approval_requested_or_approved?

    render_request_error(:approval_pending_cannot_associate_parent, 400)
  end

  def child_ticket
    return nil unless params[cname][:child_ticket_id]
    @child_ticket ||= current_account.tickets.visible.find_by(display_id: params[cname][:child_ticket_id])
    @child_ticket = nil if @child_ticket&.service_request? && (@child_ticket.closed? || @child_ticket.resolved?)
    @child_ticket = nil if @child_ticket.present? && !current_user.has_ticket_permission?(@child_ticket)

    @child_ticket
  end

  def validate_parent_business_rules
    return unless @parent_ticket && current_account.business_rules_enabled? && current_account.br_system_action_enabled?
    render_errors(@parent_ticket.errors) if br_action_resticted?(@parent_ticket, ADD_CHILD_TICKET)
  end

  def validate_params
    begin
      valid_request_item?
      @child_items = request_item_validator.child_items
      @field_param_name = request_item_validator.field_param_name
    rescue NameError => e
      ## fields with special characters are passed in params
      # causing error in initializing RequestItemsValidation class object
      render_errors({e.name[1..-1].to_sym => :invalid_field})
    end
  end

  def sanitize_params
    params['br_validation_excludes'] = params[cname].delete('br_validation_excludes')
    params[:id] = @item.id
    params[:requested_item_values] = {}
    params[:requested_for] ||= params[:email]
    params[:requested_item_values][@item.display_id.to_s] = permit_hash(build_requested_item_obj(@item, params, @field_param_name[@item.display_id]))
    @child_items.each do |child_item|
      child_params = params[:child_items].detect { |child_param| child_param[:service_item_id].to_i == child_item.display_id }
      params[:requested_item_values][child_item.display_id.to_s] = permit_hash(build_requested_item_obj(child_item, child_params, @field_param_name[child_item.display_id]))
    end
  end

  private

  def render_items(items = @items, additional_items: false)
    options = {
      view: additional_items ? :private_additional_items : :private_api_index,
      root: :service_items,
      translate: !is_native_mobile?
    }

    options[:meta] = if additional_items
      total_entries = items.except(:limit, :offset).calculate(:count, :id)
      {
        total_items: total_entries,
        current_page: page,
        total_pages: (total_entries.to_f / per_page).ceil
      }
    elsif !@item_filter.frequently_requested?
      meta = ListMetaBuilder.new(items)
      meta = meta.as_json.merge(category_name: @category.translated_name) if Account.current.itsm_category_hierarchy? && @category
      meta
    end
    render_view(Catalog::ItemBlueprint, items, 200, options)
  end

  def build_requested_item_obj(item, params, field_param_name)
    params ||= {}
    obj = Hash.new
    obj[:requested_item_value_attributes] = Hash.new
    params["custom_fields"] ||= {}

    # Get custom_field_attachments metadata from validator
    # Contains: { field_name, allowed_file_types, value, is_uploaded_file }
    custom_field_attachments = request_item_validator&.custom_field_attachments || {}

    params["custom_fields"].each do |k, v|
      field_key = field_param_name[k]
      sanitized_key = "#{k}_#{Account.current.id}"
      attachment_info = custom_field_attachments[sanitized_key]

      # Public API: Convert uploaded files to IDs first
      # Then both APIs pass IDs to the model uniformly
      # Create attachments from uploaded files and get their IDs
      v = build_custom_field_attachments(v) if attachment_info&.dig(:is_uploaded_file)

      # Private API: Pass attachment IDs as-is to model
      obj[:requested_item_value_attributes][field_key] = v
    end
    ParamsHelper.convert_values_to_ids(item, obj[:requested_item_value_attributes])

    # Compute formula field values and merge into attributes
    adapter = FormService::Formula::Adapters::CatalogItemAdapter.new(item)
    handler = FormService::Formula::FieldHandler.call(adapter: adapter, attributes: obj[:requested_item_value_attributes])
    if handler&.retry_formula_sync_after_commit?
      obj[:retry_formula_sync_after_commit] = true
      obj[:formula_sync_retry_after_seconds] = handler.retry_after_seconds
    end

    obj[:item] = item
    obj[:quantity] = item.is_quantity_visible? && params[:quantity] ? params[:quantity] : 1
    obj[:selected] = true
    loaner_obj_attributes(obj, params) if item.loaned?
    obj
  end

  def loaner_obj_attributes(obj, params)
    obj[:location_id] = params[:location_id] if params[:location_id]
    obj[:from_date] = Time.zone.parse(params[:from_date]) if params[:from_date]
    obj[:to_date] = Time.zone.parse(params[:to_date]) if params[:to_date]
    obj[:avail_asset] = params[:avail_asset] if params[:avail_asset] # avail_asset will refer to available device when itam_powered_from_device42 flag is enabled
  end

  def attachment_from_params
    @_attachment_params ||= RequestedItem::AttachmentRequestParams.new(params: params, portal_type: :agent)
  end

  def attachment_ids?
    private_api?
  end

  def render_service_request_json
    view = private_api? ? :related_tickets_view : :service_request_view
    render_view(::Ticket::TicketBlueprint, @service_request, 200, {view: view, root: :service_request})
  end

  def load_archive_supported_actions
    []
  end

  def create_sr_params_for_br
    return params unless Account.current.itsm_sr_item_attachment?
    params.merge(attachments: attachment_from_params.attachments, cloud_attachments: attachment_from_params.cloud_attachments)
  end

  def handle_validation_errors
    return if valid_request_item?
    exclude_unmandated_fields
    exclude_unmandated_items if @item.package?
    render_custom_errors(request_item_validator, true) if request_item_validator.errors.any?
  end

  # exclude_unmandated_fields removes the mandatory field error messages for the fields that are unmandated by business rules
  def exclude_unmandated_fields
    field_exclusions = service_request_field_unmandate_list
    field_exclusions = br_exclusion_list(field_exclusions, true)
    return if field_exclusions.blank?
    request_item_validator.item_field_name_error.each do |item_id, errors|
      errors.each do |error|
        request_item_validator.errors.delete(error[:error_key], :custom_validation) if custom_validation_error_overridden_by_business_rules?(params['br_validation_excludes'], error, item_id)
        next unless missing_field_error_overriden_by_business_rules?(field_exclusions, error, item_id)
        request_item_validator.errors.delete(error[:error_key])
      end
    end
  end

  def missing_field_error_overriden_by_business_rules?(field_exclusions, error, item_id)
    error[:error_value].to_sym.eql?(:missing_field) &&
      field_exclusions.key?(item_id) &&
      field_exclusions[item_id].include?(error[:field_name])
  end

  # exclude_unmandated_items removes the mandatory additional item error message if all the mandated additional
  # items are unmandated by business rules.
  def exclude_unmandated_items
    br_unmandate_item_list = service_request_item_unmandate_list.concat(@_br_excluded_items || br_exclusion_list({}, false)).map(&:to_i)
    return if br_unmandate_item_list.blank? || (missing_mandated_item_ids - br_unmandate_item_list).present?
    request_item_validator.errors.delete(:child_items)
  end

  def missing_mandated_item_ids
    current_account.catalog_items.where(display_id: request_item_validator.missing_mand_item_disp_ids).ids
  end

  def br_exclusion_list(field_exclusions, fields = true)
		@_br_excluded_fields, @_br_excluded_items = merge_sr_br_exc_from_form(params['br_validation_excludes'], field_exclusions)
    Rails.logger.info("BR validation exclusions #{@_br_excluded_fields} #{@_br_excluded_items}")
		fields ? @_br_excluded_fields : @_br_excluded_items
	end

  def request_item_validator
    @_validator ||= Catalog::RequestItemsValidation.new(params[cname], @item, @requester, false, parent_ticket)
  end

  def valid_request_item?
    return @_is_valid if defined? @_is_valid
    @_is_valid = request_item_validator.valid?
  end

  def valid_content_type?
    return true if super
    allowed_content_types = Catalog::ApiItemConstants::ALLOWED_CONTENT_TYPE_FOR_ACTION[action_name.to_sym]
    allowed_content_types.include?(request.content_mime_type.ref)
  end

  # Helper methods for the applicable_workspaces endpoint
  def get_item_applicable_workspaces_scope
    # Use the efficient mapped_clients scope that handles JOINs and pagination properly and filter active workspaces
    # when active is passed in the params and if it is true it will filter the workspaces to only include active workspaces
    # when active is not passed or passed as false it will not filter the workspaces and return all workspaces
    workspaces = if params[:all_workspaces].present? && params[:all_workspaces].to_s.to_bool
      Account.current.workspaces_from_cache.visible.active_workspaces
    else
      if params[:active].present? && params[:active].to_s.to_bool
        @item.mapped_clients.active_workspaces
      else
        @item.mapped_clients
      end
    end

    # when msp_client_acl is enabled, filter the workspaces to only include the workspaces that the user has access to
    workspaces = workspaces.where(display_id: WorkspaceStrategies::Helpers::User.fetch('permissible_workspace_ids', User.current)) if Account.current.msp_account_with_client_acl?
    workspaces
  end

  def apply_search_filter_to_scope(workspaces_scope)
    # Filter workspaces by name using database query for efficiency
    # utf8_unicode_ci collation makes this inherently case-insensitive
    search_term = params[:search].strip
    workspaces_scope.where("name LIKE ?", "%#{search_term}%")
  end

  def render_applicable_workspaces_response(paginated_workspaces, pagy_obj)
    # Use standard blueprint rendering pattern with pagy-based pagination metadata
    options = {
      view: :service_item_applicable_workspaces,
      root: :applicable_workspace_ids,
      meta: {
        offset: pagy_obj.offset,
        has_next: pagy_obj.next.present?
      }
    }
    render_view(WorkspaceBlueprint, paginated_workspaces, 200, options)
  end

  def self.wrap_params
    Catalog::ApiItemConstants::WRAP_PARAMS
  end

  wrap_parameters(*wrap_params)
end
