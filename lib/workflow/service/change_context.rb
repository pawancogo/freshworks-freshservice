# frozen_string_literal: true

module Workflow
  module Service
    class ChangeContext < IterationContextBase
      def initialize(attrs = {}, key = nil)
        super(attrs, key)
      end

      def to_liquid
        @liquid_drop ||= ChangeContextDrop.new(self)
      end

      def group_id
        @group&.id
      end

      def owner_id
        @agent&.id
      end

      def multi_select_fields(value)
        return nil if @multi_select_values.blank?
        if @multi_select_values.respond_to?(value[:name])
          @multi_select_values.safe_send(value[:name])
        else
          nil
        end
      end

      def lookup_fields(value)
        return nil if @lookup_field_values.blank?
        if @lookup_field_values.respond_to?(value[:name])
          @lookup_field_values.safe_send(value[:name])
        else
          nil
        end
      end
    end
  end
end
