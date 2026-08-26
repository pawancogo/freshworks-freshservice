# frozen_string_literal: true
require 'spec_helper'
RSpec.describe SearchV2::BulkSearchIndex do
  include ::Ticket::TicketsTestHelper
  include PushToCentralHelper

  it 'should send to search service through central' do
    ticket = create_ticket
    expect_log('user_update', Account.current.id, ticket.requester.id)
    expect_log('ticket_sync_search', Account.current.id, ticket.id)
    Sidekiq::Testing.inline! { ticket.requester.update(string_uc02: 'test') }
  end

  it 'should use migration queue for central push' do
    ticket = create_ticket
    Sidekiq::Testing.fake! do
      Sidekiq::Worker.clear_all
      allow_any_instance_of(SearchV2::BulkSearchIndex).to receive(:jid).and_return('123456789')
      args = { module_type: 'tickets', attribute: 'requester', value: ticket.requester.id, use_index: nil, joins: nil, conditions: "helpdesk_tickets.requester_id = #{ticket.requester.id}" }
      described_class.new.perform(args)
      job = FreshPipe.jobs.first
      expect(job['queue']).to eq('migration_queue')
    end
  end

  describe 'custom queries' do
    it 'uses use_index and processes items for custom_query' do
      # Arrange
      batch_item = instance_double('Helpdesk::Ticket', id: 123)
      fake_relation = Class.new do
        def initialize(item)
          @item = item
        end
        def where(*)
          self
        end
        def joins(*)
          self
        end
        def use_index(*)
          self
        end
        def find_in_batches(batch_size: nil, start: nil)
          yield [@item]
        end
      end.new(batch_item)

      allow(Account.current).to receive(:tickets).and_return(fake_relation)
      expect(fake_relation).to receive(:use_index).with('primary').and_return(fake_relation)

      worker = described_class.new
      expect(worker).to receive(:send_to_search_service).with(batch_item)

      allow_any_instance_of(SearchV2::BulkSearchIndex).to receive(:should_stop_job?).and_return(false)
      args = { module_type: 'tickets', attribute: 'requester', value: 1, conditions: '1=1', joins: nil, use_index: 'primary' }
      worker.perform(args)
    end

    it 'uses use_index and processes split association for custom_split_query' do
      # Arrange item with association
      associated = instance_double('Helpdesk::Ticket', id: 456)
      split_item = instance_double('Helpdesk::TicketAdditionalData')
      allow(split_item).to receive(:ticket).and_return(associated)

      fake_relation = Class.new do
        def initialize(item)
          @item = item
        end
        def where(*)
          self
        end
        def joins(*)
          self
        end
        def preload(*)
          self
        end
        def use_index(*)
          self
        end
        def find_in_batches(batch_size: nil, start: nil)
          yield [@item]
        end
      end.new(split_item)

      # Return our fake relation when select is called on the split class
      allow(Helpdesk::TicketAdditionalData).to receive(:select).and_return(fake_relation)
      expect(fake_relation).to receive(:use_index).with('primary').and_return(fake_relation)

      worker = described_class.new
      expect(worker).to receive(:send_to_search_service).with(associated)

      allow_any_instance_of(SearchV2::BulkSearchIndex).to receive(:should_stop_job?).and_return(false)
      args = {
        split_class: 'Helpdesk::TicketAdditionalData',
        object_id_column: 'ticket_id',
        split_joins: 'ticket',
        module_type: 'tickets',
        attribute: 'requester',
        value: 1,
        conditions: '1=1',
        use_index: 'primary'
      }
      worker.perform(args)
    end
  end
end
