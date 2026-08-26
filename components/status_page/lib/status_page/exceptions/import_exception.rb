# frozen_string_literal: true

module StatusPage
  module Exceptions
    class ImportException < StandardError
      def initialize(error_message, module_type = nil)
        message = module_type ? "#{module_type} - #{error_message}" : error_message
        super(message)
      end
    end
  end
end
