# frozen_string_literal: true

module RuboCop
  module Cop
    class SidekiqScheduledSetFinder < Cop
      MSG = 'Avoid using Schedule Jobs in Sidekiq which has enqueued time more than 15 mins. Use Kairos instead of sidekiq scheduled set in this case'.freeze

      def on_send(node)
        receiver, method_name, *_args = *node
        if receiver&.const_name&.to_s&.include?('SidekiqWorker') && method_name&.to_s&.include?("enqueue_")
          if _args[0]&.method_name&.to_s == "from_now"
            add_offense(node, location: :expression, message: MSG) if check_offense(_args[0].receiver.child_nodes[0]&.value, _args[0].receiver&.method_name&.to_s)
          else
            add_offense(node, location: :expression, message: MSG) if check_offense(_args[0].receiver&.value, _args[0].method_name&.to_s)
          end
        end
      end

      private

      def check_offense(value, unit)
        case unit
        when 'day', 'days'
          return (value * 60 * 60) > 15
        when 'hour', 'hours'
          return (value * 60) > 15
        when 'minute', 'minutes'
          return value > 15
        when 'second', 'seconds'
          return value > 900
        end
        return false
      end
    end
  end
end