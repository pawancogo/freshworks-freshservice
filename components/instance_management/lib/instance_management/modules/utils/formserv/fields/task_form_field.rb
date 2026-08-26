# frozen_string_literal: true

module InstanceManagement
  module Modules
    module Utils
      module Formserv
        module Fields
          class TaskFormField < InstanceManagement::Modules::Utils::Formserv::Fields::Base
            def fetch_entity
              fields = ::Task::TaskFormHelper.active_task_form_fields(Account.current, filter_conditions[:module])
              fields.detect { |field| field.send(field_key) == field_value }
            end
          end
        end
      end
    end
  end
end
