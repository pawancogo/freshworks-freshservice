# frozen_string_literal: true
class Billing::Events::Base
  attr_reader :content, :options
  include Billing::Helper::EventsHelper
  include ::Ubx::Constants

  def initialize(content, options)
    @content = content
    @options = options
    @old_subscription = subscription.dup
    @subscription_data = subscription_info(content.dig(:subscription), content.dig(:customer))
  end

  def pre_process
    # This method is being overridden in necessary events. So, left empty.
  end

  def execute
    # This method is being overridden in necessary events. So, left empty.
  end

  def post_process
    # This method is being overridden in necessary events. So, left empty.
  end

  def adhoc_event_optional_args
    # This method is being overridden in necessary events. So, left empty.
  end

  def adhoc_event_callback
    Rails.logger.info("Adhoc event callback for #{options[:type]}")
    account_addons = Account.current.addons
    return if account_addons.empty?
    EVENT_ADDON_HANDLER_MAP[options[:type].to_sym].each do |k, handler_class|
      Rails.logger.info("Processing for addon: #{k}")
      addon = account_addons.select { |addon| k == addon.name.parameterize('_').to_sym }.first
      optional_args = adhoc_event_optional_args || {}
      handler_class.call(addon: addon, subscription: current_account.subscription, options: optional_args[k]) if addon
    end
  end

  private

  def current_account
    @current_account ||= Account.current
  end

  def subscription
    @subscription ||= current_account.subscription
  end
end
