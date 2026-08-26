# frozen_string_literal: true

module Change::MatchingWindowsHelper
  def blackout_window
    return unless planned_start_date && planned_end_date
    start_time, end_time = get_start_and_end_time(planned_start_date, planned_end_date)
    get_windows(matching_events(self, 'blackout_events'), workspace_id).detect { |window| check_window_present_in_given_time_range?(window, start_time, end_time) }
  end

  private

  def matching_events(evaluate_on, type)
    event_ids = []
    account.change_events.safe_send(type).select(:id, :criteria).each do |event|
      event_ids << event.id if !(criteriums = event.criteria) or criteriums.all? { |c| evaluate_condition(evaluate_on, c) } # First check added here for default windows without any conditions
    end
    event_ids
  end

  def evaluate_condition(evaluate_on, conditions)
    RuleEngine::Condition.new(conditions.deep_symbolize_keys, :change).matches(evaluate_on)
  end

  def get_windows(event_ids, workspace_id = nil)
    if workspace_id.present?
      account.change_windows.where(change_event_id: event_ids, workspace_id: workspace_id)
    else
      account.change_windows.where(change_event_id: event_ids)
    end
  end

  def check_window_present_in_given_time_range?(window, start_time, end_time)
    (start_time <= window.end_time) && (end_time >= window.start_time)
  end

  def get_start_and_end_time(planned_start_date, planned_end_date)
    [Time.zone.parse(planned_start_date.to_s).utc, Time.zone.parse(planned_end_date.to_s).utc]
  end
end
