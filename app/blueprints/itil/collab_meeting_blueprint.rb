class Itil::CollabMeetingBlueprint < ApplicationBlueprint
  view :meeting_notification do
    field :id, name: :meeting_id
    field :link, name: :meeting_link
    field :subject
    field :delete_access do |meeting|
      User.current.privilege?(:edit_ticket_properties, meeting.context)
    end
  end
end
