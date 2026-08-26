# frozen_string_literal: true
module Software
  module Channel
    module Device42
      module CommonConcern
        extend ActiveSupport::Concern

        included do
          skip_before_action :check_day_pass_usage_with_user_time_zone, :set_msg_id
          skip_before_action :check_privilege
          before_action :set_channel_api, prepend: true
          before_action :set_discovery_author
        end

        private

        def set_channel_api
          RequestStore.store[:channel_api] = true
        end

        def set_discovery_author
          RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::DEVICE_42_AUTHOR]
        end

        def async_api_response(request_id)
          full_url = engine_url_for
          full_url.slice!(url_for(only_path: true))
          {
            job_id: request_id,
            href: "#{full_url}/api/channel/device42/jobs/#{request_id}"
          }
        end
      end
    end
  end
end
