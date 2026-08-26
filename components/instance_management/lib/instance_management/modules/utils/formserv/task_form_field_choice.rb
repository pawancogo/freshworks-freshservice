# frozen_string_literal: true

module InstanceManagement
  module Modules
    module Utils
      module Formserv
        class TaskFormFieldChoice < InstanceManagement::Modules::Utils::Formserv::Fields::Base
          def fetch_entity
            field = fetch_field
            return nil unless field

            choice_id = parse_choice_id_from_value(field_value)
            field.choices.detect { |choice| choice.send(field_key) == choice_id }
          end

          private

          def fetch_field
            fields = Task::TaskFormHelper.active_task_form_fields(Account.current, filter_conditions[:module])
            fields.detect { |field| field.send(field_key) == filter_conditions["field_#{field_key}".to_sym] }
          end

          def parse_choice_id_from_value(value)
            # Format: "field_id$$choice_id"
            return value if value.blank?

            value.to_s.include?('$$') ? value.to_s.split('$$').last : value
          end
        end
      end
    end
  end
end
