# frozen_string_literal: true

module InstanceManagement
  module Exceptions
    class CustomRetryException < StandardError
      def initialize(message = 'Import retry logic triggered.')
        super(message)
      end
    end
  end
end
