# frozen_string_literal: true
module ServiceBot
  module Msteams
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
          msteams_channel.find { |channel| channel[:id].to_s == @params[:team_channel_id].to_s }&.dig(:realm_channel_name) if msteams_channel
        rescue => e
          Rails.logger.error "Error :: Fetching channel data from Freshconnect services: #{e}"
          ""
        end
      end

      def msteams_channel
        ServiceBot::Actions::MsteamsGroups.new(request_params).call.body.with_indifferent_access.dig(:data, :items)
      end

      def request_params
        { group_parent_id: @params[:group_parent_id], act_as: 'bot' }
      end
    end
  end
end
