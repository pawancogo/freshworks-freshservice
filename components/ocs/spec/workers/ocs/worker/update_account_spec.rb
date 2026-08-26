# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Ocs::Worker::UpdateAccount, type: :worker do
  let(:product_subdomain) { "#{Faker::Internet.domain_word}.status.fs.com" }
  let(:helpdesk_name) { Faker::Lorem.word }
  let(:product_account_id) { Faker::Number.number(digits: 2) }
  let(:product_name) { Faker::Lorem.word }
  describe '#perform' do
    context 'when valid arguments are provided' do
      it 'updates account in OCS' do
        args = { product_subdomain: product_subdomain, helpdesk_name: helpdesk_name, product_account_id: product_account_id, product_name: product_name }
        allow(Oncall::Api::Account).to receive(:update).with(args).and_return(true)
        expect(Oncall::Api::Account).to receive(:update).with(args)
        described_class.new.perform(args)
      end

      it 'deletes current_user_id from args' do
        args = { product_subdomain: product_subdomain, helpdesk_name: helpdesk_name, product_account_id: product_account_id, product_name: product_name, current_user_id: 456 }
        allow(Oncall::Api::Account).to receive(:update).with(args.except(:current_user_id)).and_return(true)
        expect(Oncall::Api::Account).to receive(:update).with(args.except(:current_user_id))
        described_class.new.perform(args)
      end
    end
  end

  describe '.enqueue' do
    it 'enqueues the worker only if oncall_scheduling_enabled? is true' do
      allow(Account.current).to receive(:oncall_scheduling_enabled?).and_return(false)
      expect(SidekiqWorker).not_to receive(:enqueue)
      described_class.enqueue
    end

    it 'enqueues the worker with correct arguments if oncall_scheduling_enabled? is true' do
      allow(Account.current).to receive(:oncall_scheduling_enabled?).and_return(true)
      allow(Account.current).to receive(:full_domain).and_return(product_subdomain)
      allow(Account.current).to receive(:portal_name).and_return(helpdesk_name)
      allow(Account.current).to receive(:id).and_return(product_account_id)
      allow(Account.current).to receive(:system_user_from_cache).and_return(double(id: 123))
      expect(SidekiqWorker).to receive(:enqueue).with(described_class, {
        product_subdomain: product_subdomain,
        helpdesk_name: helpdesk_name,
        product_account_id: product_account_id,
        product_name: Oncall::Config.product_name,
        system_user_id: 123
      })
      described_class.enqueue
    end

    it 'enqueues the worker with correct arguments if oncall_scheduling_enabled? is true with system user null' do
      allow(Account.current).to receive(:oncall_scheduling_enabled?).and_return(true)
      allow(Account.current).to receive(:full_domain).and_return(product_subdomain)
      allow(Account.current).to receive(:portal_name).and_return(helpdesk_name)
      allow(Account.current).to receive(:id).and_return(product_account_id)
      allow(Account.current).to receive(:system_user_from_cache).and_return(nil)
      expect(SidekiqWorker).to receive(:enqueue).with(described_class, {
        product_subdomain: product_subdomain,
        helpdesk_name: helpdesk_name,
        product_account_id: product_account_id,
        product_name: Oncall::Config.product_name,
        system_user_id: nil
      })
      described_class.enqueue
    end
  end

  describe '.update_status' do
    it 'enqueues the worker with status and account_id arguments' do
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(described_class, {
        status: 'active',
        product_account_id: product_account_id,
        product_name: Oncall::Config.product_name
      })
      described_class.update_status(product_account_id, 'active')
    end
  end
end
