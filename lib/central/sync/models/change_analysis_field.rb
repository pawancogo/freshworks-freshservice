# frozen_string_literal: true

module Central
  module Sync
    module Models
      class ChangeAnalysisField < CustomFormField
        private

        FILTER_ATTRIBUTES = {
          between: {
            created_at: 'itil_custom_form_fields',
            updated_at: 'itil_custom_form_fields'
          },
          in: {
            id: 'itil_custom_form_fields'
          }
        }.deep_freeze

        def association
          :change_planning_fields
        end

        def query_conditions
          # Intendend to call Central::Sync::Models::Base query_conditions method.
          Base.instance_method(:query_conditions).bind(self).call
        end
      end
    end
  end
end
