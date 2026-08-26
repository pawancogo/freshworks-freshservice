# frozen_string_literal: true
module FormService
  module Field
    class Override
      def initialize(record:)
        @record = record
      end

      def id
        @record.try(:id)
      end

      def choices
        Array(@record.try(:choices))
      end
    end
  end
end
