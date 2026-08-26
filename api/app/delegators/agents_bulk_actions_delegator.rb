# frozen_string_literal: true

class AgentsBulkActionsDelegator < BaseDelegator
  attr_reader :work_schedule_id

  validate :validate_work_schedule_id, if: -> { work_schedule_id }

  def initialize(params)
    @work_schedule_id = params[:work_schedule_id]
  end

  private

  def validate_work_schedule_id
    work_schedule = Account.current.work_schedules.find_by(id: work_schedule_id)
    return if work_schedule
    errors.add(:work_schedule_id, :work_schedule_not_found, work_schedule_id: @work_schedule_id)
  end
end
