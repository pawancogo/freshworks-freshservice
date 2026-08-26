# frozen_string_literal: true
require_relative '../../spec_helper'

module Asset
  class MarketplaceDiscoverySpec
    describe Workers::CloudSync::InitiatePoller, type: :worker do
      let(:args) { { some: 'args' } }
      let(:worker) { described_class.new }

      before do
        allow(worker).to receive(:queue_attributes).and_return({ 'ApproximateNumberOfMessages' => '10' })
        allow(worker).to receive(:pollers_count).and_return(2)
      end

      it 'enqueues the correct number of pollers' do
        worker.perform(args)
      end
    end
    describe Asset::MarketplaceAppsDiscovery::MessageHandler, type: :worker do
      include Asset::MkpDiscoverySpecHelper
      before do
        @account.config_items.delete_all
      end

      context 'Marketplace Asset Discovery Should able to' do

        it 'create asset if all the values are available' do
          payload = common_payload(get_ci_type_fields, false, SecureRandom.hex, true, true)
          Sidekiq::Testing.inline! do
            allow(CloudAdapter::Storage).to receive(:read).and_return(payload.to_json)
            Asset::MarketplaceAppsDiscovery::MessageHandler.perform_async({ account_id: Account.current.id, msg_path: 'testpath' })
          end
          @account.config_items.reload
          expect(@account.config_items.count).to be_eql(1)
        end

        it 'not create asset if name is not given' do
          payload = common_payload(get_ci_type_fields, true, SecureRandom.hex)
          Sidekiq::Testing.inline! do
            allow(CloudAdapter::Storage).to receive(:read).and_return(payload.to_json)
            Asset::MarketplaceAppsDiscovery::MessageHandler.perform_async({ account_id: Account.current.id, msg_path: 'testpath' })
          end
          @account.config_items.reload
          expect(@account.config_items.count).to be_eql(0)
        end
        it 'not create asset if serial number is not given' do
          payload = common_payload(get_ci_type_fields, false, nil)
          Sidekiq::Testing.inline! do
            allow(CloudAdapter::Storage).to receive(:read).and_return(payload.to_json)
            Asset::MarketplaceAppsDiscovery::MessageHandler.perform_async({ account_id: Account.current.id, msg_path: 'testpath' })
          end
          expect(@account.config_items.count).to be_eql(0)
        end
        it 'should update the existing asset' do
          # creation of asset
          serial_number = SecureRandom.hex
          payload = common_payload(get_ci_type_fields, false, serial_number)
          Sidekiq::Testing.inline! do
            allow(CloudAdapter::Storage).to receive(:read).and_return(payload.to_json)
            Asset::MarketplaceAppsDiscovery::MessageHandler.perform_async({ account_id: Account.current.id, msg_path: 'testpath' })
          end
          # update asset
          update_payload = common_payload(get_ci_type_fields, false, serial_number)
          Sidekiq::Testing.inline! do
            allow(CloudAdapter::Storage).to receive(:read).and_return(update_payload.to_json)
            Asset::MarketplaceAppsDiscovery::MessageHandler.perform_async({ account_id: Account.current.id, msg_path: 'testpath' })
          end
          @account.config_items.reload
          expect(@account.config_items.count).to be_eql(1)
        end
        it 'should create an asset even if user is not sent' do
          payload = common_payload(get_ci_type_fields, false, SecureRandom.hex, true, true)
          payload[:payload][0][0][:data].delete(:user_id)
          Sidekiq::Testing.inline! do
            allow(CloudAdapter::Storage).to receive(:read).and_return(payload.to_json)
            Asset::MarketplaceAppsDiscovery::MessageHandler.perform_async({ account_id: Account.current.id, msg_path: 'testpath' })
          end
          @account.config_items.reload
          expect(@account.config_items.count).to be_eql(1)
        end
        it 'should update an asset even if user is not sent' do
          # creation of asset
          serial_number = SecureRandom.hex
          payload = common_payload(get_ci_type_fields, false, serial_number)
          Sidekiq::Testing.inline! do
            allow(CloudAdapter::Storage).to receive(:read).and_return(payload.to_json)
            Asset::MarketplaceAppsDiscovery::MessageHandler.perform_async({ account_id: Account.current.id, msg_path: 'testpath' })
          end
          # update asset
          update_payload = common_payload(get_ci_type_fields, false, serial_number)
          update_payload[:payload][0][0][:data].delete(:user_id)
          Sidekiq::Testing.inline! do
            allow(CloudAdapter::Storage).to receive(:read).and_return(update_payload.to_json)
            Asset::MarketplaceAppsDiscovery::MessageHandler.perform_async({ account_id: Account.current.id, msg_path: 'testpath' })
          end
          @account.config_items.reload
          expect(@account.config_items.count).to be_eql(1)
        end
        it 'should update an asset even if user is not sent' do
          # creation of asset
          serial_number = SecureRandom.hex
          payload = common_payload(get_ci_type_fields, false, serial_number)
          payload[:payload][0][0][:data].delete(:user_id)
          Sidekiq::Testing.inline! do
            allow(CloudAdapter::Storage).to receive(:read).and_return(payload.to_json)
            Asset::MarketplaceAppsDiscovery::MessageHandler.perform_async({ account_id: Account.current.id, msg_path: 'testpath' })
          end
          # update asset
          update_payload = common_payload(get_ci_type_fields, false, serial_number, false, true)
          update_payload[:payload][0][0][:data].delete(:user_id)
          Sidekiq::Testing.inline! do
            allow(CloudAdapter::Storage).to receive(:read).and_return(update_payload.to_json)
            Asset::MarketplaceAppsDiscovery::MessageHandler.perform_async({ account_id: Account.current.id, msg_path: 'testpath' })
          end
          @account.config_items.reload
          expect(@account.config_items.count).to be_eql(1)
        end
        it 'should update an asset even if user is not sent and state is set' do
          # creation of asset
          serial_number = SecureRandom.hex
          payload = common_payload(get_ci_type_fields, false, serial_number, false, true)
          Sidekiq::Testing.inline! do
            allow(CloudAdapter::Storage).to receive(:read).and_return(payload.to_json)
            Asset::MarketplaceAppsDiscovery::MessageHandler.perform_async({ account_id: Account.current.id, msg_path: 'testpath' })
          end
          # update asset
          update_payload = common_payload(get_ci_type_fields, false, serial_number, false, true)
          Sidekiq::Testing.inline! do
            allow(CloudAdapter::Storage).to receive(:read).and_return(update_payload.to_json)
            Asset::MarketplaceAppsDiscovery::MessageHandler.perform_async({ account_id: Account.current.id, msg_path: 'testpath' })
          end
          @account.config_items.reload
          expect(@account.config_items.count).to be_eql(1)
        end
      end
    end
  end
end
