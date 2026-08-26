# frozen_string_literal: true
module Search
  module Association
    module Group
      class << self
        def update_association?(group)
          group.previous_changes&.key?(:name)
        end

        def fetch_custom_write_params(group)
          {
            conditions: {
              tickets: ::Ticket::Search::WriteHelper.group_write_conditions(group.id),
              itil_changes: ::Change::Search::WriteHelper.group_write_conditions(group.id),
              releases: ::Release::Search::WriteHelper.group_write_conditions(group.id)
            },
            value: group.id
          }
        end
      end
    end
  end
end
