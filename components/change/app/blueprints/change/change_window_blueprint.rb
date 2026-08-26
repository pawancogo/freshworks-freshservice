class Change::ChangeWindowBlueprint < ApplicationBlueprint

  view :private_api do
    fields :id, :name, :description, :locked, :start_time, :end_time, :created_at, :updated_at, :workspace_id
    field :alert_suppression?, name: :alert_suppression
  end

  view :private_ember_maintenance_window do
    fields :id, :name, :start_time, :end_time, :locked
    field :show_window, if: ->(_field_name, _window, _options) { Current.private_api? } do |obj|
      obj.start_time.utc > Time.now.utc && !obj.locked?
    end
    field :status_page_ref_id, if: ->(_field_name, _window, _options) { Current.private_api? && Account.current.features_included?(:status_page) }
    field :alert_suppression?, name: :alert_suppression
  end

  view :private_api_cab_meeting do
    include_view :private_api
    field :user_list
    association :change_event, blueprint: Change::ChangeEventBlueprint, view: :private_api_cab_meeting
    association :cab_agenda, blueprint: Change::CabAgendaBlueprint, view: :private_api
  end

  view :private_api_blackout_window do
    include_view :private_api
    association :change_event, blueprint: Change::ChangeEventBlueprint, view: :private_api
  end

  view :private_api_maintenance_window do
    include_view :private_api_blackout_window
    field :status_page_ref_id, if: ->(_field_name, _window, _options) { Current.private_api? && Account.current.features_included?(:status_page) }
    association :itil_changes, blueprint: Change::ChangeBlueprint, view: :summary
  end
  
  view :private_api_calendar_data do
    fields :id, :description
    field :name, name: :subject
    field :start do |window|
      window.start_time.in_time_zone(User.current.time_zone)
    end
    field :end do |window|
      window.end_time.in_time_zone(User.current.time_zone)
    end
    field(:associated_changes, if: ->(window,options){options[:type].eql? :maintenance_window}) do |w|
      changes = w.visible_changes.first(Change::ApiChangeWindowConstants::CHANGE_VIEW_LIMIT)
      Change::ChangeBlueprint.render_as_hash(changes, view: :private_api_associated_changes)
   end
   field(:changes_count, if: ->(window,options){options[:type].eql? :maintenance_window}) do |w|
      w.visible_changes.size
   end
  end

  view :change_public_api do
    fields :id, :name, :description
    field :start_time, name: :window_start_date
    field :end_time, name: :window_end_date
  end

  view :marketplace_serverless_data do
    fields :id, :name, :description
    field :start_time, name: :window_start_date
    field :end_time, name: :window_end_date
  end

  view :change_private_api do
    fields :id, :name
  end

  view :central_skeleton do
    fields :locked, :start_time, :end_time, :user_list, :workspace_id
    field :status_page_ref_id, if: ->(_field_name, _user, _options) { feature?(:status_page) }
    field :alert_suppression?, name: :alert_suppression
  end

  view :central_associations do
    association :change_event, blueprint: Change::ChangeEventBlueprint, view: :associated_skeleton, name: :event
    association :itil_changes, blueprint: Change::ChangeBlueprint, view: :summary
  end

  view :central_heavy_fields do
    fields :name, :description
  end

  view :alert_suppressed_maintenance_window do
    field :id
    field :alert_suppression?, name: :alert_suppression, if: ->(window, _options) { window.maintenance_window? }
  end
end
