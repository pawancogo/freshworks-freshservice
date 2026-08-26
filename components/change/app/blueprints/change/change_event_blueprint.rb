class Change::ChangeEventBlueprint < ApplicationBlueprint

  view :private_api do
    field :additional_info do |obj|
      if !obj.additional_info.nil? && obj.additional_info.dig("repeat_info", "end_time").present?
        add_info = {}
        parse_time = obj.additional_info["repeat_info"]["end_time"].in_time_zone(User.current.time_zone)
        add_info["repeat_info"] = obj.additional_info["repeat_info"].except("end_time")
        add_info["repeat_info"]["end_time"] = parse_time
        add_info
      else
        obj.additional_info
      end
    end
    field :criteria
  end

  view :private_api_cab_meeting do
    include_view :private_api
    field :reminder_info
  end

  view :associated_skeleton do
    field :event_type_hash, name: :type
    include_view :private_api_cab_meeting
    excludes :criteria, :created_at, :updated_at
  end
end
