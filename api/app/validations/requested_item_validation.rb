# frozen_string_literal: true
class RequestedItemValidation < FilterValidation
  include ApiRequestedItemsHelper
  include BusinessRules::Helper::RequestedItemFieldHelper
  include Ticket::ItamLookupFieldsLoader

  attr_accessor :stage, :remarks, :quantity, :location_id, :from_date, :to_date, :custom_fields, :avail_asset, :attachments
  attr_reader :field_param_name, :item_field_name_error, :custom_field_attachments

  validates :stage, required: true, if: -> { @action.eql?(:update_stage) }
  validates :stage, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: false }, if: -> { update_stage? }
  validate  :stage_value, if: -> { errors[:stage].blank? && update_stage? }
  validates :remarks, required: true, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }, if: -> { errors[:stage].blank? && update_stage? && cancel_stage_request?(stage) }
  validates :quantity, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: false }, if: -> { [:update, :create].include?(@action) }
  validates :from_date, :to_date, required: true, date_time: { allow_nil: false }, if: -> { create_or_update? && @loaned }
  validates :location_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true }, if: -> { create_or_update? && @loaned }
  validates :avail_asset, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: false }, if: -> { @loaned && @action.eql?(:create) }
  validate  :loaner_fields_update, if: -> { errors[:from_date].blank? && errors[:to_date].blank? && @action.eql?(:update) && @loaned }
  validate  :from_and_to_date_value, if: -> { create_or_update? && (@params['from_date'] || @params['to_date']) && @loaned && errors[:from_date].blank? && errors[:to_date].blank? }
  validate  :location_value, if: -> { location_id.present? && errors[:location_id].blank? && @loaned && create_or_update? }
  validate  :custom_fields_value, if: -> { errors[:requested_item_value_attributes].blank? && [:update, :create].include?(@action) }
  validate :avail_asset_value, if: -> { !Account.current.itam_powered_from_device42? && @action.eql?(:create) && avail_asset.present? && errors[:avail_asset].blank? && @loaned }
  validate :custom_fields_validation, if: -> { Account.current.service_catalog_custom_validation? && validate_source_for_custom_validation? }

  def initialize(request_params = {}, allowed_params = [], item = nil, catalog_item = nil, action = nil, allow_string_param = true, support_portal = false, service_request: nil)
    @params = request_params

    @item = item
    @catalog_item = catalog_item
    # Parent SR from controller; used for custom validation gating (onboarding/journey source checks).
    @service_request = service_request
    @loaned = (@item || @catalog_item).loaned?
    @allowed_params = allowed_params
    @action = action
    @support_portal = support_portal
    @requester = User.current
    @field_param_name ||= {}
    @item_field_name_error = {}
    self.skip_hash_params_for_parameters = ['custom_fields']
    super(request_params, item, allow_string_param)
    return unless item

    cf_hash = custom_field_hash(request_params, item)
    fill_custom_fields(request_params, ActionController::Parameters.new(cf_hash)) if cf_hash.present?
  end

  def stage_value
    valid_stage = @loaned ? Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN.value?(stage) : Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN.value?(stage)
    errors.add(:stage, :invalid_stage) unless valid_stage
  end

  def loaner_fields_update
    return if invalid_update_loaner_field_stages.exclude?(@item.stage)
    errors.add(:from_date, :invalid_field) if @params['from_date']
    errors.add(:to_date, :invalid_field) if @params['to_date']
    errors.add(:location_id, :invalid_field) if @params['location_id']
  end

  def from_and_to_date_value
    errors.add(:from_date, :from_date_not_available) and return if @action.eql?(:update) && @item.from_date.blank?
    req_from_date = Time.zone.parse(from_date)
    req_to_date = Time.zone.parse(to_date)
    errors.add(:from_date, :invalid_from_date) if req_from_date < (@item&.from_date || Time.zone.now)
    errors.add(:to_date, :invalid_to_date) if req_to_date <= req_from_date
  end

  def location_value
    location = Account.current.cmdb_locations.select(:id).find(location_id) rescue nil
    errors.add(:location_id, :invalid_location_id) unless location
  end

  def avail_asset_value
    asset = Account.current.config_items.active.loaner.select(:id).find(avail_asset) rescue nil
    errors.add(:avail_asset, :invalid_asset_id) unless asset
  end

  def custom_fields_value
    @item_custom_fields = @support_portal ? @catalog_item.fs_portal_editable_fields : @catalog_item.fetch_fields_api(false)
    validate_custom_fields(@catalog_item.display_id, custom_fields, @item_custom_fields, false, @allowed_params, 0, @support_portal, attachments)
  end

  # Need to check this for handling Business Rules
  def store_error_for_br(error_key, error_value, field)
    item = field.try(:_parent_form)
    return unless item

    @item_field_name_error[item.id.to_s] ||= []
    @item_field_name_error[item.id.to_s].push({
      error_key: error_key,
      error_value: error_value,
      field_name: field.name
    })
  end

  def create_or_update?
    @action.eql?(:create) || @action.eql?(:update)
  end

  def update_stage?
    @action.eql?(:update_stage) || public_update?
  end

  def public_update?
    @action.eql?(:update) && !private_api?
  end

  def custom_field_hash(request_params, item)
    load_requested_item_itam_lookup_fields_values(item)
    fields = @support_portal ? item.portal_item_editable_fields : item.item_fields
    fields.each_with_object({}) do |field, values|
      item.get_v2_param_field_values(field, values)
      field_name = field.api_name
      next unless field.has_section?
      if request_params['custom_fields'].present? && request_params['custom_fields'].key?(field_name) && (request_params['custom_fields'][field_name].nil? || !values[field_name].eql?(request_params['custom_fields'][field_name]))
        field.sec_fields_with_nested_fields(@support_portal).each { |f| request_params['custom_fields'].delete(f.api_name) if request_params['custom_fields'][f.api_name].nil? }
      elsif request_params['custom_fields'].nil? || request_params['custom_fields'][field_name].nil? || values[field_name].eql?(request_params['custom_fields'][field_name])
        # This change is to handle issue mentioned in this ticket https://freshworks.freshrelease.com/ws/FS/tasks/FS-175786
        # It picks only the dependant custom fields which belongs to the present section field,
        # to avoid dependant fields of unselected sections.
        dependant_ids = field.fetch_opted_choice(values[field_name])
        field.sec_fields(@support_portal).each { |f| item.get_v2_param_field_values(f, values) if dependant_ids.include?(f.id) }
      end
    end
  end

  def custom_fields_validation
    return if @catalog_item.nil? || !@params.key?('custom_fields')
    attributes = build_attributes_for_field_validation(@catalog_item, @params['custom_fields'])
    validation_attributes = merge_attributes_from_db(@catalog_item, @item, attributes)
    error_fields = process_custom_validation(@catalog_item, validation_attributes)
    add_custom_validation_errors(error_fields, @catalog_item, support_portal: @support_portal) if error_fields.present?
  end

  def validate_source_for_custom_validation?
    return false if @service_request.blank?
    !(@service_request.onboarding? || @service_request.source == TicketConstants::SOURCE_KEYS_BY_TOKEN[:journey])
  end
end
