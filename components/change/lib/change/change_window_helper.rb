# frozen_string_literal: true
module Change::ChangeWindowHelper

  def check_overlap_events(start_time, end_time, criteria, type, workspace_id = nil)
    events = current_account.change_events.safe_send(type).includes(:change_windows).where("itil_change_windows.workspace_id": workspace_id)
    events.each do |event|
      window_type = params[:type].eql?("blackout_events") ? "blackout_windows" : "maintenance_windows"
      matched_event = event.change_windows.safe_send(window_type).detect{ |window| start_time.between?(window.start_time, window.end_time) ||
      end_time.between?(window.start_time, window.end_time)}.present? 
      if matched_event
        matched_criteria = match_criteria(criteria&.dup, event&.criteria)
        return matched_criteria
      end
    end
    return false
  end

  def match_criteria(crit1, crit2)
    crit_val1  = crit1&.group_by {|c| c["name"]} # new window criteria
    crit_val2  = crit2&.group_by {|c| c["name"]} # existing window conditions from db
    is_match = true
    return true unless crit_val1.present? || crit_val2.present?
    return false unless crit_val1.present? && crit_val2.present?
    return false unless (crit_val1.keys & crit_val2.keys  == crit_val1.keys) && (crit_val2.keys & crit_val1.keys  == crit_val2.keys)
    crit_val1.keys.each do |key|
      cond1, cond2 = crit_val1[key].first, crit_val2[key].first
      if (cond1["operator"] == cond2["operator"])
        is_match &= cond1["value"] == cond2["value"]
      else
        is_match &= !(cond1["value"] == cond2["value"])
      end
      break unless is_match
    end
    is_match
  end

  private

  def send_cab_invite
    Itil::Notifier.send_with_sidekiq(:cab_member_reminder, @item, get_attendees_email(@item))
  end

  def create_cab_reminders(event)
    enqueue_reminder_type(event, Itil::CabAgenda::AGENDA_REMINDER)
    enqueue_reminder_type(event, Itil::CabAgenda::MEETING_REMINDER)
    send_cab_invite if @meta["send_email"]
    event.save
  end

  def enqueue_reminder_type(event, reminder_type, curr_occr_time = nil)
    curr_occr_time = Time.now.utc unless curr_occr_time
    delta_time = curr_occr_time + Itil::CabAgenda.const_get("#{reminder_type.upcase}_INTERVAL")
    next_occurrence = event.change_windows.where("start_time > ?", delta_time).order(:start_time).first
    if next_occurrence
      enqueue_time = (next_occurrence.start_time.utc - Itil::CabAgenda.const_get("#{reminder_type.upcase}_INTERVAL"))
      rem_info = event.reminder_info
      args = { method: "enque_job", id: event.id , scheduled_time:enqueue_time.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: Account.current.id , window_id: next_occurrence.id, reminder_type: reminder_type, reminder: true, to_invoke: 'cab_reminder'} }
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
      rem_info[reminder_type]["meeting_id"] = next_occurrence.id
      event.reminder_info = rem_info
    end

  end

  def update_cab_reminders(event)
    # When window is deleted meta can be null. In that case we need to delete reminder and schedule next one.
    if !@meta || @meta["start_date_changed"]
      event.reminder_info.each do |reminder_type, job_details|
        delete_job(job_details["job_id"], event.id)
        enqueue_reminder_type(event, reminder_type)
      end
    end
    send_cab_invite if @meta && @meta["send_email"]
    event.save
  end

  def delete_cab_reminders(event)
    # will be implemented while needed
  end

  def delete_job(job_id, event_id)
    if job_id
      Sidekiq::ScheduledSet.new.find_job(job_id)&.delete
    else
      args = {method: "deque_job", id: event_id, partition: KairosWrapper::LOW_RPM, webhook_params: {account_id: Account.current.id , to_invoke: 'cab_reminder'}}
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    end
  end

  def copy_reminder_info(event, updated_events)
    updated_events[:reminder_info][Itil::CabAgenda::AGENDA_REMINDER.to_sym] = event.reminder_info[Itil::CabAgenda::AGENDA_REMINDER]
    updated_events[:reminder_info][Itil::CabAgenda::MEETING_REMINDER.to_sym] = event.reminder_info[Itil::CabAgenda::MEETING_REMINDER]
  end

  def get_attendees_email(item)
    if item.user_list
      email_list = current_account.users.where(id: item.user_list["user"]).pluck(:email) || []
      unless item.user_list["cab"].blank?
        cabs = item.user_list["cab"] || []
        current_account.cabs.where(id: cabs).each do |cab|
          email_list.concat(cab.agents.pluck(:email)) if cab.agents
        end
      end
    end
    return email_list
  end

end
