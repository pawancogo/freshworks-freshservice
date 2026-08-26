# frozen_string_literal: true

module ServiceBot
  module Requests
    class ChannelMessage < ServiceBot::Request
      include ServiceBot::MessageHelper

      def process_req
        process_request(@params)
      end
    end
  end
end
