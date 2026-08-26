# frozen_string_literal: true

module MajorIncident
  module PostIncidentReport
    module Template
      # Service class responsible for update post-incident-report-template.
      class UpdateService < BaseService
        private

        def build_template
          item.assign_attributes(params)
        end
      end
    end
  end
end
