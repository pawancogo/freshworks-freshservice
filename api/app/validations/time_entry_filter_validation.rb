class TimeEntryFilterValidation < FilterValidation

  attr_accessor :agent_id, :billable, :executed_after, :executed_before, :type, :order_by, :order_type, :filter, :executed_at, :end_time, :ts_approval_id

  # Since query params in URL are always strings, we have to check with boolean strings instead of boolean values
  validates :type, custom_inclusion: { in: [:ticket], ignore_string: :allow_string_param, detect_type: true}
  validates :billable, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }

  validates :executed_after, :executed_before, date_time: true
  validates :executed_at, :end_time, date_time: true
  validates :agent_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validates :ts_approval_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validate :valid_user?, if: -> { agent_id && errors[:agent_id].blank? }
  validates :order_by, custom_inclusion: { in: ["executed_at", "updated_at"] }
  validates :order_type, custom_inclusion: { in: ApiConstants::ORDER_TYPE }
  validates_for_account :filter, custom_inclusion: { in: TimeTracking::Constants::TimeEntry::TIME_ENTRY_FILTERS }, mode: :msp

  def initialize(filter_params, item = nil, allow_string_param = true)
    super(filter_params, item, allow_string_param)
  end

  def valid_user?
    user = Account.current.agents_details_from_cache.detect { |x| x.id == @agent_id.to_i }
    errors.add(:agent_id, message: :"can't be blank") unless user
  end
end
