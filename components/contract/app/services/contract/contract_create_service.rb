# frozen_string_literal: true
class Contract::ContractCreateService < ApplicationService
  # sample payload document link needs to be added here.

  include CloudFilesHelper
  include Contract::ContractServiceHelper

  attr_accessor :validator, :delegator, :allow_string_param, :skip_validation, :line_items, :associated_asset_ids, :cntr_type_custom_fields, :software_type, :contract_payload

  def initialize(contract_payload, allow_string_param = false, skip_validation = false)
    self.contract_payload = contract_payload.to_h.with_indifferent_access
    self.cntr_type_custom_fields = current_account.cmdb_contract_types.find_by(contract_type_id: contract_payload[:contract_type])&.custom_fields
    self.allow_string_param = allow_string_param
    self.skip_validation = skip_validation
  end

  def call
    return build_response(false, OpenStruct.new({ errors: { base: 'Invalid Account or User' }}), false) unless current_account && current_user
    create_contract
  end

  # rubocop:disable Metrics/AbcSize
  def create_contract
    unless skip_validation
      return build_response(false, validator, true) unless validate_base_fields
      validator_response = validate_line_items(contract_payload, allow_string_param)
      return build_response(false, validator_response[:validator], true) unless validator_response[:valid]
    end
    self.line_items = contract_payload[:item_cost_details]
    self.associated_asset_ids = contract_payload[:associated_asset_ids]
    sanitize_params(contract_payload, cntr_type_custom_fields)
    clean_params(contract_payload)

    begin
      ActiveRecord::Base.transaction do
        build_contract
        unless skip_validation
          delegator_response = delegator_validation(contract_payload, cntr_type_custom_fields, associated_asset_ids, current_user)
          return build_response(false, delegator_response[:validator], true) unless delegator_response[:valid]
        end
        build_response(true, @item, false) if @item.save!
      end
    rescue
      build_response(false, @item, false)
    end
  end

  private

  def validate_base_fields
    self.validator = Contract::ContractValidation.create(contract_payload, :create, @item, current_account, allow_string_param, channel_api?)
    validator.valid?
  end

  def build_contract
    # building base fields
    self.software_type = (contract_payload[:contract_type].to_i == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software])
    contract_payload[:application_id] = contract_payload[:software_id] if contract_payload[:software_id]
    set_billing_cycle
    set_license_type
    build_current_data
    # building associated assets
    if (assets = set_associated_assets(associated_asset_ids, current_account, @item))
      contract_payload[:contract_items_attributes] = assets
    end
    @attachments = contract_payload.delete(:attachments)
    @item = current_account.cmdb_contracts.new(contract_payload)
    assign_current_account
    assign_protected(@item, contract_payload)
  end

  def assign_current_account
    @item.account = current_account
  end

  def set_billing_cycle
    contract_payload[:billing_cycle] = contract_payload[:billing_cycle] ? Contract::ContractConstants::BILLING_CYCLE_ID_TO_VALUE.key(contract_payload[:billing_cycle].to_sym) : Contract::ContractConstants::BILLING_CYCLE_ID_TO_VALUE.key(:one_time) # Default billing cycle is :one_time during create
  end

  def set_license_type
    contract_payload[:license_type] = contract_payload[:license_type] ? Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[contract_payload[:license_type].to_sym] : Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:volume] # Default license_type is :volume during create
  end

  def build_current_data
    contract_payload[:current_data_attributes] = contract_payload.slice!(*Contract::ContractConstants::BASE_FIELDS)
    contract_payload[:current_data_attributes][:cntr_type] = contract_payload[:contract_type]
    contract_payload[:current_data_attributes][:renewal_items_attributes] = build_renewal_line_items(line_items) if software_type
    contract_payload[:current_data_attributes] = ActionController::Parameters.new(contract_payload[:current_data_attributes]).permit!
  end
end
