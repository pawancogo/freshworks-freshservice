# frozen_string_literal: true
require_relative '../../../spec/spec_helper'
require_relative 'support/ubx_events_helper'
require_relative 'support/subscription_trials_helper'
Dir[Rails.root.join('components/billing/spec/support/**/*.rb')].each do |file|
  require file
end

RSpec.configure do |config|
  config.include UbxEventsHelper
  config.include SubscriptionTrialsHelper

  config.before(:all) do
    @routes = Billing::Engine.routes
    # Clear if you don't need ubx to be enabled in your spec.
  end

  config.after(:all) do
    @routes = Rails.application.routes
    @account = Account.fetch_by_id(@account.id) if @account
  end
end
