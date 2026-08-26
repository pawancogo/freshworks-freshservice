# frozen_string_literal: true

module Ams
  class AlertDrop < BaseDrop
    delegate *Alert::ALERT_ATTRS, to: :source

    def status
      Ams::Constants::ALERT_STATE.invert[source.state].to_s
    end

    def severity
      Ams::Constants::ALERT_SEVERITY.invert[source.severity].to_s
    end

    def tags
      source.tags&.join(', ')
    end

    def additional_info
      source.additional_info&.to_json
    end

    def created_at
      in_user_time_zone(source.created_at)
    end

    def occurrence_time
      in_user_time_zone(source.occurrence_time)
    end
  end
end
