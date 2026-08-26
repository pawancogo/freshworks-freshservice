# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AuditLog::Transformers::EnhancedLevelAgreement, type: :helper do
  let(:dummy_class) do
    Class.new do
      include AuditLog::Transformers::EnhancedLevelAgreement

      attr_accessor :humanized_changes, :evaluate_on, :translated_keys

      def initialize
        @humanized_changes = []
        @evaluate_on = 'ticket'
        @translated_keys = {}
      end

      def t(key, options = {})
        case key
        when 'update.deleted'
          "Deleted from #{options[:module]}"
        when 'create.new_condition_set'
          "#{options[:label]} #{options[:operator]} #{options[:condition]}"
        when 'create.condition_with_no_value'
          "#{options[:label]} #{options[:operator]}"
        when 'create.added'
          "Added to #{options[:module]}"
        else
          "translated_#{key}"
        end
      end

      def translated_label(key)
        @translated_keys[key] || key.to_s.humanize
      end

      def translate_default_field_values(value, key, context)
        "translated_#{value}_#{key}_#{context}"
      end

      def match_type_changes(match_type)
        "Match type changed to #{match_type}"
      end

      # Mock the set_evaluate_on_entity method that's expected to exist
      def set_evaluate_on_entity(value)
        # Mock implementation
      end
    end
  end

  let(:transformer) { dummy_class.new }
  let(:va_constants) { class_double('Va::Constants') }

  before do
    stub_const('Va::Constants', va_constants)
    allow(va_constants).to receive(:operator_list).and_return({
      'is' => 'Is',
      'is_not' => 'Is Not',
      'includes' => 'Includes',
      'excludes' => 'Excludes',
      is: 'Is',
      is_not: 'Is Not',
      includes: 'Includes',
      excludes: 'Excludes'
    })
  end

  describe '#condition_changes_v2' do
    let(:state_change) do
      {
        'subject' => [
          {
            operator: %w[is is],
            value: %w[old_value new_value],
            evaluate_on: 'ticket'
          }
        ],
        'source' => [
          {
            operator: %w[includes includes],
            value: [['old_source'], ['new_source']],
            evaluate_on: 'ticket'
          }
        ]
      }
    end

    it 'processes each key-value pair in state_change' do
      transformer.condition_changes_v2(state_change, :conditions)

      expect(transformer.humanized_changes).to have(2).items
    end

    it 'adds humanized changes to the array' do
      transformer.condition_changes_v2(state_change, :conditions)

      expect(transformer.humanized_changes).to have(2).items
      expect(transformer.humanized_changes.first).to include('<div>')
      expect(transformer.humanized_changes.first).to include('</div>')
    end

    context 'when operator is not present' do
      let(:state_change) do
        {
          'subject' => [
            {
              operator: [],
              value: %w[old_value new_value],
              evaluate_on: 'ticket'
            }
          ]
        }
      end

      it 'does not add changes when operator is empty' do
        allow(transformer).to receive(:enhanced_condition_value_v2)

        transformer.condition_changes_v2(state_change, :conditions)

        expect(transformer.humanized_changes).to be_empty
        expect(transformer).not_to have_received(:enhanced_condition_value_v2)
      end
    end
  end

  describe '#enhanced_condition_value_v2' do
    let(:key) { 'subject' }
    let(:value) do
      {
        operator: %w[is is_not],
        value: %w[old_value new_value],
        evaluate_on: 'ticket'
      }
    end

    before do
      allow(transformer).to receive(:translate_value_for_context).with('old_value', 'subject', :conditions).and_return('Old Subject')
      allow(transformer).to receive(:translate_value_for_context).with('new_value', 'subject', :conditions).and_return('New Subject')
    end

    it 'calls translate_value_for_context for both old and new values' do
      transformer.enhanced_condition_value_v2(key, value, :conditions)

      expect(transformer).to have_received(:translate_value_for_context).with('old_value', 'subject', :conditions)
      expect(transformer).to have_received(:translate_value_for_context).with('new_value', 'subject', :conditions)
    end

    it 'calls enhanced_translated_value with correct parameters' do
      allow(transformer).to receive(:enhanced_translated_value)

      transformer.enhanced_condition_value_v2(key, value, :conditions)

      expect(transformer).to have_received(:enhanced_translated_value).with(
        'is',
        'is not',
        'subject',
        'Old Subject',
        'New Subject'
      )
    end

    context 'when actual_value is nil' do
      let(:value) do
        {
          operator: %w[is is_not],
          value: nil,
          evaluate_on: 'ticket'
        }
      end

      it 'does not call translate_value_for_context' do
        allow(transformer).to receive(:translate_value_for_context)
        allow(transformer).to receive(:enhanced_translated_value)

        transformer.enhanced_condition_value_v2(key, value, :conditions)

        expect(transformer).not_to have_received(:translate_value_for_context)
        expect(transformer).to have_received(:enhanced_translated_value).with(
          'is',
          'is not',
          'subject',
          nil,
          nil
        )
      end
    end

    context 'when actual_value elements are nil' do
      let(:value) do
        {
          operator: %w[is is_not],
          value: [nil, 'new_value'],
          evaluate_on: 'ticket'
        }
      end

      it 'handles nil values correctly' do
        allow(transformer).to receive(:translate_value_for_context).with('new_value', 'subject', :conditions).and_return('New Subject')
        allow(transformer).to receive(:enhanced_translated_value)

        transformer.enhanced_condition_value_v2(key, value, :conditions)

        expect(transformer).to have_received(:translate_value_for_context).with('new_value', 'subject', :conditions)
        expect(transformer).to have_received(:enhanced_translated_value).with(
          'is',
          'is not',
          'subject',
          nil,
          'New Subject'
        )
      end
    end
  end

  describe '#translate_value_for_context' do
    context 'when transformer responds to translate_user_field_values' do
      before do
        allow(transformer).to receive(:translate_user_field_values).with('test_value', 'test_key').and_return('User Field Value')
      end

      it 'calls translate_user_field_values for user field context' do
        result = transformer.send(:translate_value_for_context, 'test_value', 'test_key', :requester_field_conditions)

        expect(result).to eq('User Field Value')
        expect(transformer).to have_received(:translate_user_field_values).with('test_value', 'test_key')
      end
    end

    context 'when transformer does not respond to translate_user_field_values' do
      let(:transformer_without_user_fields) do
        Class.new do
          include AuditLog::Transformers::EnhancedLevelAgreement
          include AuditLog::Transformers::BaseLevelAgreement

          attr_accessor :evaluate_on

          def initialize
            @evaluate_on = 'ticket'
          end

          def translate_default_field_values(value, key, context)
            "translated_#{value}_#{key}_#{context}"
          end
        end.new
      end

      it 'calls translate_default_field_values for regular condition context' do
        result = transformer_without_user_fields.send(:translate_value_for_context, 'test_value', 'test_key', :conditions)

        expect(result).to eq('translated_test_value_test_key_ticket')
      end
    end
  end

  describe '#enhanced_translated_value' do
    let(:old_operator) { 'is' }
    let(:new_operator) { 'is_not' }
    let(:key) { 'subject' }
    let(:old_value) { 'Old Subject' }
    let(:new_value) { 'New Subject' }

    context 'when both old and new operators are present' do
      context 'when both old and new values are present' do
        it 'returns combined message for both old and new conditions' do
          result = transformer.send(:enhanced_translated_value, old_operator, new_operator, key, old_value, new_value)

          expect(result).to include('Deleted from Ticket')
          expect(result).to include('Added to Ticket')
          expect(result).to include('Subject is Old Subject')
          expect(result).to include('Subject is_not New Subject')
        end
      end

      context 'when old value is present but new value is nil' do
        let(:new_value) { nil }

        it 'returns message for old condition with value and new condition without value' do
          result = transformer.send(:enhanced_translated_value, old_operator, new_operator, key, old_value, new_value)

          expect(result).to include('Deleted from Ticket')
          expect(result).to include('Added to Ticket')
          expect(result).to include('Subject is Old Subject')
          expect(result).to include('Subject is_not')
        end
      end

      context 'when old value is nil but new value is present' do
        let(:old_value) { nil }

        it 'returns message for old condition without value and new condition with value' do
          result = transformer.send(:enhanced_translated_value, old_operator, new_operator, key, old_value, new_value)

          expect(result).to include('Deleted from Ticket')
          expect(result).to include('Added to Ticket')
          expect(result).to include('Subject is')
          expect(result).to include('Subject is_not New Subject')
        end
      end

      context 'when both old and new values are nil' do
        let(:old_value) { nil }
        let(:new_value) { nil }

        it 'returns message for both conditions without values' do
          result = transformer.send(:enhanced_translated_value, old_operator, new_operator, key, old_value, new_value)

          expect(result).to include('Deleted from Ticket')
          expect(result).to include('Added to Ticket')
          expect(result).to include('Subject is')
          expect(result).to include('Subject is_not')
        end
      end
    end

    context 'when only old operator is present' do
      let(:new_operator) { nil }

      context 'when old value is present' do
        it 'returns message only for old condition with value' do
          result = transformer.send(:enhanced_translated_value, old_operator, new_operator, key, old_value, new_value)

          expect(result).to include('Deleted from Ticket')
          expect(result).to include('Subject is Old Subject')
          expect(result).not_to include('Added to Ticket')
        end
      end

      context 'when old value is nil' do
        let(:old_value) { nil }

        it 'returns message only for old condition without value' do
          result = transformer.send(:enhanced_translated_value, old_operator, new_operator, key, old_value, new_value)

          expect(result).to include('Deleted from Ticket')
          expect(result).to include('Subject is')
          expect(result).not_to include('Added to Ticket')
        end
      end
    end

    context 'when only new operator is present' do
      let(:old_operator) { nil }

      context 'when new value is present' do
        it 'returns message only for new condition with value' do
          result = transformer.send(:enhanced_translated_value, old_operator, new_operator, key, old_value, new_value)

          expect(result).not_to include('Deleted from Ticket')
          expect(result).to include('Added to Ticket')
          expect(result).to include('Subject is_not New Subject')
        end
      end

      context 'when new value is nil' do
        let(:new_value) { nil }

        it 'returns message only for new condition without value' do
          result = transformer.send(:enhanced_translated_value, old_operator, new_operator, key, old_value, new_value)

          expect(result).not_to include('Deleted from Ticket')
          expect(result).to include('Added to Ticket')
          expect(result).to include('Subject is_not')
        end
      end
    end

    context 'when neither operator is present' do
      let(:old_operator) { nil }
      let(:new_operator) { nil }

      it 'returns empty string' do
        result = transformer.send(:enhanced_translated_value, old_operator, new_operator, key, old_value, new_value)

        expect(result).to eq('')
      end
    end
  end

  describe 'integration scenarios' do
    context 'when processing complex condition changes' do
      let(:state_change) do
        {
          'subject' => [
            {
              operator: %w[is is_not],
              value: %w[Bug Report Feature Request],
              evaluate_on: 'ticket'
            }
          ],
          'priority' => [
            {
              operator: %w[is is],
              value: %w[High Medium],
              evaluate_on: 'ticket'
            }
          ]
        }
      end

      before do
        allow(transformer).to receive(:set_evaluate_on_entity)
        allow(transformer).to receive(:translate_value_for_context).with('Bug Report', 'subject', :conditions).and_return('Bug Report')
        allow(transformer).to receive(:translate_value_for_context).with('Feature Request', 'subject', :conditions).and_return('Feature Request')
        allow(transformer).to receive(:translate_value_for_context).with('High', 'priority', :conditions).and_return('High')
        allow(transformer).to receive(:translate_value_for_context).with('Medium', 'priority', :conditions).and_return('Medium')
      end

      it 'processes multiple condition changes correctly' do
        allow(transformer).to receive(:translate_value_for_context) do |*args|
          value, key, condition_type = args
          "#{value}_#{key}_#{condition_type}"
        end
        allow(transformer).to receive(:translate_value_for_context).with('Bug Report', 'subject', :conditions).and_return('Bug Report')
        allow(transformer).to receive(:translate_value_for_context).with('Feature Request', 'subject', :conditions).and_return('Feature Request')
        allow(transformer).to receive(:translate_value_for_context).with('High', 'priority', :conditions).and_return('High')
        allow(transformer).to receive(:translate_value_for_context).with('Medium', 'priority', :conditions).and_return('Medium')

        transformer.condition_changes_v2(state_change, :conditions)

        expect(transformer.humanized_changes).to have(2).items
        expect(transformer.humanized_changes.first).to include('<div>')
        expect(transformer.humanized_changes.first).to include('</div>')
      end
    end

    context 'when handling user field translations' do
      let(:transformer_with_user_fields) do
        Class.new do
          include AuditLog::Transformers::EnhancedLevelAgreement
          include AuditLog::Transformers::BaseLevelAgreement

          attr_accessor :evaluate_on

          def initialize
            @evaluate_on = 'requester'
          end

          def translate_user_field_values(value, key)
            "user_field_#{value}_#{key}"
          end

          def translate_default_field_values(value, key, context)
            "default_#{value}_#{key}_#{context}"
          end
        end.new
      end

      it 'uses user field translation when available' do
        result = transformer_with_user_fields.send(:translate_value_for_context, 'test_value', 'test_key', :requester_field_conditions)

        expect(result).to eq('user_field_test_value_test_key')
      end
    end
  end
end
