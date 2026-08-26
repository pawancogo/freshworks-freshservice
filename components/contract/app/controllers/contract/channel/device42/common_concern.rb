# frozen_string_literal: true
module Contract
  module Channel
    module Device42
      module CommonConcern
        extend ActiveSupport::Concern

        included do
          skip_before_action :check_day_pass_usage_with_user_time_zone, :set_msg_id
          skip_before_action :check_privilege
          before_action :set_channel_api, prepend: true
        end

        private

        def set_channel_api
          RequestStore.store[:channel_api] = true
        end
      end
    end
  end
end
