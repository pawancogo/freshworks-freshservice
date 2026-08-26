# frozen_string_literal: true
module Asset
  module ServiceHealthHelper
    extend self

    def update_health(item, event_information)
      health_status = get_health_status(item)
      item.event_information = event_information
      if health_status != item.health
        item.from_health_updater = true
        item.update!("level_field_attributes" => { "health_#{Account.current.ci_types.services.id}" => health_status })
      else
        # This empty push is required here for analytics purposes.
        # Scenarios like when the service is already down and that
        # service is attached to another ticket.
        item.just_push_to_central
      end
    end

    def get_health_status(item)
      Sharding.run_on_replica do
        ticket_exists?(item) ? Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention] : Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational]
      end
    end

    private

    def ticket_exists?(item)
      if Account.current.features_included?(:major_incident)
        Account.current.tickets.with_impacted_services(item.id).incidents_and_major_incidents.created_in(90.days.ago).open_visible_tickets.high_or_urgent_priority.exists?
      else
        Account.current.tickets.with_impacted_services(item.id).incidents.created_in(90.days.ago).open_visible_tickets.high_or_urgent_priority.exists?
      end
    end
  end
end
