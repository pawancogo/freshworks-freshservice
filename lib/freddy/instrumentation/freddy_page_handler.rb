# frozen_string_literal: true
module Freddy
  module Instrumentation
    class FreddyPageHandler
      def initialize(params:)
        @params = params
        @user = User.current
      end

      def call
        return unless Account.current.freddy_insights_enabled?
        push_freddy_page_metric
      end

      private

      def push_freddy_page_metric
        VirtualAgent::Metrics.new(type: :freddy_page, params: {event_type: @params[:event_type]}, source: :freshservice).call
      end
    end
  end
end
