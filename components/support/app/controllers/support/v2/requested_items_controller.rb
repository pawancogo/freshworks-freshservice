# frozen_string_literal: true

class Support::V2::RequestedItemsController < Support::V2::BaseController
  include Ticket::TicketConcern
  include Catalog::ItemApiMethods
  include ApiRequestedItemsHelper
  include BusinessRules::ExecControllerMethods
  include BusinessRules::ModelHelper
  include Support::Catalog::Items::PlaceOrder
  include Support::Catalog::Items::Access
  include Ticket::BrCustomValidationExclusionConcern

  before_action :load_requested_item, :load_item, :service_request, only: [:edit, :update]
  before_action :sanitize_params, only: [:update]
  before_action :sr_approvals?, :editable?, only: [:edit, :update]
  before_action :valid_date_time_hash, :validate_params, :process_request_params, :process_update_params, only: [:update], if: -> { custom_fields_present? }
  before_action(only: [:update]) do |c|
    c.validate_business_rules :requester, :edit_form, br_update_params, nil, @service_request, false, nil, {render: false, context: :catalog_item} unless WorkspaceStrategies::Helpers::ServiceCatalog.fetch('skip_sr_business_rules?')
  end

  def permit_cname
    cname
  end

  def allowed_permit_action?
    action.eql?(:update)
  end

  def accessible_permit_keys
    [:quantity, { requested_item_value_attributes: {} }, custom_fields: {}]
  end

  def edit
    render_response(payload: {
        requested_item: @requested_item.blueprint.render_as_hash(@requested_item, view: :support_edit_info),
        catalog_item: @item.blueprint.render_as_hash(@item, view: :support_v2, translate: MultiLingual::TranslationService.should_translate?)
    })
  end

  def update
    if @service_request.errors.empty? && @requested_item.update(params[cname].presence || {})
      handle_requested_item_attachments(@requested_item)
      render_response(payload: @requested_item.blueprint.render_as_hash(@requested_item, view: :private_api_show, ticket_id: params[:ticket_id], translate: MultiLingual::TranslationService.should_translate?))
    else
      render_errors(@service_request.errors)
    end
  end

  private

  def cname
    @cname ||= controller_name.singularize
  end

  def load_requested_item
    @requested_item = current_account.requested_catalog_items.from_portal_workspaces.find_by(id: params[:id])
    log_and_render_404 unless @requested_item
  end

  def load_item
    @item ||= @requested_item.item
    log_and_render_404 unless @item
  end

  def service_request
    @service_request = @requested_item.service_request
    log_and_render_404 unless @service_request
  end

  def editable?
    return access_denied if @service_request.spam? || @service_request.is_closed_or_deleted? || @service_request.resolved? || @item.deleted?
  end

  def sr_approvals?
    return access_denied if @service_request.approval_requested_or_approved? && !br_action_configured?(:ticket, EDIT_SERVICE_ITEM, @service_request.workspace_id, false)
  end

  def sanitize_params
    return unless custom_fields_present?
    multiselect_fields = fetch_multi_select_dropdown_fields(@item)
    dependent_fields = fetch_dependent_fields(@item)
    params[cname][:custom_fields].each do |k, value|
      params[cname][:custom_fields][k] = nil if value.blank?
      fetch_multiselect_values(value, k, multiselect_fields[k]) if multiselect_fields.key?(k) && value.present?
    end
    fetch_nested_fields_values(dependent_fields)
  end

  def fetch_multiselect_values(value, key, multiselect_field_choices)
    new_values = []
    value.split(',').each { |v| new_values.append(multiselect_field_choices[v]) }
    params[cname][:custom_fields][key] = new_values.join(',')
  end

  def fetch_nested_fields_values(dependent_fields)
    dependent_fields.each do |key, values|
      if params[cname][:custom_fields].key?(key)
        values.each do |value|
          params[cname][:custom_fields][value] = nil if !params[cname][:custom_fields].key?(value)
        end
      end
    end
  end

  def valid_date_time_hash
    params_hash(params[cname])[:custom_fields].keys.grep(/(_date$)/).each_with_object(params[cname][:custom_fields]) do |datefield, result|
      key = datefield.match(/(.+)_date$/)[1]
      result[key] = parse_date_time_format(result.delete(datefield), result.delete("#{key}_time"))
    end
  end

  def validate_params
    valid_params = allowed_params
    input_params = params[cname].clone
    input_params.delete(:custom_fields)
    (input_params || {}).permit(valid_params)
    requested_item_validator = RequestedItemValidation.new(params[cname].merge(attachments: sr_attachment_params), valid_params, @requested_item, @item, @action, true, true, service_request: @service_request)
    @is_valid = requested_item_validator.valid?
    exclude_br_custom_validation_errors(requested_item_validator)
    if requested_item_validator.errors.any?
      return render_validation_errors(requested_item_validator.errors, requested_item_validator.error_options) if only_custom_validation_errors?(requested_item_validator.errors)
      render_response(payload: { error: requested_item_validator.error_options, error_messages: requested_item_validator.errors.messages }, status: :unprocessable_entity)
    end
    @field_param_name = requested_item_validator.field_param_name[@item.display_id]
  end

  # Removes the custom validation errors of the BR hidden and disabled fields.
  #
  # br_validation_excludes (JWT) contains hash of hidden, disabled and optional field api names of the particular item.
  # Sample field_exclusions: { "1000194513" => ["custom_text", "custom_number"] }
  # Sample validator.errors: #<ActiveModel::Errors [#<ActiveModel::Error attribute="custom_text", type=:custom_validation, options={...}>]>
  #
  # After decoding, the token yields arrays of field API names to exclude. This path is only used for
  # requested-item update, where a single line item is edited—bundle/child items are not present—so we remove
  # custom_validation errors by attribute (field API name) without item_field_name_error mapping.
  def exclude_br_custom_validation_errors(validator)
    token = params[BR_TOKEN_PARAM]
    field_exclusions = field_exclusions_for_custom_validation(
      token,
      Ticket::BrCustomValidationExclusionConcern::VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT
    )
    return if field_exclusions.blank?

    item_id = @item.id.to_s
    field_exclusions[item_id]&.each do |field_api_name|
      next if field_api_name.blank?
      validator.errors.delete(field_api_name.to_s, :custom_validation)
    end
  end

  # sample errors: #<ActiveModel::Errors [#<ActiveModel::Error attribute=custom_text, type=custom_validation, options={message: "Error message for field 1"}>]>
  def only_custom_validation_errors?(errors)
    return false if errors.empty?
    errors.details.values.flatten.all? { |d| d[:error] == :custom_validation }
  end

  def render_validation_errors(errors, error_options)
    @errors = ErrorHelper.format_error(errors, error_options)
    errors_response = ErrorHelper.build_error_response(@errors)
    render_response(
      payload: { description: ErrorConstants::ERROR_MESSAGES[:validation_failure], errors: errors_response },
      status: :unprocessable_entity
    )
  end

  def process_update_params
    params[cname][:quantity] = @requested_item.quantity unless @item.is_quantity_visible?
    return unless @requested_item.loaned?
    fetch_loaned_requested_item_from_date_details
    fetch_loaned_requested_item_to_date_details
  end

  def fetch_loaned_requested_item_from_date_details
    params[cname][:from_date] = Time.zone.parse(params[cname][:from_date]) if params[cname][:from_date]
  end

  def fetch_loaned_requested_item_to_date_details
    params[cname][:to_date] = Time.zone.parse(params[cname][:to_date]) if params[cname][:to_date]
  end

  def create_update_params(req_params = [])
    req_params << ApiRequestedItemsHelper::ALLOWED_UPDATE_LOANED_ITEM_PARAMS if @is_item_loaned
    req_params << 'quantity' if @item.is_quantity_visible?
    req_params << CUSTOM_FIELDS_PARAM
    req_params << BR_TOKEN_PARAM
    req_params.flatten
  end

  def allowed_params
    return unless @action.eql?(:update)
    @is_item_loaned = @requested_item.loaned?
    @catalog_item = @item
    create_update_params
  end

  def process_request_params
    input_attributes = params[cname].delete(:custom_fields) || {}
    requested_item_value_attributes = (@requested_item ? @requested_item.custom_fields_hash(strip_id: false, raw_lookup: true) : Hash.new)
    input_attributes.each do |k, v|
      requested_item_value_attributes[@field_param_name[k]] = v
    end
    ParamsHelper.convert_values_to_ids(@item, requested_item_value_attributes)

    # Compute formula field values and merge into attributes
    adapter = FormService::Formula::Adapters::CatalogItemAdapter.new(@item)
    handler = FormService::Formula::FieldHandler.call(adapter: adapter, attributes: requested_item_value_attributes)
    if handler&.retry_formula_sync_after_commit?
      params[cname][:retry_formula_sync_after_commit] = true
      params[cname][:formula_sync_retry_after_seconds] = handler.retry_after_seconds
    end

    params[cname][:requested_item_value_attributes] = permit_hash(requested_item_value_attributes)
    validate_lookup_field_params(@item, params[cname])
  end

  def custom_fields_present?
    params.dig(cname, :custom_fields).present?
  end

  # business rule execution expects params[:requested_item] to be present
  # so to aviod those access we are returing empty hash in case of no custom fields
  def br_update_params
    return params if params[cname].present?
    params.merge(cname => {})
  end

  def sr_attachment_params
    return [] if params.dig(:attachments, @item.display_id.to_s).blank?
    params[:attachments][@item.display_id.to_s].split(',').map(&:to_i)
  end
end
