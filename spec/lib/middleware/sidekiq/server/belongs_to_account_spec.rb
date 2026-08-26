# frozen_string_literal: true
require 'spec_helper'

describe Middleware::Sidekiq::Server::BelongsToAccount do
  let(:worker) { double('Worker') }
  let(:queue) { 'default' }
  let(:msg) { { 'account_id' => 1, 'portal_id' => 2, 'class' => 'TestWorker', 'jid' => '12345', 'args' => [{}] } }
  let(:account_id) { 1 }
  let(:portal_id) { 42 }
  let(:redis_pool) { double('RedisPool') }

  subject { described_class.new }

  before do
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    portal = @account.portals.first
    portal.portal_url = 'fs.com'
    portal.save!
  end

  describe '#call' do
    context 'when SidekiqBlacklist.shoryuken_enabled? returns true' do
      before do
        allow(::SidekiqBlacklist).to receive(:shoryuken_enabled?).and_return(true)
        allow(::Shoryuken::LoadBalancedWorker).to receive(:enqueue)
      end

      it 'enqueues the job to Shoryuken' do
        subject.call(worker, msg, queue) { nil }
        expect(::Shoryuken::LoadBalancedWorker).to have_received(:enqueue).with(msg)
      end
    end
    context 'when SidekiqBlacklist.shoryuken_enabled? returns false' do
      before do
        allow(::SidekiqBlacklist).to receive(:shoryuken_enabled?).and_return(false)
        allow(::Shoryuken::LoadBalancedWorker).to receive(:enqueue)
      end

      it 'yields to the block' do
        expect { |b| subject.call(worker, msg, queue, &b) }.to yield_control
      end
    end
    context 'when any exception in sidekiq blacklist or shoryuken logic then rescue block and return to yield' do
      before do
        allow(::SidekiqBlacklist).to receive(:shoryuken_enabled?).and_raise(StandardError)
        allow(Rails.logger).to receive(:error)
      end

      it 'yields to the block' do
        expect { |b| subject.call(worker, msg, queue, &b) }.to yield_control
        expect(Rails.logger).to have_received(:error)
      end
    end
  end
end
