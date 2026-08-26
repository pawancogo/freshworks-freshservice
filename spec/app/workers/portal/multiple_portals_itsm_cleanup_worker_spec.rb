# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal::MultiplePortalsItsmCleanupWorker, type: :worker do
  describe 'sidekiq options' do
    it 'uses the portals_cleanup queue' do
      expect(described_class.get_sidekiq_options['queue']).to eq :portals_cleanup
    end

    it 'retries up to 3 times' do
      expect(described_class.get_sidekiq_options['retry']).to eq 3
    end
  end

  describe '#perform' do
    let(:worker) { described_class.new }
    let(:account) { instance_double(Account, id: 1) }
    let(:main_portal) { instance_double(Portal, id: 10) }
    let(:args) { {} }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(worker).to receive(:set_current_user)
      allow(User).to receive(:reset_current_user)
    end

    context 'when no main portal exists' do
      before do
        allow(account).to receive(:main_portal_from_cache).and_return(nil)
      end

      it 'skips deletion and resets current user' do
        expect(worker).not_to receive(:delete_secondary_portals)
        worker.perform(args)
        expect(User).to have_received(:reset_current_user)
      end
    end

    context 'when main portal exists' do
      let(:portals_relation) { double('portals relation') }
      let(:secondary_portals_relation) { double('secondary portals') }

      before do
        allow(account).to receive(:main_portal_from_cache).and_return(main_portal)
        allow(account).to receive(:portals).and_return(portals_relation)
        allow(portals_relation).to receive(:exclude_main_portal).and_return(secondary_portals_relation)
      end

      it 'destroys all secondary portals and resets current user' do
        first_portal = instance_double(Portal, id: 20)
        second_portal = instance_double(Portal, id: 30)
        allow(secondary_portals_relation).to receive(:each).and_yield(first_portal).and_yield(second_portal)
        allow(first_portal).to receive(:destroy)
        allow(second_portal).to receive(:destroy)

        worker.perform(args)

        expect(first_portal).to have_received(:destroy)
        expect(second_portal).to have_received(:destroy)
        expect(User).to have_received(:reset_current_user)
      end
    end

    context 'when an error occurs outside delete_secondary_portals' do
      before do
        allow(account).to receive(:main_portal_from_cache).and_raise(StandardError, 'cache failure')
      end

      it 'logs the error, re-raises, and still resets current user' do
        expect(Rails.logger).to receive(:error).with(/Cleanup worker failed for account 1: cache failure/)
        expect(User).to receive(:reset_current_user)
        expect { worker.perform(args) }.to raise_error(StandardError, 'cache failure')
      end
    end
  end

  describe '#delete_secondary_portals' do
    let(:worker) { described_class.new }
    let(:account) { instance_double(Account, id: 1) }
    let(:portals_relation) { double('portals relation') }
    let(:secondary_portals_relation) { double('secondary portals') }

    before do
      allow(account).to receive(:portals).and_return(portals_relation)
      allow(portals_relation).to receive(:exclude_main_portal).and_return(secondary_portals_relation)
    end

    context 'when all portals are destroyed successfully' do
      it 'does not raise' do
        portal = instance_double(Portal, id: 20)
        allow(secondary_portals_relation).to receive(:each).and_yield(portal)
        allow(portal).to receive(:destroy)

        expect { worker.send(:delete_secondary_portals, account) }.not_to raise_error
      end
    end

    context 'when one portal fails to destroy' do
      it 'attempts all portals and raises the first error' do
        first_portal = instance_double(Portal, id: 20)
        failing_portal = instance_double(Portal, id: 30)
        third_portal = instance_double(Portal, id: 40)
        error = StandardError.new('destroy failed')
        allow(error).to receive(:backtrace).and_return([])

        allow(secondary_portals_relation).to receive(:each)
          .and_yield(first_portal).and_yield(failing_portal).and_yield(third_portal)
        allow(first_portal).to receive(:destroy)
        allow(failing_portal).to receive(:destroy).and_raise(error)
        allow(third_portal).to receive(:destroy)

        expect(Rails.logger).to receive(:error).with(/error destroying portal 30/)
        expect { worker.send(:delete_secondary_portals, account) }.to raise_error(error)
        expect(first_portal).to have_received(:destroy)
        expect(third_portal).to have_received(:destroy)
      end
    end

    context 'when multiple portals fail to destroy' do
      it 'attempts all portals and raises the first error' do
        first_portal = instance_double(Portal, id: 20)
        second_portal = instance_double(Portal, id: 30)
        first_error = StandardError.new('first failure')
        second_error = StandardError.new('second failure')
        allow(first_error).to receive(:backtrace).and_return([])
        allow(second_error).to receive(:backtrace).and_return([])

        allow(secondary_portals_relation).to receive(:each)
          .and_yield(first_portal).and_yield(second_portal)
        allow(first_portal).to receive(:destroy).and_raise(first_error)
        allow(second_portal).to receive(:destroy).and_raise(second_error)

        expect(Rails.logger).to receive(:error).with(/error destroying portal 20/).ordered
        expect(Rails.logger).to receive(:error).with(/error destroying portal 30/).ordered
        expect { worker.send(:delete_secondary_portals, account) }.to raise_error(first_error)
      end
    end

    context 'when there are no secondary portals' do
      it 'does not raise' do
        allow(secondary_portals_relation).to receive(:each)
        expect { worker.send(:delete_secondary_portals, account) }.not_to raise_error
      end
    end
  end
end
