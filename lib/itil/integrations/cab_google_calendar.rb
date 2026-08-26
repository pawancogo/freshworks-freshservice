# frozen_string_literal: true
class Itil::Integrations::CabGoogleCalendar < Itil::Integrations::GoogleCalendar
  include Change::ChangeWindowHelper

  def google_calendar_params
    super(payload)
  end

  private

  def payload
    {
      account_id: current_account.id,
      object_id: model_object.id,
      operation_name: 'google_calendar',
      start_date: Time.zone.parse(model_object.start_time.to_s).to_datetime.rfc3339,
      end_date: Time.zone.parse(model_object.end_time.to_s).to_datetime.rfc3339,
      attendee: get_attendees_email(model_object).uniq.each_with_object([]) { |mail_id, arr| arr.push({email: mail_id}) },
      title: model_object.change_event.reminder_info['meeting_reminder']['subject'],
      description: Itil::Notifier.cab_reminder_content(model_object.change_event.reminder_info['meeting_reminder']['description'], model_object)
    }
  end
end
