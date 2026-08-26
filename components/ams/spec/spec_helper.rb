# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
require Rails.root.join('components/itam/spec/helpers/itam/associated_cis_test_helper')

Dir[Rails.root.join('components/ams/spec/helpers/ams/*.rb')].each do |file|
  require file
end
Dir[Rails.root.join('components/ams/spec/helpers/ams/**/*.rb')].each do |file|
  require file
end

RSpec.configure do |config|
  config.include Ams::ConfigsHelper
  config.include Ams::AlertsHelper
  config.include Ams::AccountsHelper
  config.include Ams::WorkspacesHelper

  config.before(:all) do
    @account.features.alert_management.create
    @account.reset_feature_from_cache_variable
    save_alert_config

    @routes = Ams::Engine.routes
  end

  config.after(:all) do
    @account.features.alert_management.destroy
    @account.reset_feature_from_cache_variable
    destroy_alert_config

    @routes = Rails.application.routes
  end

  # Ensure Account.current and Workspace.current are set before the above after(:all) cleanup runs.
  # The before_all rollback clears Account.current; this hook (registered last = runs first in
  # reverse order) re-sets it so that @account.features.alert_management.destroy callbacks
  # (which call Account.current.id) succeed.
  config.after(:all) do
    @account&.make_current
    Workspace.primary_workspace&.make_current
  end
end
