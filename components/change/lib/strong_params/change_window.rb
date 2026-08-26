# frozen_string_literal: true
module StrongParams
  module ChangeWindow
    private

    def accessible_permit_keys
      change_window_permit_keys | [:update_type] | change_event_permit_keys
    end

    def cab_meetings_permit_keys
      %i(cab_agenda send_email)
    end

    def change_event_permit_keys
      [
        change_event: [
          :criteria,
          additional_info: [{ repeat_info: [:interval, :frequency, :occurrence_count, :day_list, :ends_on] }, :add_to_gcal],
          reminder_info: [{ meeting_reminder: [:subject, :description] }, agenda_reminder:{}]
        ]
      ]
    end

    def change_window_permit_keys
      [
        :name, :description, :start_date, :end_date, :start_time,
        :end_time, :locked, :last_updated_by, :workspace_id, :alert_suppression, user_list: [:cab, :user]
      ]
    end

    def accessible_except_keys
      :type
    end
  end
end
