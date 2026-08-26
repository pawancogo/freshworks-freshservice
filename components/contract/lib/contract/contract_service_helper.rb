# frozen_string_literal: true
module Contract::ContractServiceHelper
  # rubocop:disable Metrics/AbcSize
  def build_renewal_line_items(line_items, item = nil)
    renewal_items = []
    line_item_ids_given = []
    line_items.each do |line_item|
      line_item_ids_given << line_item[:id] if line_item[:id]
      renewal_items << build_renewal_item(line_item)
    end
    renewal_items << build_default_renewal_item if renewal_items.empty?
    renewal_items.first[:allocation_type] = Contract::ContractConstants::ALLOCATION_TYPE.key(:limit_users)
    if item
      existing_line_item_ids = item.current_data.renewal_items.map(&:id)
      @item.errors.add(:item_cost_details, :invalid_line_item_ids) if (line_item_ids_given - existing_line_item_ids).present?
      ids_to_be_marked_for_destuction = existing_line_item_ids - line_item_ids_given
      item.current_data.renewal_items.where('id in (?)', ids_to_be_marked_for_destuction).destroy_all if ids_to_be_marked_for_destuction.present?
    end
    renewal_items
  end

  def build_renewal_item(line_item)
    renewal_line_item = {}
    renewal_line_item[:id] = line_item[:id] if line_item[:id]
    renewal_line_item[:name] = line_item[:item_name]&.strip
    renewal_line_item[:item_count] = build_item_count(line_item[:count])
    renewal_line_item[:comments] = line_item[:comments]&.strip
    renewal_line_item[:cost] = line_item[:cost] || 0
    renewal_line_item[:pricing_model] = Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[(line_item.try(:[], :pricing_model)&.to_sym) || Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN.key(1)]
    renewal_line_item
  end

  def build_item_count(count)
    (count == -1) ? nil : (count || 1) # nil represents unlimited count for the line item
  end

  def build_default_renewal_item
    line_item = {}
    line_item[:name] = ''
    line_item[:item_count] = 1
    line_item[:comments] = ''
    line_item[:cost] = 0
    line_item[:pricing_model] = Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit]
    line_item[:allocation_type] = Contract::ContractConstants::ALLOCATION_TYPE.key(:limit_installs)
    line_item
  end

  def set_associated_assets(associated_asset_ids, current_account, item, nullify_assets = false)
    item.contract_items.destroy_all and return if nullify_assets
    return unless associated_asset_ids.present?
    associated_assets_db_ids = current_account.config_items.where('display_id in (?)', associated_asset_ids).select('id').map(&:id)
    if item && item.contract_items.present?
      existing_asset_ids = item.contract_items.pluck(:item_id)
      assets_to_add = associated_assets_db_ids - existing_asset_ids
      assets_to_delete = existing_asset_ids - associated_assets_db_ids
      item.contract_items.where('item_id in (?)', assets_to_delete).destroy_all if assets_to_delete.present?
      contract_items_attributes = {item_ids: assets_to_add.join(',')}
    else
      contract_items_attributes = {item_ids: associated_assets_db_ids.join(',')}
    end
    contract_items_attributes
  end

  def custom_checkbox_fields(cntr_type_custom_fields)
    cntr_type_custom_fields.select { |cf| cf.field_type == :custom_checkbox }
  end

  def prepare_array_fields(params, array_fields = [])
    array_fields.each do |array_field|
      if params.key?(array_field)
        array_value = Array.wrap params[array_field]
        params[array_field] = array_value.uniq.reject(&:blank?)
      end
    end
  end

  def clean_params(params)
    ParamsHelper.clean_params(params_to_be_deleted, params)
  end

  def params_to_be_deleted
    Contract::ContractConstants::PARAMS_TO_BE_DELETED
  end

  def validate_line_items(params, allow_string_param = false)
    validator = Contract::ContractRenewalItemValidation.new(params, nil, allow_string_param)
    line_items = params[:item_cost_details]
    line_items.each do |line_item|
      validator.set_instance_variables(line_item)
      valid = validator.valid?
      validator.remove_validated_attributes(line_item.keys)
      return { validator: validator, valid: false } unless valid
    end
    { validator: validator, valid: true }
  end

  def sanitize_params(params, cntr_type_custom_fields)
    prepare_array_fields(params, Contract::ContractConstants::ARRAY_FIELDS)
    params[:attachments] = params[:attachments].map { |att| { resource: att } } if params[:attachments]
    params[:to_emails].map!(&:downcase) if params[:to_emails].present?
    sanitize_custom_fields(params, cntr_type_custom_fields)
  end

  def sanitize_custom_fields(params, cntr_type_custom_fields)
    ParamsHelper.assign_checkbox_value(
      params[:custom_fields],
      custom_checkbox_fields(cntr_type_custom_fields).map(&:name)
    ) if params[:custom_fields].present?
    ParamsHelper.assign_and_clean_params({custom_fields: :custom_field}, params)
  end

  def delegator_validation(params, cntr_type_custom_fields, associated_asset_ids, current_user, item = nil)
    custom_fields = params[:current_data_attributes].try(:[], :custom_field)
    delegator_params = {contract_type: params[:contract_type], vendor_id: params[:vendor_id], software_id: params[:application_id], approver_id: params[:current_data_attributes].try(:[], :approver_id), visible_to_id: params[:group_id], associated_asset_ids: associated_asset_ids, custom_fields: custom_fields, cntr_type_custom_fields: cntr_type_custom_fields, workspace_id: params[:workspace_id]}
    delegator = Contract::ContractDelegator.new(delegator_params, current_user, item, channel_api?)
    { validator: delegator, valid: delegator.valid? }
  end

  def assign_protected(item, params)
    if @attachments
      item.attachments.destroy_all if item.attachments
      build_normal_attachments(item, @attachments)
      item.attachments = item.attachments
    end
    item.to_emails = params[:to_emails] if params[:to_emails].present?
  end

  def build_response(success_status, item, error_options_present)
    Contract::ContractResponse.new(success_status, item, error_options_present)
  end
end
