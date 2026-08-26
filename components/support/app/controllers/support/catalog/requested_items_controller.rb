# frozen_string_literal: true
class Support::Catalog::RequestedItemsController < SupportController
  include BusinessRules::ExecControllerMethods
  helper Cmdb::LocationsHelper
  include Catalog::ItemMethods
  include CurrencyMethods

  before_action :load_service_request, :load_requested_item, :load_item, only: [:update, :edit]
  before_action :select_currency, only: [:update]
  before_action :process_request_params, only: [:update]
  before_action(only: [:update]) do |c|
    c.validate_business_rules :requester, :edit_form, params, nil, @service_request, false, nil, {render: false, context: :catalog_item}
  end

  def permit_cname
    :catalog_requested_item
  end

  def allowed_permit_action?
    action.eql?(:update)
  end

  def accessible_permit_keys
    [:stage, requested_item_value_attributes: {}]
  end

  def edit
    requester_portal = true
    init_service_request_business_rules(
      :edit_form,
      :requester,
      item_id: @item.id, req_item_id: @requested_item.id
      ) if business_rules_modules_included?
    load_fields(false, true) # load_fileds(location, support)
    render partial: '/catalog/shared/support_requested_item_edit_form', locals: {
      can_edit_requested_item: can_edit_requested_item?, requester_portal: requester_portal}
  end

  def update
    is_item_editable = can_edit_requested_item?
    validate_lookup_field_params(@requested_item.item, params['catalog_requested_item'])
    # initiate business rule instance variables for views
    init_service_request_business_rules(
      :edit_form,
      :requester,
      item_id: @item.id, req_item_id: @requested_item.id
    ) if business_rules_modules_included?
    if is_item_editable
      locals = update_editable_support_requested_item(is_item_editable)
    else
      load_fields(true, true)
      locals = { can_edit: is_item_editable, requested_item: @requested_item, load_edit_form: true}
      locals.merge!(update_error: true, br_error_msg: I18n.t('js_translations.business_rules.error_messages.edit_service_item_disabled')) if @service_request.errors[:business_rules].any?
    end
    render partial: 'catalog/request_items/catalog_fields_show', locals: locals.merge!(fields: @requested_item.item.fs_portal_visible_fields)
  end

  def update_editable_support_requested_item(is_item_editable)
    fetch_loaned_requested_item_details if @requested_item.loaned?
    if @service_request.errors.empty? && @requested_item.update(params[:catalog_requested_item])
      locals = { requested_item: @requested_item}
      init_business_rules_hidden_fields(@service_request.reload, :requester) if business_rules_modules_included?
    else
      load_fields(false, true) # load_fileds(location, support)
      locals = { can_edit: is_item_editable, requested_item: @requested_item, load_edit_form: true, update_error: true}
      locals.merge!(invalid_id_error_message: @service_request.errors[:invalid_id].first) if @service_request.errors.include?(:invalid_id)
      locals.merge!(br_error_msg: @br_err_msg) if @service_request.errors.include?(:business_rules)
    end
    return locals
  end

  private

  def fetch_loaned_requested_item_details
    params[:catalog_requested_item] = valid_fields_hash(params[:catalog_requested_item])
    fetch_loaned_requested_item_from_date_details
    fetch_loaned_requested_item_to_date_details
  end

  def fetch_loaned_requested_item_from_date_details
    params[:catalog_requested_item][:from_date] = Time.zone.parse(params[:catalog_requested_item][:from_date])
  end

  def fetch_loaned_requested_item_to_date_details
    params[:catalog_requested_item][:to_date] = Time.zone.parse(params[:catalog_requested_item][:to_date])
  end

  def load_item
    @item = @requested_item.item
  end

  def process_request_params
    input_attributes = params[:catalog_requested_item].delete(:requested_item_value_attributes) || {}
    requested_item_value_attributes = (@requested_item ? @requested_item.custom_fields_hash(strip_id: false, raw_lookup: true) : Hash.new)
    input_attributes.each do |k, v|
      requested_item_value_attributes[k] = v
    end
    params[:catalog_requested_item][:requested_item_value_attributes] = requested_item_value_attributes
  end
end
