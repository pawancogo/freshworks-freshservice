# frozen_string_literal: true

module ServiceBot
  module Services
    class RequestHandler
      include ServiceBot::Constants

      attr_accessor :response_type

      def initialize(params)
        @request, @response_type = case params['event']
                                   when TASK_MODULE
                                     [ServiceBot::Requests::TaskModule.new(params), :json]
                                   when MESSAGE_EXTENSIONS
                                     [ServiceBot::Requests::MessageExtensions.new(params), :json]
                                   else
                                     [ServiceBot::Requests::ChannelMessage.new(params), :channel]
                                   end
      end

      def execute
        @request.process_req
      end
    end
  end
end
