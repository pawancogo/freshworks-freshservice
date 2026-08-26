# frozen_string_literal: true
class Contract::ContractDelegator < BaseDelegator
  attr_accessor :custom_field, :cntr_type_custom_fields, :contract_type,
                :vendor_id, :software_id, :approver_id, :visible_to_id, :associated_asset_ids, :workspace_id, :channel_api

  validate :validate_contract_type, if: -> { contract_type }
  validate :validate_vendor_id, if: -> { vendor_id }
  validate :validate_software_id, if: -> { software_id }
  validate :validate_approver_id, if: -> { approver_id }
  validate :validate_visible_to_id, if: -> { visible_to_id }
  validate :validate_associated_asset_ids, if: -> { associated_asset_ids.present? }
  validate :check_privilege_to_associate_ci, if: -> { associated_asset_ids.present? && !channel_api }
  validate :check_workspace_privilege, if: -> { workspace_id.present? }

  validates :custom_field , custom_field: { custom_field: {
    validatable_custom_fields: proc { |x| x.custom_dropdown_fields },
    drop_down_choices: proc { |x| x.custom_dropdown_field_choices },
    required_attribute: proc { |x| x.get_required_attribute }
  }}, if: -> { cntr_type_custom_fields.present? }

  VALIDATABLE_FIELDS = %W(contract_type vendor_id software_id approver_id visible_to_id associated_asset_ids).freeze

  def initialize(delegator_params, current_user, item = nil, channel_api = false)
    @current_account = Account.current
    @current_user = current_user
    self.channel_api = channel_api

    initialize_delegator_params(delegator_params)

    super(item)
  end

  def validate_contract_type
    invalid_contract_type(contract_type) unless @current_account.contract_type_by_id(contract_type.to_i)
  end

  def validate_vendor_id
    invalid_vendor_id(vendor_id) unless @current_account.itil_vendors.exists?(id: vendor_id)
  end

  def validate_software_id
    invalid_software_id(software_id) unless @current_account.cmdb_applications.exists?(id: software_id)
  end

  def validate_approver_id
    approver = @current_account.agents_from_cache.detect { |agent| agent.user_id == approver_id.to_i }
    invalid_approver_id(approver_id) unless approver
  end

  def validate_visible_to_id
    group = @current_account.groups.exists?(id: visible_to_id)
    invalid_visible_to_id(visible_to_id) unless group
  end

  def validate_associated_asset_ids
    asset_ids_present = @current_account.config_items.active.permissible(@current_user).where('display_id in (?)', associated_asset_ids).select('display_id').map(&:display_id)
    invalid_asset_ids = associated_asset_ids - asset_ids_present
    return unless invalid_asset_ids.length > 0
    invalid_associated_asset_ids(invalid_asset_ids)
  end

  def check_privilege_to_associate_ci
    errors.add(:associated_asset_ids, :required_view_ci) unless @current_user.privilege?(:view_ci)
  end

  def check_workspace_privilege
    errors.add(:access_denied, :access_denied) if !@current_user.privilege?(:manage_contracts, nil, options: {workspace_id: workspace_id})
  end

  def custom_dropdown_fields
    cntr_type_custom_fields.select { |cf| cf.field_type == :custom_dropdown }
  end

  def custom_dropdown_field_choices
    custom_dropdown_fields.map { |x| [ x.name, get_choices_name(x.choices) ] }.to_h
  end

  def get_choices_name(choice_list)
    choice_list.each_with_object([]) { |choice, arr| arr << choice[:value] }
  end

  def get_required_attribute
    return if channel_api
    :required
  end

  private

  def initialize_delegator_params(params)
    attributes = [
      :contract_type, :vendor_id, :software_id, :approver_id,
      :visible_to_id, :associated_asset_ids,
      :cntr_type_custom_fields, :workspace_id
    ]

    attributes.each do |attr|
      value = params[attr]
      send("#{attr}=", value) if value
    end

    self.custom_field = params[:custom_fields]
    check_params_set(params[:custom_fields]) if ParamsHelper.hash_like?(params[:custom_fields])
  end

  VALIDATABLE_FIELDS.each do |field|
    define_method "invalid_#{field}" do |invalid_value|
      errors.add(field, "invalid_#{field}", :"invalid_#{field}" => invalid_value)
    end
  end
end
