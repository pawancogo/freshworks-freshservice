# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ChromeDeviceUpdater, type: :worker do
  include AccountHelper
  setup :activate_authlogic

  let(:account) { create_test_account }
  let(:google_account) { double('GoogleAccount', id: 1) }
  let(:google_accounts_collection) { double('GoogleAccountsCollection') }
  let(:chrome_discovery_instance) { double('ChromeOsDiscovery') }

  before do
    account.make_current
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:google_accounts).and_return(google_accounts_collection)
    allow(google_accounts_collection).to receive(:find_by).and_return(google_account)

    # Mock google_account methods
    allow(google_account).to receive(:last_sync_status).and_return({ status: :success })
    allow(google_account).to receive(:last_sync_status=)
    allow(google_account).to receive(:save).and_return(true)
    allow(google_account).to receive(:last_sync_time=)

    # Mock Integrations::GoogleAccount.find_all_installed_google_accounts
    allow(Integrations::GoogleAccount).to receive(:find_all_installed_google_accounts)
      .with(account.id, Integrations::Constants::APP_NAMES[:"chrome-connector"])
      .and_return([google_account])

    # Mock Integrations::ChromeOsDiscovery
    allow(Integrations::ChromeOsDiscovery).to receive(:new).and_return(chrome_discovery_instance)
    allow(chrome_discovery_instance).to receive(:retrieve_pageToken).and_return(nil)
    allow(chrome_discovery_instance).to receive(:fetch).and_return({ status: 200, next_page_token: nil })

    # Mock SidekiqWorker
    allow(SidekiqWorker).to receive(:enqueue)
  end

  describe '#perform' do
    context 'when testing ChromeOsDiscovery initialization (line 15)' do
      it 'creates ChromeOsDiscovery instance with google_account' do
        args = { account_id: account.id }

        expect(Integrations::ChromeOsDiscovery).to receive(:new).with(google_account).and_return(chrome_discovery_instance)

        described_class.new.perform(args)
      end
    end
  end
end
