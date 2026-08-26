# frozen_string_literal: true
require 'rails_helper'

describe Va::Handlers::DateTimeCustomStatus do

  let(:condition) { double('Condition', db_column: %w('created_at', 'status')) }
  let(:status_id) { FactoryBot.create(:ticket_statuses, name: 'Open_#{SecureRandom.hex(4)}').id }
  let(:value) { Ticket.priorities.keys.sample }
  let(:rule_hash) { { status_id: status_id } }
  let(:handler) { described_class.new(condition, rule_hash) }

  before do
    stub_const("Ticket", Class.new)
    allow(Ticket).to receive(:priorities).and_return({ "low" => 0, "medium" => 1, "high" => 2 })
    allow(handler).to receive(:value).and_return(value) # Mock the value
  end

  def freeze_time(&_block)
    time = Time.zone.now
    Timecop.freeze(time)
    yield
    Timecop.return
  end

  describe '#filter_query_is' do
    it 'returns the correct query and parameters' do
      expected_query = [
        "round((unix_timestamp(UTC_TIMESTAMP()) - unix_timestamp('created_at',))/3600) = ? and  'status' = ?",
        value.to_i,
        status_id
      ]
      expect(handler.send(:filter_query_is)).to eq(expected_query)
    end
  end

  describe '#filter_query_less_than' do
    it 'returns the correct query with a past timestamp' do
      freeze_time do
        expected_query = [
          "'created_at', > ? and 'status' = ?",
          value.to_i.hours.ago.to_fs(:db), # Now consistent
          status_id
        ]

        expect(handler.send(:filter_query_less_than)).to eq(expected_query)
      end
    end
  end

  describe '#filter_query_greater_than' do
    it 'returns the correct query with a past timestamp' do
      freeze_time do
        expected_query = [
          "'created_at', < ? and 'status' = ?",
          value.to_i.hours.ago.to_fs(:db), # This should now be properly initialized
          status_id

        ]
        expect(handler.send(:filter_query_greater_than)).to eq(expected_query)
      end
    end
  end

  describe '#status_id' do
    it 'returns the status_id as an integer' do
      expect(handler.send(:status_id)).to eq(status_id)
    end

    context 'when status_id is nil' do
      let(:rule_hash) { {} }

      it 'returns 0' do
        expect(handler.send(:status_id)).to eq(0)
      end
    end

    context 'when status_id is a non-numeric string' do
      let(:rule_hash) { { status_id: Faker::Lorem.word } }

      it 'returns 0' do
        expect(handler.send(:status_id)).to eq(0)
      end
    end
  end
end
