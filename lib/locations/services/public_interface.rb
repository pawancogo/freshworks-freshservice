# frozen_string_literal: true
module Locations
  module Services
    class PublicInterface
      # itsm_tech_backlog - FS-311091
      def locations_name_by_id
        WorkspaceStrategies::Helpers::Location.fetch(:filter_component_choices)
      end
    end
  end
end
