# frozen_string_literal: true
module Change
  module Search
    module ChangeWindow
      class << self
        def update_association?(change_window)
          change_window.previous_changes&.key?(:name)
        end

        def fetch_custom_write_params(change_window)
          {
            conditions: {
              itil_changes: {
                change_window: "itil_changes.change_window_id = #{change_window.id}"
              }
            },
            value: change_window.id
          }
        end
      end
    end
  end
end
