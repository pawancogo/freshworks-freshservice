# frozen_string_literal: true
module Problem
  module Services
    module ConditionFilters
      module Presenters
        class Fields < Shared::Services::ConditionFilters::Presenters::ItilModuleFields
          def label
            default_field? ? default_fields_label : custom_fields_label
          end

          private

          def default_field?
            field.is_default_field?
          end

          def default_fields_label
            field.get_label_name(field, :problem)
          end

          def custom_fields_label
            # rubocop:disable Cop/CopDisableFinder, Rails/OutputSafety
            CustomTranslate.label(field.label).html_safe
            # rubocop:enable Cop/CopDisableFinder, Rails/OutputSafety
          end
        end
      end
    end
  end
end
