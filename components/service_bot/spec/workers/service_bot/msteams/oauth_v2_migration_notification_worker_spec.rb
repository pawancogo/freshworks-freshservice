# frozen_string_literal: true
require 'spec_helper'
describe ServiceBot::Msteams::OauthV2MigrationNotificationWorker do
  it 'calls ServiceBot::Msteams::NotifyUpgradeToAdmins' do
    expect_any_instance_of(ServiceBot::Msteams::NotifyUpgradeToAdmins).to receive(:call).once
    ServiceBot::Msteams::OauthV2MigrationNotificationWorker.new.perform({ })
  end
end
