# frozen_string_literal: true

module Communication
  module Channels
    class BaseService < ApplicationService
      def initialize(communication, message: nil)
        @communication = communication
      end

      delegate :communication_channels, to: :communication

      attr_reader :communication, :message
    end
  end
end
