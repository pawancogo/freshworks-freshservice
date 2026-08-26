# frozen_string_literal: true

module Freddy
  module Central
    class CopilotFeatureHandlerFactory
      HANDLERS_MODULE = 'Freddy::Central::CopilotFeatureHandlers'
      LOG_PREFIX = '[CopilotFeatureHandlerFactory]'

      def self.handler_class(handler_key)
        short = CopilotFeatureHandlerRegistry::HANDLER_CLASS_NAMES[handler_key.to_sym]
        return if short.blank?

        "#{HANDLERS_MODULE}::#{short}".safe_constantize
      end

      def self.build(handler_key, account: Account.current)
        klass = handler_class(handler_key)
        raise ArgumentError, "#{LOG_PREFIX} unknown copilot feature handler: #{handler_key.inspect}" if klass.nil?

        klass.new(account: account)
      end
    end
  end
end
