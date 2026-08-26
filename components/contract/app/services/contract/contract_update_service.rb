# frozen_string_literal: true
class Contract::ContractUpdateService < ApplicationService
  # sample payload document link needs to be added here.

  include CloudFilesHelper
  include Contract::ContractServiceHelper

  attr_accessor :validator, :delegator, :allow_string_param, :skip_validation, :line_items, :line_items_present, :associated_asset_ids, :cntr_type_custom_fields, :software_type, :nullify_assets, :contract_payload, :action

  def initialize(contract_payload, item, allow_string_param = false, skip_validation = false, **options)
    self.contract_payload = contract_payload.to_h.with_indifferent_access
    @item = item
    self.action = options[:action] || :update
    self.cntr_type_custom_fields = current_account.cmdb_contract_types.find_by(contract_type_id: contract_payload[:contract_type])&.custom_fields || item.type.custom_fields
    self.allow_string_param = allow_string_param
    self.skip_validation = skip_validation
  end

  def call
    return build_response(false, OpenStruct.new({ errors: { base: 'Invalid Account or User' }}), false) unless current_account && current_user
    update_contract
  end

  private

  # rubocop:disable Metrics/AbcSize
  # rubocop:disable Metrics/PerceivedComplexity
  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/MethodLength
  def update_contract
    unless skip_validation
      return build_response(false, validator, true) unless validate_base_fields
      validator_response = validate_line_items(contract_payload, allow_string_param)
      return build_response(false, validator_response[:validator], true) unless validator_response[:valid]
    end

    self.line_items_present = contract_payload.key? :item_cost_details
    self.line_items = contract_payload[:item_cost_details]
    unless (self.nullify_assets = contract_payload[:nullify_assets])
      self.associated_asset_ids = contract_payload[:associated_asset_ids]
    end

    sanitize_params(contract_payload, cntr_type_custom_fields)
    clean_params(contract_payload)

    begin
      ActiveRecord::Base.transaction do
        build_contract
        unless skip_validation
          delegator_response = delegator_validation(contract_payload, cntr_type_custom_fields, associated_asset_ids, current_user)
          return build_response(false, delegator_response[:validator], true) unless delegator_response[:valid]
        end
        @item.reload
        @item.assign_attributes(contract_payload)
        @item.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft]

        return build_response(false, @item, false) unless validate_non_updatable_fields
        if @item.save!
          build_response(true, @item, false)
        else
          error_obj = @item.errors.present? ? @item : @item.current_data
          build_response(false, error_obj, false)
        end
      end
    rescue
      error_obj = @item.errors.present? ? @item : @item.current_data
      build_response(false, error_obj, false)
    end
  end

  def validate_base_fields
    self.validator = Contract::ContractValidation.create(contract_payload, action, @item, current_account, allow_string_param, channel_api?)
    validator.valid?
  end

  def build_contract
    # building base fields
    self.software_type = @item ? @item.software_contract? : (contract_payload[:contract_type].to_i == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software])
    contract_payload[:application_id] = contract_payload[:software_id] if contract_payload[:software_id]
    set_billing_cycle
    set_license_type
    build_current_data
    build_response(false, @item, false) if @item.errors
    # building associated assets
    if (assets = set_associated_assets(associated_asset_ids, current_account, @item, nullify_assets))
      contract_payload[:contract_items_attributes] = assets
    end
    assign_protected(@item, contract_payload)
  end

  def set_billing_cycle
    contract_payload[:billing_cycle] = Contract::ContractConstants::BILLING_CYCLE_ID_TO_VALUE.key(contract_payload[:billing_cycle].to_sym) if contract_payload[:billing_cycle]
  end

  def set_license_type
    contract_payload[:license_type] = Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[contract_payload[:license_type].to_sym] if contract_payload[:license_type]
  end

  def build_current_data
    contract_payload[:current_data_attributes] = contract_payload.slice!(*Contract::ContractConstants::BASE_FIELDS)
    contract_payload[:current_data_attributes][:cntr_type] = contract_payload[:contract_type] if contract_payload[:contract_type]
    contract_payload[:current_data_attributes][:renewal_items_attributes] = build_renewal_line_items(line_items, @item) if software_type && line_items_present
    contract_payload[:current_data_attributes][:id] = @item.current_data.id
    contract_payload[:current_data_attributes] = ActionController::Parameters.new(contract_payload[:current_data_attributes]).permit!
  end

  def validate_non_updatable_fields
    @item.errors.add(:contract_type, :cannot_update_type) if @item.changes.key?(:contract_type)
    @item.errors.add(:license_type, :cannot_update_license_type) if (@item.contract_type_was == Cmdb::Contract::TYPE_KEYS_BY_TOKEN[:software]) && @item.changes.key?(:license_type)
    @item.errors.add(:software_id, :cannot_change_software) if (@item.contract_type_was == Cmdb::Contract::TYPE_KEYS_BY_TOKEN[:software]) && @item.application_users.present? && @item.changes.key?(:software_id)
    @item.errors.empty? ? true : false
  end
end
