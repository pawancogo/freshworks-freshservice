# frozen_string_literal: true
module CloudSync
  class Validation < ::ApiValidation
  def initialize(params)
    super(params, nil, true)
  end

  attr_accessor :origin, :category, :sub_category, :action, :started_at, :trace_id, :transaction_id, :account_id, :payload_type, :job_id, :page_index
  attr_accessor :fs_domain, :tenant_id, :config_id, :app_id, :payload_id, :is_sync_status_enabled, :is_hagrid_payload

  validates :origin, required: true, data_type: { rules: String, allow_nil: false }, custom_inclusion: { in: %w(dash) }
  validates :category, required: true, data_type: { rules: String, allow_nil: false }, custom_inclusion: { in: %w(CLOUD_DISCOVERY) }
  validates :sub_category, required: true, data_type: { rules: String, allow_nil: false }, custom_inclusion: { in: %w(JUMPCLOUD TANIUM) }
  validates :action, required: true, data_type: { rules: String, allow_nil: false }, custom_inclusion: { in: %w(CREATE DELETE TANIUM_COMPUTER) }
  validates :payload_type, required: true, data_type: { rules: String, allow_nil: false }, custom_inclusion: { in: %w(USER_CREATE USER_DELETE TANIUM_COMPUTER) }
  validates :started_at, required: true, date_time: { allow_nil: false, message: :invalid_date_params, code: :invalid_date_params }
  validates :trace_id, :transaction_id, :job_id, :page_index, :fs_domain, :config_id, :app_id, required: true, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
  validates :account_id, :tenant_id, required: true, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validates :is_sync_status_enabled, :is_hagrid_payload, required: true, data_type: { rules: 'Boolean', ignore_string: :allow_string_param, allow_nil: false }
  end
end
