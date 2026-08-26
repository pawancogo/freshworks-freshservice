# frozen_string_literal: true

module StatusPage
  module DisruptionValidator
    extend ::ActiveSupport::Concern

    private

    # Validates that the disruption exists for the source object
    # Sets @module_mapping
    # Controllers must implement:
    #   - disruption_source: returns the source object (@ticket or @maintenance_window)
    # Optional override:
    #   - disruption_id_param: returns the param key for disruption_id (defaults to :id)
    def validate_disruption_id
      # Use indexed status_page_id lookup, then verify disruption_id
      @module_mapping = disruption_source.status_page_module_mappings.find_by(status_page_id: current_status_page[:id])
      log_and_render_404 unless @module_mapping && @module_mapping.disruption_id == params[disruption_id_param].to_i
    end

    # To be implemented by including controllers
    def disruption_source
      raise NotImplementedError, "#{self.class} must implement #disruption_source"
    end

    # Override in controllers to use different param key (e.g., :incident_id, :maintenance_id)
    def disruption_id_param
      :id
    end
  end
end
