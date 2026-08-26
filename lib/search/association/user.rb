# frozen_string_literal: true
module Search
  module Association
    module User
      class << self
        MODEL_CHANGES_ES_ASSOCIATION_ATTRIBUTES = %i(name string_uc02 location_id vip_user).freeze

        def update_association?(user)
          changes = user.previous_changes.presence || user.all_changes
          MODEL_CHANGES_ES_ASSOCIATION_ATTRIBUTES.any? { |prop| changes.key?(prop) }
        end

        def fetch_custom_write_params(user)
          changes = user.previous_changes.presence || user.all_changes
          {
            conditions: {
              tickets: ::Ticket::Search::WriteHelper.user_write_conditions(user.id, changes),
              itil_changes: ::Change::Search::WriteHelper.user_write_conditions(user.id, changes),
              releases: ::Release::Search::WriteHelper.user_write_conditions(user.id, changes)
            },
            value: user.id
          }
        end
      end
    end
  end
end
