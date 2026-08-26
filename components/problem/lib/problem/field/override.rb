# frozen_string_literal: true
module Problem
  module Field
    class Override < ::FormService::Field::Override
      def second_level_field
        return unless @record
        @record.second_level_field
      end

      def third_level_field
        return unless @record
        @record.third_level_field
      end
    end
  end
end
