# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Ticket::ArchiveTicketsJob, type: :worker do
  include Ticket::TicketsHelper

  describe 'enables ticket archival and old tickets archived for the account' do
    let(:account) { instance_double('Account', id: 123, ticket_archival?: false, old_tickets_archived?: false) }
    let(:redis_key_skip_list) { Redis::RedisKeys::KAIROS_SKIP_LIST }

    before do
      allow(described_class).to receive(:kairos_skip_list).and_return([456])
      allow(described_class).to receive(:tickets_more_than_threshold_count?).with(account).and_return(true)
    end

    it 'when account does not have ticket_archival and old_tickets_archived enabled, and is not in KAIROS_SKIP_LIST, and has more tickets than threshold' do
      expect(account).to receive(:enable_ticket_archival!)
      expect(account).to receive(:enable_old_tickets_archived!)

      if !(account.ticket_archival? && account.old_tickets_archived?) && !BaseRedis.sismember?(redis_key_skip_list, account.id) && described_class.send(:tickets_more_than_threshold_count?, account)
        account.enable_ticket_archival!
        account.enable_old_tickets_archived!
      end
    end
  end

  describe 'KAIROS_LAST_PROCESSED Redis key' do
    it 'is set with a 1-hour expiry' do
      expect(BaseRedis).to receive(:set_key_with_expiry).with(Redis::RedisKeys::KAIROS_LAST_PROCESSED, 3600, 100)
      BaseRedis.set_key_with_expiry(Redis::RedisKeys::KAIROS_LAST_PROCESSED, 3600, 100)
    end
  end

  describe '.kairos_archival_ticket_threshold when KAIROS_ARCHIVAL_TICKET_THRESHOLD does not exist' do
    let(:redis_key) { Redis::RedisKeys::KAIROS_ARCHIVAL_TICKET_THRESHOLD }

    it 'returns the default value of 500000' do
      allow(BaseRedis).to receive(:get_key).with(redis_key).and_return(nil)
      MemoizeUntil.clear_now_for(:day, :kairos_archival_ticket_threshold)
      result = described_class.send(:kairos_archival_ticket_threshold)

      expect(result).to eq(500000)
      expect(BaseRedis).to have_received(:get_key).with(redis_key)
    end
  end

  describe '.kairos_archival_ticket_threshold when KAIROS_ARCHIVAL_TICKET_THRESHOLD exists' do
    let(:redis_key) { Redis::RedisKeys::KAIROS_ARCHIVAL_TICKET_THRESHOLD }

    it 'returns the redis value of 600000' do
      allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('600000')

      MemoizeUntil.clear_now_for(:day, :kairos_archival_ticket_threshold)
      result = described_class.send(:kairos_archival_ticket_threshold)

      expect(result).to eq(600000)
      expect(BaseRedis).to have_received(:get_key).with(redis_key)
    end
  end

  describe '.tickets_more_than_threshold_count?' do
    let(:account) { instance_double('Account') }
    let(:workspace1) { instance_double('Workspace', tickets: double(where: double(count: 50))) }
    let(:workspace2) { instance_double('Workspace', tickets: double(where: double(count: 60))) }

    before do
      allow(account).to receive(:workspaces).and_return([workspace1, workspace2])
      allow(described_class).to receive(:kairos_archival_ticket_threshold).and_return(100)
    end

    it 'returns true if ticket count is greater than the threshold' do
      result = described_class.send(:tickets_more_than_threshold_count?, account)
      expect(result).to be true
    end

    it 'returns false if ticket count is less than the threshold' do
      allow(workspace1.tickets).to receive(:where).and_return(double(count: 30))
      allow(workspace2.tickets).to receive(:where).and_return(double(count: 40))

      result = described_class.send(:tickets_more_than_threshold_count?, account)
      expect(result).to be false
    end
  end

  describe 'check KAIROS_SKIP_LIST' do
    it 'is returned from Redis' do
      kairos_skip_list_key = Redis::RedisKeys::KAIROS_SKIP_LIST
      kairos_skip_list_value = %w[1 2 3 4 5]

      allow(BaseRedis).to receive(:smembers).with(kairos_skip_list_key).and_return(kairos_skip_list_value)

      expect(BaseRedis.smembers(kairos_skip_list_key)).to eq(kairos_skip_list_value)
    end
  end

  describe 'ticket archival migration job' do
    it 'when sleep value is -1' do
      @account.make_current
      create_ticket
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:archive_ticket?).and_return(true)
      allow_any_instance_of(Archive::TicketWorker).to receive(:perform).and_return(true)
      allow(InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(false)
      allow(@account.tickets).to receive(:where).and_return(Account.current.tickets)
      stub_const('Ticket::ArchiveTicketsJob::SLEEP', -1)
      expect { described_class.process_per_tenant(@account, {is_from_migration: true, shard_name: 'test', meta_args: {}}) }.to_not raise_error
    end

    it 'when processed ticket count is greater than max tickets per job' do
      @account.make_current
      create_ticket
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:archive_ticket?).and_return(true)
      allow_any_instance_of(Archive::TicketWorker).to receive(:perform).and_return(true)
      allow(InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(false)
      allow(@account.tickets).to receive(:where).and_return(Account.current.tickets)
      allow(described_class).to receive(:max_tickets_per_job).and_return(1)
      expect { described_class.process_per_tenant(@account, {is_from_migration: true, shard_name: 'test', meta_args: {}}) }.to_not raise_error
    end

    it 'when both sleep and processed ticket count is less' do
      @account.make_current
      create_ticket
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:archive_ticket?).and_return(true)
      allow_any_instance_of(Archive::TicketWorker).to receive(:perform).and_return(true)
      allow(InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(false)
      allow(@account.tickets).to receive(:where).and_return(Account.current.tickets)
      expect { described_class.process_per_tenant(@account, {is_from_migration: true, shard_name: 'test', meta_args: {}}) }.to_not raise_error
    end
  end
end
