# frozen_string_literal: true
module ServiceBot
  module Slack
    class ChannelName
      def initialize(params:)
        @params = params
      end

      def call
        channel_name
      end

      private

      def channel_name
        begin
          slack_channels&.find { |channel| channel['id'].to_s == @params[:group_id].to_s }&.dig('realm_channel_name')
        rescue => e
          Rails.logger.error "Error :: Fetching channel data from Freshconnect services: #{e}"
          ""
        end
      end

      def slack_channels
        ServiceBot::Actions::SlackGroups.new.call
      end
    end
  end
end
