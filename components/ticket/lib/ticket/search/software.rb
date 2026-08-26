# frozen_string_literal: true
module Ticket
  module Search
    module Software
      class << self
        MODEL_CHANGES_ES_ASSOCIATION_ATTRIBUTES = %i(application_type user_id)

        def update_association?(software)
          software.previous_changes && MODEL_CHANGES_ES_ASSOCIATION_ATTRIBUTES.any? { |prop| software.previous_changes.key?(prop) }
        end

        def fetch_custom_write_params(software)
          { conditions: { tickets: { software: "(cmdb_requests.item_id = #{software.id} AND cmdb_requests.item_type = 2)" }}, value: software.id }
        end
      end
    end
  end
end
