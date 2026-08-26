# frozen_string_literal: true
class Billing::Piercer
  class << self
    def call(type: , content:, options: {})
      scope_begin_rescue do
        log(type, options)
        return unless Billing::Ubx::Events::BaseValidation.new(content, type).valid?
        ubx_event_handler = "Billing::Events::#{type.titleize.tr(' ', '')}".constantize.new(content, options)
        ubx_event_handler.pre_process
        ubx_event_handler.execute
        ubx_event_handler.post_process
        ubx_event_handler.adhoc_event_callback
      end
    end

    private

    def scope_begin_rescue
      begin
         yield
      rescue => e
       Rails.logger.tagged("UBX-PIERCER-ERROR") { Rails.logger.error("Error while processing event from UBX Account_id: #{current_account.id} Error: #{e}\nMessage: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}") }
      end
    end

    def current_account
      Account.current
    end

    def log(type, options)
      Rails.logger.tagged("UBX-PIERCER") { Rails.logger.info("account_id: #{current_account.id} type: #{type}  organisation_id: #{options[:organisation_id]} subscription_id: #{options.dig(:content, :subscription, :id)} customer_id: #{options.dig(:content, :customer, :id)} transaction_id: #{options.dig(:payload, :transaction_id)}") }
    end
  end
end
