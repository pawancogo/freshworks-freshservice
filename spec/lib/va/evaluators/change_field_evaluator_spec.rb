# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Va::Evaluators::ChangeFieldEvaluator, type: :unit do
  let(:evaluator) { described_class.new }
  let(:account) { instance_double('Account') }
  let(:workspace) { instance_double('Workspace') }
  let(:evaluate_on) { double }
  let(:field_names) { ['change_type'] }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Workspace).to receive(:current).and_return(workspace)
  end

  describe '#field_collection_name' do
    it 'returns change' do
      expect(evaluator.send(:field_collection_name)).to eq('change')
    end
  end

  describe '#default_entity_type' do
    it 'returns change' do
      expect(evaluator.send(:default_entity_type)).to eq('change')
    end
  end

  describe '#get_field_options' do
    it 'handles change-specific field types' do
      change_field = double(field_type: 'default_priority')
      allow(evaluator).to receive(:get_common_field_options).and_return(nil)
      allow(evaluator).to receive(:handle_change_specific_field).and_return([['High', 1], ['Medium', 2]])
      result = evaluator.send(:get_field_options, change_field, account, workspace)
      expect(result).to eq([['High', 1], ['Medium', 2]])
    end

    context 'when common field options are present' do
      it 'returns common options when available' do
        change_field = double(field_type: 'default_priority')
        common_options = [['Option1', 1], ['Option2', 2]]
        allow(evaluator).to receive(:get_common_field_options).and_return(common_options)
        allow(evaluator).to receive(:handle_change_specific_field).and_return([])

        result = evaluator.send(:get_field_options, change_field, account, workspace)

        expect(evaluator).to have_received(:get_common_field_options).with('default_priority', change_field, account, workspace, 'change')
        expect(evaluator).not_to have_received(:handle_change_specific_field)
        expect(result).to eq(common_options)
      end
    end

    context 'when common field options are not present' do
      it 'falls back to handle_change_specific_field when common_options is nil' do
        change_field = double(field_type: 'default_priority')
        allow(evaluator).to receive(:get_common_field_options).and_return(nil)
        allow(evaluator).to receive(:handle_change_specific_field).with('default_priority').and_return([['High', 1], ['Medium', 2]])

        result = evaluator.send(:get_field_options, change_field, account, workspace)

        expect(evaluator).to have_received(:get_common_field_options).with('default_priority', change_field, account, workspace, 'change')
        expect(evaluator).to have_received(:handle_change_specific_field).with('default_priority')
        expect(result).to eq([['High', 1], ['Medium', 2]])
      end

      it 'falls back to handle_change_specific_field when common_options is empty' do
        change_field = double(field_type: 'default_priority')
        allow(evaluator).to receive(:get_common_field_options).and_return([])
        allow(evaluator).to receive(:handle_change_specific_field).with('default_priority').and_return([['High', 1], ['Medium', 2]])

        result = evaluator.send(:get_field_options, change_field, account, workspace)

        expect(evaluator).to have_received(:get_common_field_options).with('default_priority', change_field, account, workspace, 'change')
        expect(evaluator).to have_received(:handle_change_specific_field).with('default_priority')
        expect(result).to eq([['High', 1], ['Medium', 2]])
      end
    end
  end

  describe '#handle_change_specific_field' do
    it 'returns priority options for priority field type' do
      allow(Itil::ChangeConstants).to receive(:priorities_list).and_return([['High', 1], ['Medium', 2]])
      result = evaluator.send(:handle_change_specific_field, 'default_priority')
      expect(result).to eq([['High', 1], ['Medium', 2]])
    end

    it 'returns change type options for change type field' do
      allow(Itil::ChangeTypeUtils).to receive(:type_list).and_return([%w[Standard standard], %w[Emergency emergency]])
      result = evaluator.send(:handle_change_specific_field, 'default_change_type')
      expect(result).to eq([%w[Standard standard], %w[Emergency emergency]])
    end

    it 'returns empty array for unknown field type' do
      result = evaluator.send(:handle_change_specific_field, 'unknown')
      expect(result).to eq([])
    end
  end

  describe '#get_change_constant_options' do
    context 'when Itil::ChangeConstants is defined' do
      before do
        stub_const('Itil::ChangeConstants', double)
        allow(Itil::ChangeConstants).to receive(:respond_to?).with(:priorities_list).and_return(true)
        allow(Itil::ChangeConstants).to receive(:priorities_list).and_return([['High', 1], ['Medium', 2]])
      end

      it 'returns options from change constants' do
        result = evaluator.send(:get_change_constant_options, :priorities_list)
        expect(result).to eq([['High', 1], ['Medium', 2]])
      end

      it 'returns empty array when constant method does not exist' do
        allow(Itil::ChangeConstants).to receive(:respond_to?).with(:nonexistent_method).and_return(false)
        result = evaluator.send(:get_change_constant_options, :nonexistent_method)
        expect(result).to eq([])
      end

      it 'handles exceptions and logs warning' do
        allow(Itil::ChangeConstants).to receive(:priorities_list).and_raise(StandardError, 'Test error')
        allow(Rails.logger).to receive(:warn)

        result = evaluator.send(:get_change_constant_options, :priorities_list)
        expect(result).to eq([])
        expect(Rails.logger).to have_received(:warn).with("Failed to get change constant options for priorities_list: Test error")
      end
    end

    context 'when Itil::ChangeConstants is not defined' do
      before do
        hide_const('Itil::ChangeConstants')
      end

      it 'returns empty array' do
        result = evaluator.send(:get_change_constant_options, :priorities_list)
        expect(result).to eq([])
      end
    end
  end

  describe '#get_change_type_options' do
    context 'when Itil::ChangeTypeUtils is defined' do
      before do
        stub_const('Itil::ChangeTypeUtils', double)
        allow(Itil::ChangeTypeUtils).to receive(:respond_to?).with(:type_list).and_return(true)
        allow(Itil::ChangeTypeUtils).to receive(:type_list).and_return([%w[Standard standard], %w[Emergency emergency]])
      end

      it 'returns change type options' do
        result = evaluator.send(:get_change_type_options)
        expect(result).to eq([%w[Standard standard], %w[Emergency emergency]])
      end

      it 'returns empty array when type_list method does not exist' do
        allow(Itil::ChangeTypeUtils).to receive(:respond_to?).with(:type_list).and_return(false)
        result = evaluator.send(:get_change_type_options)
        expect(result).to eq([])
      end

      it 'handles exceptions and logs warning' do
        allow(Itil::ChangeTypeUtils).to receive(:type_list).and_raise(StandardError, 'Test error')
        allow(Rails.logger).to receive(:warn)

        result = evaluator.send(:get_change_type_options)
        expect(result).to eq([])
        expect(Rails.logger).to have_received(:warn).with("Failed to get change type options: Test error")
      end
    end

    context 'when Itil::ChangeTypeUtils is not defined' do
      before do
        hide_const('Itil::ChangeTypeUtils')
      end

      it 'returns empty array' do
        result = evaluator.send(:get_change_type_options)
        expect(result).to eq([])
      end
    end
  end

  describe '#get_field_options' do
    let(:change_field) { double('ChangeField', field_type: 'default_priority') }

    context 'when common field options are available' do
      before do
        allow(evaluator).to receive(:get_common_field_options).and_return([['High', 1], ['Medium', 2]])
      end

      it 'returns common field options' do
        result = evaluator.send(:get_field_options, change_field, account, workspace)
        expect(result).to eq([['High', 1], ['Medium', 2]])
      end
    end

    context 'when common field options are not available' do
      before do
        allow(evaluator).to receive(:get_common_field_options).and_return(nil)
        allow(evaluator).to receive(:handle_change_specific_field).and_return([['High', 1], ['Medium', 2]])
      end

      it 'returns change-specific field options' do
        result = evaluator.send(:get_field_options, change_field, account, workspace)
        expect(result).to eq([['High', 1], ['Medium', 2]])
      end
    end
  end
end
