# frozen_string_literal: true
module Utils
  module Utf8
    class SequenceValidation
      attr_reader :description, :error

      def initialize(description:, return_error_string: nil)
        @description = description.to_s
        @error = nil
        @error_string = return_error_string
      end

      def validate?
        begin
          return true if description.blank? # the ArgumentError (invalid byte sequence in UTF-8) will get raised in blank itself if it is a invalid utf8 sequence
          description.force_encoding('UTF-8').valid_encoding? ? true : (mark_error; false)
        rescue Encoding::UndefinedConversionError, ArgumentError
          mark_error
          false
        end
      end

      private

      def mark_error
        @error = @error_string || "invalid byte sequence"
      end
    end
  end
end
