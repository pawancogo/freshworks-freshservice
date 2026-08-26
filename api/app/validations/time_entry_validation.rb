class TimeEntryValidation < ApiValidation

  CHECK_PARAMS_SET_FIELDS = %w(executed_at agent_id user_id task_id timer_running time_spent).freeze
  attr_accessor :billable, :executed_at, :time_spent, :user_id, :agent_id, :user, :note, :item, :request_params, :timer_running, :start_time, :task_id, :custom_fields
  alias_attribute :user_id, :agent_id

  # do not change validation order
  # Common validations
  validates :billable, :timer_running, data_type: { rules: 'Boolean' }
  validates :note, data_type: { rules: String, allow_nil: true }

  validates :executed_at, date_time: { allow_nil: true }
  validates :time_spent, data_type: { rules: String, allow_nil: true },custom_format: { with: /^\d+:[0-5][0-9]$/, accepted: :'hh:mm' }, if: -> { @time_spent_set }
  validates :time_spent, custom_absence: { allow_nil: false, message: :timer_running_true }, if: -> { errors[:timer_running].blank? &&  @timer_running  }
  validates :time_spent, required: { allow_nil: false, message: :mandatory_if_timer_not_running }, if: -> { !@timer_running && validation_context.eql?(:create) && !@time_spent_set}
  validates :task_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true }

  # Timer running validations
  # Should not set timer running to same value as before in update as it may introduce ambiguity regarding start_time
  validate :disallow_reset_timer_value, if: -> { @timer_running_set && errors[:timer_running].blank? }, on: :update

  # User specific validations

  # agent_id can't be changed in update if timer is running for the user.
  validates :agent_id, required: { allow_nil: false, message: :missing_field }
  validates :agent_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: false }
  validates :custom_fields, data_type: { rules: Hash }
  validates :custom_fields, custom_field: { custom_fields: {
    validatable_custom_fields: proc { Account.current.time_sheet_form.custom_non_dropdown_fields },
    required_attribute: :required,
    ignore_string: :allow_string_param
  }}

  def initialize(request_params, item, timer_running)
    super(request_params, item)
    @request_params = request_params
    @item = item
    @timer_running = timer_running
    check_params_set(request_params[:custom_fields]) if ParamsHelper.hash_like?(request_params[:custom_fields])
    fill_custom_fields(request_params, item.custom_field) if item && item.custom_field.present?
  end

  private

    def disallow_reset_timer_value
      timer_new_state = request_params[:timer_running].to_s.to_bool
      errors.add(:timer_running, :timer_running_duplicate) if  timer_new_state && timer_new_state == item.timer_running.to_s.to_bool
    end

    def attributes_to_be_stripped
      TimeEntryConstants::ATTRIBUTES_TO_BE_STRIPPED
    end

    def set_error_options(error_option_hash)
      (@error_options ||= {}).merge!(error_option_hash)
    end
end
