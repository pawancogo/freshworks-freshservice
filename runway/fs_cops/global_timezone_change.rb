# frozen_string_literal: true

module RuboCop
  module Cop
    class GlobalTimezoneChange < RuboCop::Cop::Base
      MSG = "Avoid changing timezone directly as it leaks state to other specs" 

      def_node_matcher :global_timezone_change?, <<~PATTERN
        (send (const nil? :Time) :zone= ...)
      PATTERN

      def on_send(node)
        add_offense(node) if global_timezone_change?(node)
      end
    end
  end
end
