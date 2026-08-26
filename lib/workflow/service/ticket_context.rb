# frozen_string_literal: true

module Workflow
  module Service
    # TicketContext dynamically assigns attributes from a hash.
    # If a value is a hash, it is recursively wrapped as a TicketContext object.
    class TicketContext < IterationContextBase
      def initialize(attrs = {}, key = nil)
        super(attrs, key)
      end

      def to_liquid
        @liquid_drop ||= TicketContextDrop.new(self)
      end

      def responder_id
        @agent&.id
      end

      def group_id
        @group&.id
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
