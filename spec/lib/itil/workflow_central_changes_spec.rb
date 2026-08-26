# frozen_string_literal: true

require 'spec_helper'

describe Itil::WorkflowCentralChanges, type: :unit do
  setup :activate_authlogic
  include WorkflowsHelper

  # Test class that includes the WorkflowCentralChanges module
  let(:test_class) do
    Class.new do
      include ::UtilityConcerns::CentralService
      include Itil::WorkflowCentralChanges

      attr_accessor :model_changes, :central_changes, :frontend_positions,
                    :additional_config, :module_type, :status, :parent_id, :account

      def initialize
        @model_changes = {}
        @central_changes = {}
        @additional_config = {}
      end

      # Mock methods required by the module
      def transaction_include_any_action?(actions)
        false
      end

      def loop_block?
        @is_loop_block || false
      end

      def set_loop_block(value)
        @is_loop_block = value
      end

      # Mock methods from CentralService
      def blueprint
        @blueprint ||= double('Blueprint', render_as_hash: { id: 1, name: 'Test' })
      end

      def class_name
        'TestClass'
      end

      def saved_changes?
        false
      end

      def changes
        {}
      end

      def destroyed?
        false
      end
    end
  end

  let(:test_instance) { test_class.new }

  before_all do
    @account = create_test_account
    @account.make_current
  end

  describe '#push_to_central_v2?' do
    context 'Happy Scenario: when checking loop_block condition' do
      context 'when loop_block? returns true' do
        before do
          test_instance.set_loop_block(true)
        end

        it 'returns false immediately without checking other conditions' do
          # Set up model_changes that would normally return true
          test_instance.model_changes = { status: %w[draft active] }

          result = test_instance.push_to_central_v2?

          expect(result).to be false
        end

        it 'returns false even when transaction_include_any_action? would return true' do
          # Mock transaction_include_any_action? to return true
          allow(test_instance).to receive(:transaction_include_any_action?).with([:destroy]).and_return(true)

          result = test_instance.push_to_central_v2?

          expect(result).to be false
        end
      end

      context 'when loop_block? returns false' do
        before do
          test_instance.set_loop_block(false)
        end

        it 'continues to check other conditions when model_changes present' do
          test_instance.model_changes = { status: %w[draft active] }

          result = test_instance.push_to_central_v2?

          expect(result).to be true
        end

        it 'continues to check transaction_include_any_action? when model_changes blank' do
          test_instance.model_changes = {}
          allow(test_instance).to receive(:transaction_include_any_action?).with([:destroy]).and_return(true)

          result = test_instance.push_to_central_v2?

          expect(result).to be true
        end

        it 'returns false when both model_changes blank and no destroy action' do
          test_instance.model_changes = {}
          allow(test_instance).to receive(:transaction_include_any_action?).with([:destroy]).and_return(false)

          result = test_instance.push_to_central_v2?

          expect(result).to be false
        end
      end
    end

    context 'Edge Case: boundary conditions' do
      before do
        test_instance.set_loop_block(false)
      end

      it 'returns true when model_changes is nil but destroy action present' do
        test_instance.model_changes = nil
        allow(test_instance).to receive(:transaction_include_any_action?).with([:destroy]).and_return(true)

        result = test_instance.push_to_central_v2?

        expect(result).to be true
      end

      it 'returns false when model_changes is nil and no destroy action' do
        test_instance.model_changes = nil
        allow(test_instance).to receive(:transaction_include_any_action?).with([:destroy]).and_return(false)

        result = test_instance.push_to_central_v2?

        expect(result).to be false
      end
    end
  end
end
