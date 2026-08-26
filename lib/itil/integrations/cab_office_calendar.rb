
# frozen_string_literal: true
class Itil::Integrations::CabOfficeCalendar < Itil::Integrations::OfficeCalendar
  include Change::ChangeWindowHelper

  def build_office_payload
    super(payload)
  end

  private

  def payload
    {
      type: "cab_meeting",
      start_time: object.start_time.utc,
      end_time: object.end_time.utc,
      attendee: get_attendees_email(object),
      subject: object.change_event.reminder_info["meeting_reminder"]["subject"],
      description: Itil::Notifier.cab_reminder_content(object.change_event.reminder_info["meeting_reminder"]["description"], object)
    }
  end
end
