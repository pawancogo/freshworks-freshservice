# frozen_string_literal: true
require 'rails_helper'

describe Va::Handlers::FreddySuggest do

  include Ticket::TicketFieldsHelper
  include TicketHelper

  let(:condition) { RuleEngine::Condition.new(name: 'condition', operator: 'thanks_note') }
  let(:rule_hash) { { name: 'dummy', parent_type: 'reader', is_enhanced_reader_field: 'true', operator: 'thanks_note', evaluate_on: '60001' } }
  let(:handler) { Va::Handlers::FreddySuggest.new(condition, rule_hash) }
  let(:ml_config) { { product_name: 'test_product', content_type: 'application/json', request_type: 'post', url: 'http://example.com', confidence_threshold: 0.8 } }

  before do
    @evaluate_on = create_ticket(ticket_type: 'Service Request')
    allow(MlServiceConfig).to receive(:[]).with(:thank_you_detector).and_return(ml_config)
    allow(Account).to receive_message_chain(:current, :id).and_return(1)
  end

  describe '#thanks_note' do
    it 'when note body is empty returns false and logs the exit' do
      allow(@evaluate_on).to receive_message_chain(:public_notes, :last).and_return(double(body: nil))
      expect(handler.send(:thanks_note, @evaluate_on)).to eq(false)
    end

    it ' when service raises an exception rescues the exception and returns false' do
      allow(ServiceHelpers::ServiceClient).to receive(:new).and_raise('Exception')
      allow(@evaluate_on).to receive_message_chain(:public_notes, :last).and_return(double(body: 'test'))
      expect(handler.send(:thanks_note, @evaluate_on)).to eq(false)
    end

    it 'when API response meets confidence threshold and does not require reopening returns true' do
      allow(@evaluate_on).to receive_message_chain(:public_notes, :last).and_return(double(body: 'test', id: 1))
      client = double('ServiceClient', make_request: { 'confidence' => 0.9, 'reopen' => 0 }.to_json)
      allow(ServiceHelpers::ServiceClient).to receive(:new).and_return(client)
      expect(handler.send(:thanks_note, @evaluate_on)).to eq(true)
    end

    it 'when API response does not meet confidence threshold returns false' do
      allow(@evaluate_on).to receive_message_chain(:public_notes, :last).and_return(double(body: 'test', id: 1))
      client = double('ServiceClient', make_request: { 'confidence' => 0.5, 'reopen' => 0 }.to_json)
      allow(ServiceHelpers::ServiceClient).to receive(:new).and_return(client)
      expect(handler.send(:thanks_note, @evaluate_on)).to eq(false)
    end
  end

  describe '#not_a_thanks_note' do
    it 'returns the opposite of thanks_note' do
      allow(handler).to receive(:thanks_note).with(@evaluate_on).and_return(true)
      expect(handler.send(:not_a_thanks_note, @evaluate_on)).to eq(false)
    end

    it 'returns true if thanks_note returns false' do
      allow(handler).to receive(:thanks_note).with(@evaluate_on).and_return(false)
      expect(handler.send(:not_a_thanks_note, @evaluate_on)).to eq(true)
    end
  end

  describe '#matches' do
    it 'calls evaluate_rule with evaluate_on' do
      evaluate_on = double('EvaluateOn')
      expect(handler).to receive(:evaluate_rule).with(evaluate_on)
      handler.matches(evaluate_on)
    end
  end
end
