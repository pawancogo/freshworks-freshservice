# frozen_string_literal: true
class AgentsBulkActionsValidation < ApiValidation
  attr_reader :ids, :workload_configs, :work_schedule_id

  CHECK_PARAMS_SET_FIELDS = %w(work_schedule_id workload_configs)

  validates :ids, required: true,
    data_type: { rules: Array },
    array: { custom_numericality: { only_integer: true, greater_than: 0 } },
    custom_length: { maximum: AgentConstants::BULK_UPDATE_LIMIT, message: :array_too_long, element_type: 'IDs' }

  validates :work_schedule_id, data_type: { rules: Integer, allow_nil: false }, if: -> { @work_schedule_id_set }

  validates :workload_configs, data_type: { rules: Array, allow_nil: false }, array: { data_type: { rules: Hash }, hash: {
    module_name: { data_type: { rules: String, allow_nil: false, required: true}, custom_inclusion: { in: UserLoadConfig::MODULE_TYPES_SUPPORTED } },
    load_limit: { data_type: { rules: Integer, allow_nil: false, required: true}, custom_numericality: { only_integer: true, allow_nil: false, greater_than: 0, less_than_or_equal_to: AgentConstants::LOAD_LIMIT_MAX_VALUE, custom_message: :per_page_invalid, message_options: { max_value: AgentConstants::LOAD_LIMIT_MAX_VALUE } } }
  } }, if: -> { @workload_configs_set }

  def initialize(request_params)
    super(request_params)
  end
end
