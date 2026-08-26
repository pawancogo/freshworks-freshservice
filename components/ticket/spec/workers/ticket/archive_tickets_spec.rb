# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Ticket::ArchiveTickets, type: :worker do
  let(:worker) { described_class.new }
  let(:redis_key_for_ticket_archival) { Redis::RedisKeys::GLOBAL_FLAG_FOR_TICKET_ARCHIVAL }
  let(:redis_key_for_kairos_last_processed) { Redis::RedisKeys::KAIROS_LAST_PROCESSED }

  before do
    allow(BaseRedis).to receive(:get_key).with(redis_key_for_ticket_archival).and_return(global_flag)
    allow(BaseRedis).to receive(:key_exists?).with(redis_key_for_kairos_last_processed).and_return(key_exists)
  end

  describe '#perform' do
    let(:args) { {} }

    context 'when GLOBAL_FLAG_FOR_TICKET_ARCHIVAL is nil' do
      let(:global_flag) { nil }
      let(:key_exists) { false }

      it 'does not call MigrationTemplates.process' do
        expect(MigrationTemplates).not_to receive(:process)
        worker.perform(args)
      end
    end

    context 'when the KAIROS_LAST_PROCESSED exists in Redis' do
      let(:global_flag) { 'some_value' }
      let(:key_exists) { true }

      it 'job returns without enqueuing Archive Tickets job' do
        expect(MigrationTemplates).not_to receive(:process)
        expect(Rails.logger).to receive(:info).with('Kairos Ticket::ArchiveTicketsJob already running, hence not enqueuing another one')
        worker.perform(args)
      end
    end

    context 'when GLOBAL_FLAG_FOR_TICKET_ARCHIVAL is present and KAIROS_LAST_PROCESSED key does not exist' do
      let(:global_flag) { 'some_value' }
      let(:key_exists) { false }

      it 'calls MigrationTemplates.process with the correct parameters' do
        expect(MigrationTemplates).to receive(:process).with('job_for_all_shards', {
          klass: 'Ticket::ArchiveTicketsJob',
          set_queue: :archive_tickets,
          retry: 3,
          raise_exception: true
        })
        worker.perform(args)
      end
    end
  end
end
