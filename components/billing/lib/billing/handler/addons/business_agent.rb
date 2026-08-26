# frozen_string_literal: true
module Billing::Handler::Addons
  class BusinessAgent
    class << self
      def call(addon: , subscription:, options: {} )
        begin
          Account.current.full_time_business_agents.find_each { |business_agent| business_agent.update(license_type: Agent.license_types['it_agent'], occasional: true ) }
        rescue => e
          Rails.logger.tagged("BUSINESS-AGENT-ADDON-HANDLER-#{Account.current.id}") { Rails.logger.error("Error converting business agent to IT agent for #{Account.current.id} Error: #{e}\nMessage: #{e&.message}\nBacktrace:\n#{e&.backtrace&.join("\n")}") }
        end
      end
    end
  end
end
