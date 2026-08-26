# frozen_string_literal: true
module Itil
  module Search
    module Status
      class << self
        def update_association?(itil_status)
          itil_status.model_changes&.key?(:name)
        end

        def fetch_custom_write_params(itil_status)
          {
            conditions: {
              itil_changes: {
                change_status: "itil_changes.status = #{itil_status.status_id}"
              },
              releases: {
                release_status: "itil_releases.status = #{itil_status.status_id}"
              }
            },
            value: itil_status.status_id
          }
        end
      end
    end
  end
end
