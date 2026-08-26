class Itil::Schedule < ApplicationRecord
  include Itil::ScheduleConstants
  include Workspace::NonArchivedScope
  self.table_name = "itil_schedules"
  validates :name, :frequency, presence: true

  belongs_to_account
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
  has_one :period,  class_name: "Itil::SchedulePeriodic", dependent: :destroy
  has_one :handler, class_name: "Itil::ScheduleHandler", dependent: :destroy
  belongs_to :user

  delegate :schedule_data, :max_no_of_occurrences, :schedule_ends_on, to: :period, allow_nil: true
  delegate :handler_data, :description_html, to: :handler, allow_nil: true
  
  before_save :set_user_id, :current_time_zone, :next_schedule_calculation, :set_status
  before_update :remove_job
  after_save :enqueue_job
  before_destroy :remove_job

  scope :running_schedules, -> { where(status: STATUS_KEYS_BY_TOKEN[:running]) }
  
  accepts_nested_attributes_for :period, update_only: true
  accepts_nested_attributes_for :handler, update_only: true

  def handler_class
    SCHEDULE_TYPE_CLASS_NAMES_BY_KEY[schedule_type]
  end

  %w(yearly monthly weekly one_time_schedule).each do |key|
    define_method("#{key}?") do
      frequency == FREQUENCY_KEYS_BY_TOKEN[key.to_sym]
    end
  end

  def running?
    status == STATUS_KEYS_BY_TOKEN[:running]
  end

  def enqueue_job
    return unless running? && next_schedule_time
    next_run_time = next_schedule_time.in_time_zone(@time_zone)
    current_time = Time.zone.now.in_time_zone(@time_zone)
    return unless (next_run_time < (current_time + 1.day)) && (next_run_time > current_time)
    args = { method: 'enque_job'.freeze, id: id, scheduled_time: next_run_time.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: account_id, to_invoke: 'itil_scheduler' } }
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    job_id = "#{schedule_pattern}_#{account_id}_#{id}"
    period.update_attribute(:schedule_data, schedule_data.merge!({ job_id: job_id }))
  end

  def requester_info
    ticket_info = handler_data
    return unless ticket_info && ticket_info["helpdesk_ticket"]
    { email: ticket_info["helpdesk_ticket"]["email"], requester_id: ticket_info["helpdesk_ticket"]["requester_id"] }
  end

  def remove_job
    job_id = period.schedule_data[:job_id]
    if (job_id.nil? || job_id.include?(schedule_pattern)) && !next_schedule_time.nil?
      next_run_time = next_schedule_time.in_time_zone(@time_zone)
      current_time = Time.zone.now.in_time_zone(@time_zone)
      # we do register to kairos when next schedule time is within 24 hours, so to avoid race condition of executing remove job after enqueue,
      # dequeue from kairos only when next schedule time is not within 24 hours
      if next_run_time > current_time + 1.day
        args = { method: 'deque_job'.freeze, id: id, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: account_id, to_invoke: 'itil_scheduler' } }
        SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
      end
    else
      scheduled_set = Sidekiq::ScheduledSet.new
      scheduled_set.find_job(job_id)&.delete
    end
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  private

  def schedule_pattern
    "FS_ITIL_SCHEDULER".freeze
  end

  def date_calc(date, hour, min)
    Time.zone.parse("#{date} #{hour}:#{min}").in_time_zone(@time_zone)
  end

  def next_schedule_calculation
    hour = schedule_data[:hour].to_i
    minute = schedule_data[:min].to_i
    start_date = calculate_start_date
    rule = IceCube::Schedule.new(start_date)
    one_time_schedule? ? handle_one_time_schedule(rule, hour, minute) : handle_recurring_schedule(rule, hour, minute)
    update_next_schedule_time(rule)
  end

  def start_date_changed?
    schedule_data_changes = fetch_schedule_data_changes
    return false unless valid_schedule_data_changes?(schedule_data_changes)
    initial_start_date = fetch_start_date(schedule_data_changes.first)
    changed_start_date = fetch_start_date(schedule_data_changes.last)
    start_dates_differ?(initial_start_date, changed_start_date)
  rescue => e
    log_schedule_error(e)
    false
  end

  def fetch_schedule_data_changes
    period.changes&.dig("schedule_data")
  end

  def valid_schedule_data_changes?(schedule_data_changes)
    schedule_data_changes.present? &&
      (schedule_data_changes.first&.dig("start_date").present? || schedule_data_changes.last&.dig("start_date").present?)
  end

  def fetch_start_date(schedule_data)
    schedule_data&.dig("start_date")
  end

  def start_dates_differ?(initial_start_date, changed_start_date)
    initial_start_date&.in_time_zone(@time_zone) != changed_start_date&.in_time_zone(@time_zone)
  end

  def calculate_ts_dhm(curr_time)
    if start_date_changed?
      [schedule_data[:start_date], 0, 0]
    elsif last_run_time.nil?
      if schedule_data[:start_date].present?
        [schedule_data[:start_date], 0, 0]
      else
        [curr_time.to_date, curr_time.hour, curr_time.min]
      end
    else
      if schedule_data[:start_date].present? && (schedule_data[:start_date].to_date > last_run_time.to_date)
        [schedule_data[:start_date], 0, 0]
      else
        [last_run_time.to_date, last_run_time.hour, last_run_time.min]
      end
    end
  end

  def calculate_start_date
    curr_time = Time.zone.now.in_time_zone(@time_zone)
    begin
      start_date, start_hour, start_min = calculate_ts_dhm(curr_time)
      date_calc(start_date, start_hour, start_min)
    rescue ArgumentError, TypeError => e
      Rails.logger.error "[ERROR] Failed to parse start_date: #{schedule_data[:start_date].inspect}. Error: #{e.message}"
      NewRelic::Agent.notice_error(e)
      curr_time
    end
  end

  def handle_one_time_schedule(rule, hour, minute)
    self.is_recurring = 0
    start_date = date_calc(schedule_data[:one_time_schedule_date], hour, minute)
    rule.start_time = start_date
  end

  def handle_recurring_schedule(rule, hour, minute)
    self.is_recurring = 1
    begin
      schedule_params = {
        rule: rule,
        hour: hour,
        minute: minute,
        period: period,
        frequency: frequency,
        first_execution: last_run_time.nil?,
        timezone: @time_zone
      }
      Itil::Schedulers::ScheduleRuleHelper.new(schedule_params).apply_schedule_rule
    rescue => e
      log_schedule_error(e)
    end
  end

  def log_schedule_error(error)
    Rails.logger.error "[SCHEDULE_INFO] Error occurred framing rule: #{error.message}"
    Rails.logger.error "[SCHEDULE_INFO] Exception occurred framing rule: #{error.message}\nBacktrace:\n#{error.backtrace.join("\n")}"
    NewRelic::Agent.notice_error(error)
  end

  def update_next_schedule_time(rule)
    if should_set_next_schedule_time_to_nil?
      self.next_schedule_time = nil
    else
      self.next_schedule_time = rule.next_occurrence(Time.zone.now.in_time_zone(@time_zone)) ? rule.next_occurrence.to_s : nil
    end
  end

  def should_set_next_schedule_time_to_nil?
    change_schedule_to_one_time = changes[:frequency].present? && !changes[:frequency][0].nil? && changes[:frequency][1].eql?(FREQUENCY_KEYS_BY_TOKEN[:one_time_schedule])
    # This is being reverted to make the behaviour same as v1
    # total_count_of_occurrences.present? && total_count_of_occurrences > 0 && (
    #   (one_time_schedule? && !change_schedule_to_one_time) ||
    #   (schedule_counts? && total_count_of_occurrences >= max_no_of_occurrences)
    # )
    total_count_of_occurrences.present? && total_count_of_occurrences > 0 && one_time_schedule? && !change_schedule_to_one_time
  end

  def set_status
    return if status == STATUS_KEYS_BY_TOKEN[:on_hold]
    self.status = next_schedule_time ? STATUS_KEYS_BY_TOKEN[:running] : STATUS_KEYS_BY_TOKEN[:stopped]
  end

  def set_user_id
    self.user_id = User.current.id if User.current
  end

  def current_time_zone
      @time_zone = if new_record? || schedule_data[:schedule_time_zone].blank?
        user&.time_zone || account.time_zone
      else
        schedule_data[:schedule_time_zone]
      end
      schedule_data[:schedule_time_zone] = @time_zone
      period.schedule_data = schedule_data
    @time_zone
  end

end
