# frozen_string_literal: true
class Itil::CabAgendaWorker < BaseWorker
  include Change::ChangeWindowHelper

  sidekiq_options queue: :change_window

  def perform(args)
    process_reminder(args)
  end

  private

  def process_reminder(args)
    begin
      reminder_type = args[:reminder_type]
      window = current_account.change_windows.find(args[:window_id])
      if reminder_type.eql?(Itil::CabAgenda::AGENDA_REMINDER)
        Itil::Notifier.send_with_sidekiq(:cab_agenda_reminder, window, get_attendees_email(window))
      else
        if window.user_list.present?
            Itil::Notifier.send_with_sidekiq(:cab_member_reminder, window, get_attendees_email(window), args[:reminder])
        end
      end
    ensure
      enqueue_reminder_type(window.change_event, reminder_type, window.start_time)
    end
  end

  def current_account
    Account.current
  end
end