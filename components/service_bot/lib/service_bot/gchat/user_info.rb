# frozen_string_literal: true

module ServiceBot
  module Gchat
    class UserInfo
      def initialize(params:)
        @params = params
      end

      def call
        response
      end

      private

      def response
        user_response = get_user_info_from_channel
        return {} if user_response.blank?
        build_response(user_response)
      end

      def get_user_info_from_channel
        ServiceBot::Actions::ChannelUser.new(params: @params).call
      end

      def build_response(user_response)
        gchat_user_info = user_response.with_indifferent_access.dig(:data, :item, :realms, :gchat)
        return {} if gchat_user_info.blank?
        {
          user_image: gchat_user_info[:profile_image_url],
          user_handle: "<users/#{gchat_user_info[:realm_user_id]}>"
        }
      end
    end
  end
end
