# frozen_string_literal: true

class Software::ApplicationUserFilterValidation < FilterValidation

  attr_accessor :user_id, :user_email, :contract_id, :allocated_date, :first_used, :last_used, :sources, :source, :order_by, :order_type, :app_status_id, :usage_data, :additional_data, :usage, :last_sync_date, :view_name

  validates :order_type, custom_inclusion: { in: ApiConstants::ORDER_TYPE }
  validates :user_id, required: true, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0 }, if: -> { @action == 'update' || ( @action == 'create' && user_email.nil? ) }
  validates :user_email, data_type: { rules: String, required: true }, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address' }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }, if: -> { @action == 'create' && user_id.nil? }
  validates :contract_id, custom_numericality: { allow_nil: true, only_integer: true, greater_than: 0 }
  validates :allocated_date, :first_used, :last_used, date_time: true
  validates :sources, custom_length: { maximum: 10, message: :max_app_source}, data_type: { rules: Array }, array: { data_type: { rules: String }, custom_length: { maximum: 50, minimum: 1, message: :too_long_too_short } }, allow_nil: true
  validates :app_status_id, custom_inclusion: { in: Cmdb::Application::STATUS_CODES.keys, ignore_string: :allow_string_param}, if: -> { @action == "applications" }
  validates :source, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: 50, minimum: 1, message: :too_long_too_short }
  validates :usage_data, data_type: { rules: Array }, if: -> { @action == 'create' || @action == 'update' }
  validates :additional_data, data_type: { rules: Hash, allow_nil: false }
  validates :usage, data_type: { rules: Array, allow_nil: false }, custom_length: { maximum: 10, element_type: 'usage', message: :array_too_long }, array: { data_type: { rules: Hash }}
  validates :last_sync_date, date_time: true
  validates :view_name, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: 50, minimum: 1, message: :too_long_too_short }, custom_inclusion: { in: Software::ApplicationUserConstants::DEFAULT_FILTERS }, if: -> { @action.eql?('index') && private_api? }

  validate :user_id_xor_user_email, if: -> { @action == 'create' }
  validate :sources_xor_source, if: -> { @action.eql?('create') || @action.eql?('update') }
  validate :order_by_not_in_invalid_values

  def initialize(request_params, item = nil, allow_string_param = true)
    @application = request_params.delete(:application) if request_params[:application].present?
    super(request_params, item, allow_string_param)
  end

  def remove_validated_attributes(keys)
    keys.each do |key|
      remove_instance_variable("@#{key}")
    end
  end

  private

  def user_id_xor_user_email
    return unless(user_id.present? && user_email.present?)
    errors.add(:user_email, :too_many_contact_identifiers, code: :too_many_contact_identifiers)
  end

  def sources_xor_source
    return unless(sources.present? && source.present?)
    errors.add(:source, :too_many_source_params, code: :too_many_source_params)
  end

  def order_by_not_in_invalid_values
    return unless Software::ApplicationUserConstants::DI_SORTING_EXCLUDED_COLUMNS.include?(order_by)
    errors.add(:order_by, message: :invalid_sorting_option, code: :invalid_value, field_name: order_by)
  end
end
