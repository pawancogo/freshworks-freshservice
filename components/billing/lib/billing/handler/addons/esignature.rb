# frozen_string_literal: true
module Billing::Handler::Addons
  class Esignature
    class << self
      def call(addon: , subscription:, options: {} )
        begin

          # options will have key called operation with values added -
          #  - added [addon added]
          #  - removal [addon removed]
          #  - updated [addon modified]
          #  - renewed [addon renewed]
          # eg {:operation=>:updated}

          Rails.logger.info("E-Signature Pack Billing Callback:: Addon options :: #{options.inspect} :: Addon :: #{addon.inspect}")
          quantity = fetch_quantity(options[:operation], addon)
          new_trans_count = quantity * Metering::Constants::E_SIGNATURES_PER_PACK
          Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, new_trans_count, 0)
          Metering::Helper.metering_method(:e_signature, :update_trans_count, :e_signature_used_transaction_count, 0, 0) if options[:operation] == :renewed || options[:operation] == :addition || options[:operation] == :removal
          rescue => e
            Rails.logger.tagged("E-SIGNATURE-PACK-ADDON-HANDLER-#{current_account.id}") { Rails.logger.error("Error updating esign metering for #{current_account.id} Error: #{e}\nMessage: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}") }
        end
      end

      def callback_events
        [:SUBSCRIPTION_RENEWED]
      end

      def addon_name
        :esignature
      end

      def fetch_quantity(operation, addon)
        case operation
        when :renewed
          current_account.addons_from_cache.dig(:esignature, :quantity)
        when :removal
          0
        else
          addon.try(:[], :quantity)
        end
      end

      private

      def current_account
        Account.current
      end
    end
  end
end
