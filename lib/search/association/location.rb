# frozen_string_literal: true
module Search
  module Association
    module Location
      class << self
        def update_association?(location)
          location.model_changes&.key?(:name)
        end

        def fetch_custom_write_params(location)
          {
            conditions: {
              tickets: ::Ticket::Search::WriteHelper.location_write_conditions(location.id),
              itil_changes: ::Change::Search::WriteHelper.location_write_conditions(location.id)
            },
            value: location.id
          }
        end
      end
    end
  end
end
