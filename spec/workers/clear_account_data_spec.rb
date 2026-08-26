# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ClearAccountData do
  setup :activate_authlogic

  class SampleClass
    include FreshdeskCore::Model
  end

  it { is_expected.to be_processed_in :purge_data }

  context '#perform' do
    it 'should be delete the account' do
      subscription = @account.subscription
      subscription.state = 'suspended'
      subscription.save!
      allow(DeletedCustomers).to receive(:find_by).and_return(nil)
      allow(Rails.env).to receive(:production?).and_return(true)
      allow(CloudAdapter::Storage).to receive(:batch_delete).and_return(@account)
      allow(described_class).to receive(:perform_destroy).and_return nil
      expect(GlobalSidekiqWorker).to receive(:enqueue).at_least(1)
      result = described_class.new.perform({ account_id: @account.id})
      expect(result).to eq nil
    end

    it 'delete account if account enabled ubx' do
      subscription = @account.subscription
      subscription.state = 'active'
      subscription.save!
      account_additional_settings = @account.account_additional_settings
      account_additional_settings.additional_settings.merge({'ubx': true})
      account_additional_settings.save
      allow(Rails.env).to receive(:production?).and_return(true)
      deleted_customers = DeletedCustomers.new({full_domain: @account.full_domain, account_id: 0, account_info: {}, status: 0})
      allow(DeletedCustomers).to receive(:find_by).and_return(deleted_customers)
      addon_hash = {subscription: OpenStruct.new({addons: [OpenStruct.new({"id": 'itil_modules_v3', "quantity": 2, "unit_price": 2000})] }), status: 'cancelled'}
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_subscription).and_return({'subscription': {'status': 'cancelled'}})
      allow(CloudAdapter::Storage).to receive(:batch_delete).and_return(@account)
      allow(described_class).to receive(:perform_destroy).and_return nil
      allow_any_instance_of(Account).to receive(:remove_account_cancel_revertible_key).and_return nil
      result = described_class.new.perform({ account_id: @account.id})
      expect(result).to eq nil
    end

    it 'should raise exception account deletion' do
      allow_any_instance_of(FeatureManagement::AccountSyncService).to receive(:call)
      subscription = @account.subscription
      subscription.state = 'suspended'
      subscription.save!
      @account.itil_attachments.create!({content_file_name: 'test/sample.pdf', content_content_type: 'application/pdf', content_file_size: 667069, content_updated_at: 1599235727, attachable_type: 'Helpdesk::Note', account_id: @account.id })
      deleted_customers = DeletedCustomers.new({full_domain: @account.full_domain, account_id: 0, account_info: {}, status: 0})
      allow(DeletedCustomers).to receive(:find_by).and_return(deleted_customers)
      allow_any_instance_of(Account).to receive(:ubx?).and_return true
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_subscription).and_return({subscription: {status: 'cancelled'}}.with_indifferent_access)
      allow(CloudWrapper::Storage).to receive(:find_with_prefix).and_raise(Aws::Xml::Parser::ParsingError.new('Malformed XML response', nil, {}))
      expect(Rails.logger).to receive(:info).at_least(:once)
      described_class.new.perform({ account_id: @account.id})
      @account.subscription.state = 'suspended'
      subscription.save!
    end

    it 'should raise exception account deletion when raise exception on deleting helpdesk_attachments' do
      allow_any_instance_of(FeatureManagement::AccountSyncService).to receive(:call)
      subscription = @account.subscription
      subscription.state = 'suspended'
      subscription.save!
      @account.attachments.create!({content_file_name: 'test/sample.pdf', content_content_type: 'application/pdf', content_file_size: 667069, content_updated_at: 1599235727, attachable_type: 'Helpdesk::Note', account_id: @account.id })
      deleted_customers = DeletedCustomers.new({full_domain: @account.full_domain, account_id: 0, account_info: {}, status: 0})
      allow(DeletedCustomers).to receive(:find_by).and_return(deleted_customers)
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_subscription).and_return({subscription: {status: 'cancelled'}}.with_indifferent_access)
      allow_any_instance_of(FreshdeskCore::Model).to receive(:clear_doc_signature_requests).and_return(nil)
      allow(CloudWrapper::Storage).to receive(:find_with_prefix).and_raise(Aws::Xml::Parser::ParsingError.new('Malformed XML response', nil, {}))
      expect(Rails.logger).to receive(:info).at_least(:once)
      described_class.new.perform({ account_id: @account.id})
      @account.subscription.state = 'suspended'
      subscription.save!
    end

    it 'should not delete account when state is not suspended' do
      allow_any_instance_of(FeatureManagement::AccountSyncService).to receive(:call)
      subscription = @account.subscription
      subscription.state = 'active'
      subscription.save!
      deleted_customers = DeletedCustomers.new({full_domain: @account.reload.full_domain, account_id: 0, account_info: {}, status: 0})
      allow(DeletedCustomers).to receive(:find_by).and_return(deleted_customers)
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_subscription).and_return(nil)
      described_class.new.perform({ account_id: @account.reload.id})
      expect(@account.account_cancel_revertible_key_exists?).to eq(false)
    end
  end

end
