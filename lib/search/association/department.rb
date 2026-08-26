# frozen_string_literal: true
module Search
  module Association
    module Department
      class << self
        def update_association?(department)
          department.model_changes&.key?(:name)
        end

        def fetch_custom_write_params(department)
          {
            conditions: {
              tickets: ::Ticket::Search::WriteHelper.department_write_conditions(department.id),
              itil_changes: ::Change::Search::WriteHelper.department_write_conditions(department.id),
              releases: ::Release::Search::WriteHelper.department_write_conditions(department.id)
            },
            value: department.id
          }
        end
      end
    end
  end
end
