# frozen_string_literal: true
require 'spec_helper'

describe Itil::UpdateSubscription do
  setup :activate_authlogic

  it { is_expected.to be_processed_in :update_subscription }

  describe 'Update Subscription TC-61807568' do
    it 'should enqueue job suspend unblock mailboxes when account suspended' do
      queue = Sidekiq::Queue.new('heavyjob_poller')
      initial_size = queue.select { |job| job['class'].eql?('SuspendUnblockMailboxes') }.size
      Sidekiq::Testing.disable! do
        Itil::UpdateSubscription.new.perform({ account_id: @account.id, state_changes: %w(active suspended) })
        jobs = queue.select { |job| job['class'].eql?('SuspendUnblockMailboxes') }
        expect(jobs.size - initial_size).to eq(1)
        assert_equal 'suspend', jobs.first['args'].first['action']
      end
    end

    it 'should enqueue job suspend unblock mailboxes when account reactivated' do
      queue = Sidekiq::Queue.new('heavyjob_poller')
      initial_size = queue.select { |job| job['class'].eql?('SuspendUnblockMailboxes') }.size
      Sidekiq::Testing.disable! do
        Itil::UpdateSubscription.new.perform({ account_id: @account.id, state_changes: %w(suspended active) })
        jobs = queue.select { |job| job['class'].eql?('SuspendUnblockMailboxes') }
        expect(jobs.size - initial_size).to eq(1)
        assert_equal 'unblock', jobs.first['args'].first['action']
      end
    end

    it 'should not call OCS worker to update status to Active when account subscription is active and feature is absent' do
      queue = Sidekiq::Queue.new('lightweight_low')
      initial_size = queue.select { |job| job['class'].eql?('Ocs::Worker::UpdateAccount') }.size
      Sidekiq::Testing.disable! do
        allow_any_instance_of(Account).to receive(:oncall_scheduling_enabled?).and_return(false)
        Itil::UpdateSubscription.new.perform({ account_id: @account.id, state_changes: %w(suspended active) })
        jobs = queue.select { |job| job['class'].eql?('Ocs::Worker::UpdateAccount') }
        expect(jobs.size - initial_size).to eq(0)
      end
    end

    it 'should rest portal cache' do
      queue = Sidekiq::Queue.new('lightweight_low')
      initial_size = queue.select { |job| job['class'].eql?('Ocs::Worker::UpdateAccount') }.size
      Sidekiq::Testing.disable! do
        allow_any_instance_of(Account).to receive(:oncall_scheduling_enabled?).and_return(false)
        response = Itil::UpdateSubscription.new.perform({ account_id: @account.id, state_changes: %w(suspended active), reset_portal_cache?: true })
        jobs = queue.select { |job| job['class'].eql?('Ocs::Worker::UpdateAccount') }
        expect(jobs.size - initial_size).to eq(0)
        expect(response).to eq(1)
      end
    end
  end
end
