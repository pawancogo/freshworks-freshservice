# frozen_string_literal: true

module Ticket
  module TranslationUx
    # Shared helpers for persisting schema_less_ticket (text_tc04) deltas and pushing to central (RTS).
    module CentralSync
      extend self

      def dup_text_tc04(schema_less)
        (schema_less.text_tc04 || {}).deep_dup
      end

      def push!(ticket:, old_text_tc04:, new_text_tc04:)
        changes = ticket.instance_variable_get(:@central_changes) || {}
        changes[:schema_less_ticket] = [old_text_tc04, new_text_tc04]
        ticket.instance_variable_set(:@central_changes, changes)
        ticket.send(:push_to_central_v2)
      end
    end
  end
end
