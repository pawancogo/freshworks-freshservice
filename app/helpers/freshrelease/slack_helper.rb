# frozen_string_literal: true

module Freshrelease
  module SlackHelper
    def init_slack_channel_list
      @is_collaboration_enabled = User.current.access_new_gen_pm? && Account.current.installed_app_data(:service_bot_slack).present?
      channels = @is_collaboration_enabled ? IntegrationServices::Services::Freshrelease::SlackResource.new.slack_channels : []
      @channels_data = []
      channels.each do |channel|
        @channels_data.push({
                              id: channel['id'],
                              text: channel['realm_channel_name'],
                              channel_type: channel['type']
                            }) unless channel['is_archived']
      end
    end
  end
end
