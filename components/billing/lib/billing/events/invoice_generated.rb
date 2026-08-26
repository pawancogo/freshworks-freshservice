# frozen_string_literal: true
class Billing::Events::InvoiceGenerated < Billing::Events::Base
  include Billing::Helper::TransOperationsHelper
  include Billing::Helper::InvoiceHelper
  def post_process
    Rails.logger.info "Line Items :: #{content.dig(:invoice, :line_items).inspect}"
    content.dig(:invoice, :line_items).each do |line_item|
      case line_item[:entity_id]
      when current_account.plan_name.to_s, "msp_#{Ubx::Constants::FEATURE_ADDON_CBNAME[:core]}_daypass_#{current_account.currency_name.downcase}", product_daypass_addon_id(line_item[:entity_id])
        day_pass_purchase(line_item[:quantity]) if cb_day_pass_purchase_enabled? && cb_console_event?
      when Ubx::Constants::FEATURE_ADDON_CBNAME[:orchestration]
        orchestration_update
      when "#{Ubx::Constants::FEATURE_ADDON_CBNAME[:connector_app]}_#{current_account.currency_name.downcase}"
        connector_apps_update(line_item[:quantity].to_i)
      end
    end
  end

  private

  def cb_console_event?
    options.dig(:payload, :event_payload, :source) == Ubx::Constants::ADMIN_CONSOLE
  end

  def orchestration_update
    perform_trans_operation(:orchestration, :invoice_generated, subscription.dup, populate_ubx_subscription_data) if current_account.workflow_orchestration?
  end

  def day_pass_purchase(quantity)
    current_account.day_pass_config.successful_purchase(quantity, nil, :chargebee)
  end

  def populate_ubx_subscription_data
    altered_content = content.deep_dup
    altered_content[:subscription] = fetch_billing_data[:subscription]
    altered_content
  end

  def product_daypass_addon_id(entity_id)
    Ubx::Constants::PRODUCT_NAME.each do |product_name|
      daypass_addon_id = "#{product_name}_#{current_account.display_name.downcase}_daypass_#{current_account.currency_name.downcase}"
      return daypass_addon_id if daypass_addon_id == entity_id
    end
  end

  def connector_apps_update(quantity)
    integration_addon = { quantity: quantity }
    Billing::Handler::Addons::IntegrationCenter.call(addon: integration_addon, subscription: subscription, options: {operation: :added, non_recurring: true})
  end

  def cb_day_pass_purchase_enabled?
    BaseRedis.get_key(Itil::RedisKeys::CB_DAY_PASS_PURCHASE % { region: PodConfig['CURRENT_POD'] }).to_i == 1
  end
end
