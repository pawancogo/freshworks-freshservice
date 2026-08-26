# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Ticket::TranslationUx::CentralSync, type: :service do
  describe '.dup_text_tc04' do
    it 'returns {} for nil text_tc04 and deep-dups otherwise' do
      sl_nil = instance_double(Helpdesk::SchemaLessTicket, text_tc04: nil)
      expect(described_class.dup_text_tc04(sl_nil)).to eq({})

      inner = { nested: { k: 1 } }
      sl = instance_double(Helpdesk::SchemaLessTicket, text_tc04: { root: inner })
      dup = described_class.dup_text_tc04(sl)
      dup[:root][:nested][:k] = 99
      expect(sl.text_tc04[:root][:nested][:k]).to eq(1)
    end
  end

  describe '.push!' do
    it 'sets schema_less_ticket delta and push_to_central_v2, merging existing @central_changes when present' do
      ticket = instance_double(Helpdesk::Ticket)
      old_h = { a: 1 }
      new_h = { a: 2 }
      allow(ticket).to receive(:instance_variable_get).with(:@central_changes).and_return(nil)
      allow(ticket).to receive(:instance_variable_set)
      allow(ticket).to receive(:send).with(:push_to_central_v2)

      described_class.push!(ticket: ticket, old_text_tc04: old_h, new_text_tc04: new_h)

      expect(ticket).to have_received(:instance_variable_set).with(
        :@central_changes,
        { schema_less_ticket: [old_h, new_h] }
      )
      expect(ticket).to have_received(:send).with(:push_to_central_v2)

      ticket2 = instance_double(Helpdesk::Ticket)
      existing = { other_key: [1, 2] }
      allow(ticket2).to receive(:instance_variable_get).with(:@central_changes).and_return(existing)
      allow(ticket2).to receive(:instance_variable_set)
      allow(ticket2).to receive(:send).with(:push_to_central_v2)

      described_class.push!(ticket: ticket2, old_text_tc04: { x: 1 }, new_text_tc04: { x: 2 })

      expect(ticket2).to have_received(:instance_variable_set).with(
        :@central_changes,
        existing.merge(schema_less_ticket: [{ x: 1 }, { x: 2 }])
      )
    end
  end
end
