# frozen_string_literal: true
module Itil::WorkflowScheduleEventMethods
  def add_kairos_schedule
    return true unless workflow.scheduled?

    raise 'handle_rec_non_rec_sch_failed' unless handle_rec_non_rec_sch

    sd = schedule_data

    return true if Account.current.er_subflows? && sd.next_occurrence.iso8601 < sd.timezone.now
    kairos_args = {
      id: job_id_suffix(sd.type),
      scheduled_time: sd.next_occurrence.iso8601,
      partition: KairosWrapper::RECURRING,
      webhook_params: {
        to_invoke: 'scheduled_workflow_trigger',
        account_id: Account.current.id,
        workflow_id: workflow.id
      },
      recurrence_data: sd.recurrance_for_kairos
    }

    perform_kairos_request { KairosWrapper.enque_job(kairos_args) }
  rescue => exception
    Rails.logger.info("add_kairos_schedule_exception message: #{exception.message} backtrace: #{exception.backtrace}")
    false
  end

  def remove_kairos_schedule(sch_data = schedule_data)
    return true unless workflow.scheduled?

    kairos_args = {
      id: job_id_suffix(sch_data.type),
      partition: KairosWrapper::RECURRING,
      webhook_params: {
        to_invoke: 'scheduled_workflow_trigger'
      }
    }

    perform_kairos_request { KairosWrapper.deque_job(kairos_args) }
  rescue => exception
    Rails.logger.info("remove_kairos_schedule_exception message: #{exception.message} backtrace: #{exception.backtrace}")
    false
  end

  def fetch_kairos_schedule
    raise StandardError, 'invalid_workflow_type' unless workflow.scheduled?

    args = {id: job_id_suffix(schedule_data.type) , partition: KairosWrapper::LOW_RPM, webhook_params: {to_invoke: 'scheduled_workflow_trigger'}}
    response = KairosWrapper.get_job(args)
    JSON[response.body]
  end

  def schedule_data
    return unless workflow.scheduled?
    Workflow::ScheduleData.new(data[:schedule_data])
  end

  def update_schedule
    return true unless workflow.active? && changes.key?('data')
    result = add_kairos_schedule
    errors.add(:base, 'kairos_request_failed') unless result
    result
  end

  def remove_schedule(before_callback=false)
    return true unless main_event?
    result = remove_kairos_schedule
    unless result
      errors.add(:base, 'kairos_request_failed')
      if before_callback
        throw(:abort)
      end
    end
    result
  end

  private

  def perform_kairos_request
    retries = 0
    begin
      response = yield
      response.present?
    rescue => exception
      Rails.logger.info("perform_kairos_request_exception message: #{exception.message} backtrace: #{exception.backtrace}")
      retries += 1
      return false if retries > 2
      retry
    end
  end

  # kairos does not allow changing recurring schedule to a one time schedule.
  # hence we need to maintain two job ids for each workflow.
  # one for recurring schedules (eg. SCHEDULED_WORKFLOW_TRIGGER_1_1_REC) and one for non recurring schedules (eg. SCHEDULED_WORKFLOW_TRIGGER_1_1).
  # when the workflow schedule is updated from recurring to non recurring schedule and vice versa, we remove the schedule for the other job id.
  def handle_rec_non_rec_sch
    cd_old = changes.dig(:data, 0, :schedule_data)
    cd_new = changes.dig(:data, 1, :schedule_data)

    return true if cd_old.blank? || cd_new.blank?

    sd_old = Workflow::ScheduleData.new(cd_old)
    sd_new = Workflow::ScheduleData.new(cd_new)

    return true if sd_old.type == sd_new.type || [sd_old.type, sd_new.type].exclude?(Workflow::SCHEDULE_TYPES[:once])

    remove_kairos_schedule(sd_old)
  end

  def job_id_suffix(type)
    (type == Workflow::SCHEDULE_TYPES[:once]) ? workflow.id : "#{workflow.id}_REC"
  end
end
