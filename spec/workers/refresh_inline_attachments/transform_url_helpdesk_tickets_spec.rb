# frozen_string_literal: true
require 'spec_helper'

RSpec.describe RefreshInlineAttachments::TransformUrlHelpdeskTickets, type: :worker do
  let(:args) { { old_domain: 'old.example.com', account_id: 1 } }
  let(:sidekiq_worker) { double('SidekiqWorker') }
  let(:description) { 'old.example.com  //img:old.example.com <img src=https://old.example.com/inline/attachment?token=eyJ0eXA>' }

  before do
    # Enable testing with Sidekiq, allowing jobs to be enqueued in memory.
    Sidekiq::Testing.fake! do

      ticket_attrs = FactoryBot.build(:ticket, account_id: @account.id).attributes.compact
      ticket_attrs['created_at'] = Time.current
      ticket_attrs['updated_at'] = Time.current
      Helpdesk::Ticket.upsert_all([ticket_attrs])
      test_ticket = Helpdesk::Ticket.find_by(
        account_id: @account.id,
        status: ticket_attrs['status'],
        priority: ticket_attrs['priority']
      )

      ticket_body_attrs = FactoryBot.build(:ticket_body, description: description, description_html: description, ticket_id: test_ticket.id).attributes.compact
      ticket_body_attrs['created_at'] = Time.current
      ticket_body_attrs['updated_at'] = Time.current
      Helpdesk::TicketBody.upsert_all([ticket_body_attrs])

      note_attrs = FactoryBot.build(:helpdesk_note, notable_id: test_ticket.id).attributes.compact
      note_attrs['created_at'] = Time.current
      note_attrs['updated_at'] = Time.current
      Helpdesk::Note.upsert_all([note_attrs])
      test_note = Helpdesk::Note.find_by(
        notable_id: test_ticket.id,
        account_id: @account.id
      )

      note_body_attrs = {
        body_html: description,
        full_text_html: description,
        account_id: @account.id,
        note_id: test_note.id,
        created_at: Time.current,
        updated_at: Time.current
      }
      Helpdesk::NoteBody.upsert_all([note_body_attrs])
      allow(SidekiqWorker).to receive(:enqueue)
      allow(Rails.logger).to receive(:info)
    end
  end

  describe '#perform' do
    context 'when the job is successful' do
      it 'updates the helpdesk notes and enqueues next worker' do
        # Perform the job
        described_class.new.perform(args)

        # Ensure the next job was enqueued
        expect(SidekiqWorker).to have_received(:enqueue).with(RefreshInlineAttachments::TransformUrlCatalogRequestedItemAdditionalValues, args)
      end
    end

    context 'when an error occurs' do
      before do
        # Simulate an error during the job
        allow(Account.current.tickets).to receive(:includes).and_raise(StandardError, 'Something went wrong')
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 'logs the error and notifies NewRelic' do
        # Perform the job and expect it to raise an error
        expect { described_class.new.perform(args) }.to raise_error(StandardError, 'Something went wrong')

        # Check if the error was logged correctly
        expect(Rails.logger).to have_received(:info).with(/Error in refreshing URL of inline attachment for RefreshInlineAttachments::TransformUrlHelpdeskTickets/)

        # Check if NewRelic error notification was triggered
        expect(NewRelic::Agent).to have_received(:notice_error).with(kind_of(StandardError), hash_including(:account_id))
      end
    end

    context 'when processing tickets with nil values' do
      let(:ticket) { FactoryBot.build(:ticket) }
      let(:note) { FactoryBot.build(:helpdesk_note, ticket: ticket) }
      let(:tickets_relation) { double('ActiveRecord::Relation') }

      before do
        allow(Account.current.tickets).to receive(:includes).and_return(tickets_relation)
        allow(tickets_relation).to receive(:find_in_batches).and_yield([ticket])
      end

      context 'when ticket_body is nil' do
        before do
          allow(ticket).to receive(:ticket_body).and_return(nil)
          allow(ticket).to receive(:notes).and_return([])
        end

        it 'processes without error' do
          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end

      context 'when ticket_body.description_html is nil' do
        before do
          ticket_body = double('ticket_body')
          allow(ticket_body).to receive(:description_html).and_return(nil)
          allow(ticket).to receive(:ticket_body).and_return(ticket_body)
          allow(ticket).to receive(:notes).and_return([])
        end

        it 'processes without error' do
          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end

      context 'when note_body is nil' do
        before do
          allow(note).to receive(:note_body).and_return(nil)
          allow(ticket).to receive(:notes).and_return([note])
        end

        it 'processes without error' do
          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end

      context 'when note_body.body_html and full_text_html are nil' do
        before do
          note_body = double('note_body')
          allow(note_body).to receive(:body_html).and_return(nil)
          allow(note_body).to receive(:full_text_html).and_return(nil)
          allow(note).to receive(:note_body).and_return(note_body)
          allow(ticket).to receive(:notes).and_return([note])
        end

        it 'processes without error' do
          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end
    end
  end

  describe '#next_worker' do
    it 'returns TransformUrlCatalogRequestedItemAdditionalValues as the next worker' do
      worker = described_class.new
      expect(worker.send(:next_worker)).to eq(RefreshInlineAttachments::TransformUrlCatalogRequestedItemAdditionalValues)
    end
  end

  describe '.sidekiq_retry_handler' do
    let(:msg) { { 'account_id' => 1, 'args' => [{ 'account_id' => 1, 'old_domain' => 'old.domain' }] } }
    let(:excep) { StandardError.new('Retry exhausted') }

    it 'handles retries and enqueues the next job' do
      # Mock the Sharding and Account interaction
      allow(Sharding).to receive(:select_shard_of).and_yield
      allow(Account).to receive(:fetch_by_id).with(1).and_return(double('Account', make_current: true))

      # Mock the SidekiqWorker.enqueue method
      expect(SidekiqWorker).to receive(:enqueue).with(RefreshInlineAttachments::TransformUrlCatalogRequestedItemAdditionalValues, msg['args'][0])

      # Call the retry handler
      described_class.sidekiq_retry_handler(msg, excep)
      described_class.sidekiq_retries_exhausted_block.call(msg, excep)
    end
  end
end
