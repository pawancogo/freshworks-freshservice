# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::TaskManagement::ChecklistableHandlers::BaseHandler, type: :unit do
  let(:event) { 'some_event' }
  let(:payload) { { 'model_properties' => {} } }

  describe '#call' do
    # +BaseHandler#call+ only dispatches when the subclass defines
    # +handle_<event>+. Using +described_class+ directly would never match
    # (respond_to? is false); this anonymous subclass provides a real method
    # to exercise the dispatch path.
    let(:handler_subclass) do
      Class.new(described_class) do
        attr_reader :dispatched

        private

        def handle_some_event
          @dispatched = true
        end
      end
    end

    it 'dispatches to the +handle_<event>+ method when defined on the subclass' do
      handler = handler_subclass.new(event: 'some_event', payload: payload)
      expect(handler).to receive(:send).with('handle_some_event').and_call_original
      handler.call
      expect(handler.dispatched).to be true
    end

    it 'is a no-op when the derived handler method is not defined' do
      handler = described_class.new(event: 'nonexistent_event', payload: payload)
      expect { handler.call }.not_to raise_error
    end
  end

  describe '#checklistable_id' do
    it 'extracts checklistable_id from payload model_properties' do
      payload_with_id = {
        'model_properties' => { 'checklistable_id' => '42' }
      }
      handler = described_class.new(event: event, payload: payload_with_id)
      expect(handler.send(:checklistable_id)).to eq('42')
    end

    it 'returns nil when checklistable_id is absent (dig, not fetch)' do
      handler = described_class.new(event: event, payload: { 'model_properties' => {} })
      expect(handler.send(:checklistable_id)).to be_nil
    end
  end

  describe '#checklistable_type' do
    it 'extracts checklistable_type from payload model_properties' do
      payload_with_type = {
        'model_properties' => { 'checklistable_type' => 'catalog_item' }
      }
      handler = described_class.new(event: event, payload: payload_with_type)
      expect(handler.send(:checklistable_type)).to eq('catalog_item')
    end
  end

  describe '#workspace_id' do
    it 'extracts workspace_id from payload model_properties' do
      payload_with_ws = {
        'model_properties' => { 'workspace_id' => 77 }
      }
      handler = described_class.new(event: event, payload: payload_with_ws)
      expect(handler.send(:workspace_id)).to eq(77)
    end

    it 'returns nil when workspace_id is absent (dig, not fetch)' do
      handler = described_class.new(event: event, payload: { 'model_properties' => {} })
      expect(handler.send(:workspace_id)).to be_nil
    end

    it 'returns nil when model_properties key is missing entirely' do
      handler = described_class.new(event: event, payload: {})
      expect(handler.send(:workspace_id)).to be_nil
    end
  end

  describe '#actor_id' do
    it 'extracts actor id from payload' do
      handler = described_class.new(event: event, payload: { 'actor' => { 'id' => 123 } })
      expect(handler.send(:actor_id)).to eq(123)
    end

    it 'returns nil when actor is absent' do
      handler = described_class.new(event: event, payload: {})
      expect(handler.send(:actor_id)).to be_nil
    end
  end

  describe '#model_changes' do
    it 'returns model_changes from payload changes' do
      payload_with_changes = {
        'model_properties' => {},
        'changes' => { 'model_changes' => { 'field' => %w[old new] } }
      }
      handler = described_class.new(event: event, payload: payload_with_changes)
      expect(handler.send(:model_changes)).to eq({ 'field' => %w[old new] })
    end

    it 'returns empty hash when changes are absent' do
      handler = described_class.new(event: event, payload: { 'model_properties' => {} })
      expect(handler.send(:model_changes)).to eq({})
    end
  end
end
