# frozen_string_literal: true

class Helpdesk::Ticket
    module MajorIncident
     extend ActiveSupport::Concern

     included do
      before_save :set_promoted_at, if: :incident_to_major_incident?
      before_save :reset_promoted_at, if: :major_incident_to_incident?
    end

    def mean_time_to_detect
      # Using Time.zone.parse as alert's occurrence_time will be a DateTime String. We cannot subtract a DateTime with a String.
      created_at - Time.zone.parse(primary_alert.occurrence_time) if major_incident? && ams?
    end

    def mean_time_to_acknowledge
      acknowledged_at - created_at if major_incident? && acknowledged_at.present?
    end

    def mean_time_to_resolve
      resolved_at - created_at if major_incident? && resolved_at.present?
    end

    def duration
      return unless major_incident?

      if ams? && resolved_at.present?
        # Using Time.zone.parse as alert's occurrence_time will be a DateTime String. We cannot subtract a DateTime with a String.
        resolved_at - Time.zone.parse(primary_alert.occurrence_time)
      else
        mean_time_to_resolve
      end
    end

    private

    # Use this method in case of before_save callbacks as @model_changes will not be present in before_save.
    # Hence we cannot use mi_to_inc? method during before_save callbacks.
    def major_incident_to_incident?
      ticket_type_changed? && ticket_type_was == ::TicketConstants::MAJOR_INCIDENT && ticket_type == ::TicketConstants::INCIDENT
    end

    # Use this method in case of before_save callbacks as @model_changes will not be present in before_save.
    def incident_to_major_incident?
      ticket_type_changed? && ticket_type_was == TicketConstants::INCIDENT && ticket_type == TicketConstants::MAJOR_INCIDENT
    end

    def set_promoted_at
      self.promoted_at = Time.zone.now
    end

    def reset_promoted_at
      self.promoted_at = nil
    end
  end
end
