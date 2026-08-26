# frozen_string_literal: true

class Support::V2::Catalog::ItemsController < Support::V2::BaseController
  include Bot::ItemMethods
  include Support::Tickets::BusinessRulesMethods
  include BusinessRules::ExecControllerMethods
  include Freshdesk::IframeHelperMethods
  include Helpdesk::CatalogUtility
  include Ticket::BrCustomValidationExclusionConcern

  PER_PAGE = 30
  before_action :handle_freddy_trace_id, only: [:show]
  before_action { check_feature :service_catalog }
  before_action :item, only: [:service_request, :additional_items]
  before_action :handle_formula_fields, only: [:service_request]
  before_action(only: [:service_request]) do |c|
    c.validate_business_rules(:requester, :new_form, params, nil, new_sr_for_br, false, nil, context: :catalog_item) unless WorkspaceStrategies::Helpers::ServiceCatalog.fetch('skip_sr_business_rules?')
  end
  before_action_for_account :validate_workspace_id, only: [:service_request, :additional_items], mode: :msp
  before_action :check_sr_create_permission, :validate_mandatory_attachment, :validate_mandatory_items, :set_workspace_param, :load_requester, :validate_params,
                :check_item_permission, :validate_mandatory_fields, only: :service_request
  before_action_for_account :validate_contact_and_client, only: [:service_request], mode: :msp

  def index
    render_response(payload: { items: items_json }.merge!(categories_json))
  end

  # GET /support/v2/catalog/items/:id
  def show
    render_response(payload: item.as_blueprint(view: :support, translate: apply_translation?).merge!(locations))
  end

  # GET /support/v2/catalog/items/:id/additional_items
  def additional_items
    render_response(payload: additional_items_json)
  end

  # POST /support/v2/catalog/items/:id/service_request
  def service_request
    if order_placed
      render_response(payload: @service_request.as_blueprint(view: :support_create),
                      status: :created)
    else
      render_response(payload: service_request_errors, status: :unprocessable_entity)
    end
  end

  def business_rules
    render_response(payload: {
      business_rules: item_business_rules,
      user: stringify_values(contact_details),
      items_data: business_rules_items_data
    })
  end

  def validate_mandatory_fields
    return if all_mandatory_fields_present?
    if BaseRedis.sismember?(Redis::RedisKeys::ITEM_MANDATORY_FIELD_VALIDATION_ENABLED, Account.current.id) || BaseRedis.key_exists?(Redis::RedisKeys::ITEM_MANDATORY_FIELD_VALIDATION_ENABLED)
      unprocessable_entity(message: {mandatory: [I18n.t('closure_rules.ticket_errors.mandatory_fields')]})
    else
      Rails.logger.error("uuid: #{Thread.current[:message_uuid]}, error: #{I18n.t('closure_rules.ticket_errors.mandatory_fields')}")
    end
  end

  private

  def validate_workspace_id
    unprocessable_entity(message: { mandatory: [I18n.t('js_translations.workspace.validation.invalid_workspace_id')] }) unless item.accessible_to_client?(current_user.tagged_workspace_id)
  end

  def set_workspace_param
    params[:workspace_id] = current_user.tagged_workspace_id
  end

  def validate_params
    return if item_field_type_validator_valid?
    unprocessable_entity(message: {validation: item_field_type_validator.errors})
  end

  # Same pattern as Ticket::RequestItemsController#exclude_unmandated_fields (custom_validation branch):
  # iterate item_field_name_error and drop matching entries from the validator using br_validation_excludes JWT.
  def exclude_br_custom_validation_errors
    token = params['br_validation_excludes'].presence || params[:br_validation_excludes]
    validator = item_field_type_validator
    validator.item_field_name_error.each do |item_id, errors|
      errors.each do |error|
        next unless custom_validation_error_overridden_by_business_rules?(token, error, item_id)
        remove_custom_validation_error(validator, error)
      end
    end
  end

  # Support validator stores API-style errors as hashes (not ActiveModel::Errors); match by error_key from item_field_name_error.
  def remove_custom_validation_error(validator, error)
    validator.errors.reject! do |e|
      e[:field].to_s == error[:error_key].to_s &&
        e[:code].to_s == 'invalid_value' &&
        e.dig(:meta, :type).to_s == 'inline'
    end
  end

  def sr_attachment_params
    return [] if params.dig(:attachments, @item.display_id.to_s).blank?
    params[:attachments][@item.display_id.to_s].split(',').map(&:to_i)
  end

  def sr_cloud_attachment_params
    return [] if params.dig(:cloud_attachments, @item.display_id.to_s).blank?
    params[:cloud_attachments][@item.display_id.to_s]
  end

  def item_field_type_validator_valid?
    validator = item_field_type_validator
    return true if validator.valid?
    exclude_br_custom_validation_errors
    validator.errors.empty?
  end

  def item_field_type_validator
    @_request_item_validator ||= Support::Catalog::ItemsValidator.new(item: item, params: params)
  end

  def handle_freddy_trace_id
    return unless params[:trace_id]
    ServiceBot::Freddy::Feedback.new(trace_id: params[:trace_id], property: 'browse_service_catalog_clicked', params: params).call
  end

  def check_feature(feature_name)
    super(feature_name) unless feature_name.eql?(:support_v2) && freshdesk_iframe?
  end

  def all_mandatory_fields_present?
    Catalog::MandatoryItemFieldValidator.new(params: params, item: @item).call
  end

  # START: Filters that renders or redirects
  def check_sr_create_permission
    return unless dropped_emails.present?
    unprocessable_entity(message: {requester: [I18n.t('catalog.service_request.valid_requester_err', emails: h(dropped_emails.to_sentence))]})
  end

  def check_item_permission
    return unless item_access_denied?(@item) || unaccessible_child_item_present?
    forbidden(message: {requester: I18n.t('catalog.service_request.item_access_denied_error')})
  end

  def validate_mandatory_attachment
    return if item.attachment_param_valid?(params: params)
    unprocessable_entity(message: { attachments: I18n.t('project.attachment_save_failed')})
  end

  def validate_mandatory_items
    unprocessable_entity(message: {base: [I18n.t('catalog.service_request.mandatory_additional_item')]}) unless mandatory_items_selected?
  end
  # END: Filters that renders or redirects

  # JSONS
  def additional_items_json
    params[:applicable_to_workspace_id] = current_user.tagged_workspace_id
    Catalog::Item.preload_full_translations(items: additional_items_scoper, user_language: I18n.locale) if apply_translation?
    additional_items_scoper.as_blueprint(view: :support_additional_items,
                                         root: :additional_items,
                                         translate: apply_translation?,
                                         meta: page_meta(additional_items_scoper))
  end

  def locations
    { locations: load_locations }
  end

  def items_json
    Catalog::ItemBlueprint.render_as_json(
      items,
      view: :support_index,
      meta: page_meta(items),
      root: :catalog_items,
      translate: apply_translation?
    ).merge(popular_items_json)
  end

  def page_meta(items)
    meta = super
    meta[:category_name] = category.translated_name if should_show_category_hierarchy? && params[:category_id]
    meta
  end

  def popular_items_json
    return {} if params[:popular].eql?('false')
    force_visibility_for_admin = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('force_visibility_for_admin_in_support?')
    Catalog::Item.frequently_requested(workspace_id: construct_applicable_to_workspace_id(current_user.tagged_workspace_id), force_visibility_for_admin: force_visibility_for_admin)
      .from_portal_workspaces
      .as_blueprint(view: :support_index, root: :popular, translate: apply_translation?)
  end

  def categories_json
    return {} if params[:exclude].eql?('category')
    categories.as_blueprint(blueprint_options)
  end
  # JSONS

  def scoper
    scope = params[:category_id] ? category : current_account
    force_visibility_for_admin = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('force_visibility_for_admin_in_support?')
    items_scope = scope.catalog_items.active.visible.visible_to_user(current_user, nil, force_visibility_for_admin)
    items_scope = items_scope.accessible_to_client(construct_applicable_to_workspace_id(current_user.tagged_workspace_id))
    items_scope = items_scope.from_portal_workspaces
    items_scope
  end

  def item
    @item ||= scoper.find_by!(display_id: params[:id])
  end

  def handle_formula_fields
    params[:requested_item_values].values.each do |value|
      catalog_item = @item.id.eql?(value[:item_id].to_i) ? @item : current_account.catalog_items.from_portal_workspaces.find_by(id: value[:item_id].to_i)
      value[:item] = catalog_item
      # Support UI may omit requested_item_value_attributes when there are no non-formula fields; agent always sends {}.
      # Nil would make FieldHandler#call rescue NoMethodError and skip merging formula results into params.
      value[:requested_item_value_attributes] ||= {}
      # Combine date/time params before formula computation (empty {} is a no-op; nil was skipped before only because nil.keys would raise).
      combine_date_time_params_for_formula(value[:requested_item_value_attributes])
      adapter = FormService::Formula::Adapters::CatalogItemAdapter.new(catalog_item)
      handler = FormService::Formula::FieldHandler.call(adapter: adapter, attributes: value[:requested_item_value_attributes])
      if handler&.retry_formula_sync_after_commit?
        value[:retry_formula_sync_after_commit] = true
        value[:formula_sync_retry_after_seconds] = handler.retry_after_seconds
      end
    end
  end

  def items
    @items ||= begin
      if params[:search_term].present?
        args = { only_published: true, visibility_filter: true }.tap do |arg|
          arg[:applicable_to_workspace_id] = construct_applicable_to_workspace_id(current_user.tagged_workspace_id) if WorkspaceStrategies::Helpers::AccountSignup.fetch('msp_account?')
        end
        if Account.current.multiple_portals_itsm_enabled? && !Portal.current_or_main.all_workspaces_mapped?
          workspace_ids = Portal.current_or_main.workspace_display_ids
          args[:workspace_id] = workspace_ids.presence || [-1]
        end
        selected_category = category if params[:category_id].present?
        Catalog::Item.search_item(Account.current, selected_category, params[:search_term], args, params[:page], per_page, true)
      else
        scoper.order(:name).includes(:icon).paginate(page_params)
      end
    end
    Catalog::MultiLingual::ItemTranslation.load_translations_excluding_fields(items: @items, user_language: I18n.locale) if apply_translation?
    @items
  end

  def category
    @_category ||= if should_show_category_hierarchy?
      category_passed_in_param.find(params[:category_id])
    else
      categories.find(params[:category_id])
    end
  end

  def categories
    if should_show_category_hierarchy? && !is_native_mobile?
      flatten_categories? ? all_categories_flat : categories_info[:categories]
    else
      @_categories ||= begin
        categories = global_categories(current_user)
        categories = categories.client_applicable(construct_applicable_to_workspace_id(current_user.tagged_workspace_id))
        categories = categories.from_portal_workspaces
        categories
      end
    end
  end

  def categories_info
    @_categories_info ||= global_categories_hierarchy_info(false, construct_applicable_to_workspace_id(current_user.tagged_workspace_id), apply_portal_ws_scope: true)
  end

  def flatten_categories?
    params[:flatten_categories].to_s.to_bool
  end

  def parent_ids_from_flat_categories
    all_categories_flat.each_with_object(Set.new) do |cat, ids|
      next if cat.ancestry.blank?
      cat.ancestry.split('/').each { |id| ids << id.to_i }
    end.to_a
  end

  def all_categories_flat
    @_all_categories_flat ||= begin
      categories = global_categories(current_user)
      categories = categories.client_applicable(construct_applicable_to_workspace_id(current_user.tagged_workspace_id))
      categories = categories.from_portal_workspaces
      categories
    end
  end

  def category_passed_in_param
    @_selected_category ||= categories_info[:selected_category]
  end

  def render_business_rule_error
    payload = {error: {business_rules: @br_object.errors[:business_rules]}}
    render_response(payload: payload, status: :unprocessable_entity)
  end

  def item_business_rules
    return [] unless business_rules_items.present?
    rules = business_rules_json(:service_request, params[:form_type], business_rules_items.map(&:id))
    # During Flag cleanup, we have to verify business rules execution of requested item edit scenario.
    transform_field_names = current_account.esm_jnys_br_for_sr_items? ? params[:transform_field_names].eql?('true') : params[:form_type].eql?('edit_form')
    rules = handle_custom_fields_name(rules, :service_request) if transform_field_names # for edit form, need the names of the fields in api format, handling this with flag transform_field_names
    rules
  end

  def business_rules_items_data
    business_rules_items.each_with_object({costs: {}, delivery_times: {}, display_ids: {}}) do |item, items_data|
      items_data[:costs][item.id.to_s] = item.cost.to_s
      items_data[:delivery_times][item.id.to_s] = item.delivery_time.to_s
      items_data[:display_ids][item.id.to_s] = item.display_id.to_s
    end
  end

  def business_rules_items
    return @_business_rules_items if defined? @_business_rules_items
    br_item = current_account.catalog_items.from_portal_workspaces.find_by(id: params[:item_id])
    return (@_business_rules_items = []) unless br_item
    return (@_business_rules_items = [br_item].concat(br_item.additional_items)) if br_item.package? && !params[:form_type].eql?('edit_form')
    @_business_rules_items = [br_item]
  end

  def service_request_errors
    requested_item_errors.present? ? { error: { req_items: @service_request.errors.full_messages.join(',') } } : { error: @service_request.errors.as_json }
  end

  def apply_translation?
    MultiLingual::TranslationService.should_translate? && !is_native_mobile?
  end

  def blueprint_options
    { view: :support, root: :categories }.tap do |options|
      if apply_translation?
        options[:translate] = true
        options[:translation_contexts] = Catalog::Category.preload_category_translations(categories)
      end
      if Account.current.should_show_hierarchy?
        options[:parent_ids] = flatten_categories? ? parent_ids_from_flat_categories : categories_info[:parent_ids]
      end
    end
  end

  def validate_contact_and_client
    contact_delegator = Support::Delegator::TicketContactDelegator.new(requester_email: @requester.email, requested_for_email: params[:requested_for], ticket_type: :service_request)
    render_response(payload: { error: contact_delegator.errors }, status: :unprocessable_entity) and nil unless contact_delegator.valid?
  end

  def construct_applicable_to_workspace_id(workspace_id)
    [workspace_id.to_i, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
  end
end
