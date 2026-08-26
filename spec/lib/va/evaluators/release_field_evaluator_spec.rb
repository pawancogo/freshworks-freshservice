# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Va::Evaluators::ReleaseFieldEvaluator, type: :unit do
  let(:evaluator) { described_class.new }
  let(:account) { instance_double('Account') }
  let(:workspace) { instance_double('Workspace') }
  let(:evaluate_on) { double }
  let(:field_names) { ['category'] }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Workspace).to receive(:current).and_return(workspace)
  end

  describe '#field_collection_name' do
    it 'returns release' do
      expect(evaluator.send(:field_collection_name)).to eq('release')
    end
  end

  describe '#default_entity_type' do
    it 'returns release' do
      expect(evaluator.send(:default_entity_type)).to eq('release')
    end
  end

  describe '#get_field_options' do
    let(:release_field) { double('ReleaseField', field_type: 'default_priority') }

    context 'when common_options is stubbed to true' do
      it 'returns common_options when get_common_field_options returns a value' do
        common_options = [['High', 1], ['Medium', 2]]
        allow(evaluator).to receive(:get_common_field_options).and_return(common_options)
        allow(evaluator).to receive(:handle_release_specific_field).and_return([])

        result = evaluator.send(:get_field_options, release_field, account, workspace)

        expect(evaluator).to have_received(:get_common_field_options).with('default_priority', release_field, account, workspace, 'release')
        expect(evaluator).not_to have_received(:handle_release_specific_field)
        expect(result).to eq(common_options)
      end

      it 'returns common_options for different field types' do
        release_field_other = double('ReleaseField', field_type: 'custom_dropdown')
        common_options = [['Option1', 1], ['Option2', 2]]
        allow(evaluator).to receive(:get_common_field_options).and_return(common_options)
        allow(evaluator).to receive(:handle_release_specific_field).and_return([])

        result = evaluator.send(:get_field_options, release_field_other, account, workspace)

        expect(result).to eq(common_options)
      end
    end

    context 'when common_options is stubbed to false (nil)' do
      it 'calls handle_release_specific_field when get_common_field_options returns nil' do
        allow(evaluator).to receive(:get_common_field_options).and_return(nil)
        allow(evaluator).to receive(:handle_release_specific_field).and_return([['High', 1], ['Medium', 2]])

        result = evaluator.send(:get_field_options, release_field, account, workspace)

        expect(evaluator).to have_received(:get_common_field_options).with('default_priority', release_field, account, workspace, 'release')
        expect(evaluator).to have_received(:handle_release_specific_field).with('default_priority')
        expect(result).to eq([['High', 1], ['Medium', 2]])
      end

      it 'returns empty array when both common_options and release_specific_field return nil' do
        allow(evaluator).to receive(:get_common_field_options).and_return(nil)
        allow(evaluator).to receive(:handle_release_specific_field).and_return([])

        result = evaluator.send(:get_field_options, release_field, account, workspace)

        expect(result).to eq([])
      end

      it 'falls back to handle_release_specific_field when common_options is empty' do
        allow(evaluator).to receive(:get_common_field_options).and_return([])
        allow(evaluator).to receive(:handle_release_specific_field).with('default_priority').and_return([['High', 1], ['Medium', 2]])

        result = evaluator.send(:get_field_options, release_field, account, workspace)

        expect(evaluator).to have_received(:get_common_field_options).with('default_priority', release_field, account, workspace, 'release')
        expect(evaluator).to have_received(:handle_release_specific_field).with('default_priority')
        expect(result).to eq([['High', 1], ['Medium', 2]])
      end

      it 'handles unknown field types when common_options is nil' do
        unknown_field = double('ReleaseField', field_type: 'unknown_type')
        allow(evaluator).to receive(:get_common_field_options).and_return(nil)
        allow(evaluator).to receive(:handle_release_specific_field).and_return([])

        result = evaluator.send(:get_field_options, unknown_field, account, workspace)

        expect(result).to eq([])
      end
    end
  end

  describe '#handle_release_specific_field' do
    it 'returns priority options for priority field type' do
      allow(Itil::ReleaseConstants).to receive(:priorities_list).and_return([[1, "Low"], [2, "Medium"], [3, "High"], [4, "Urgent"]])
      result = evaluator.send(:handle_release_specific_field, 'default_priority')
      expect(result).to eq([[1, "Low"], [2, "Medium"], [3, "High"], [4, "Urgent"]])
    end

    it 'returns release type options for release type field' do
      allow(Itil::ReleaseConstants).to receive(:release_type_list).and_return([["Minor", 1], ["Standard", 2], ["Major", 3], ["Emergency", 4]])
      result = evaluator.send(:handle_release_specific_field, 'default_release_type')
      expect(result).to eq([["Minor", 1], ["Standard", 2], ["Major", 3], ["Emergency", 4]])
    end

    it 'returns empty array for unknown field type' do
      result = evaluator.send(:handle_release_specific_field, 'unknown')
      expect(result).to eq([])
    end
  end

  describe '#get_release_constant_options' do
    it 'stubs Itil::ReleaseConstants to nil and validates [] return' do
      # Temporarily hide the constant
      original_const = Itil::ReleaseConstants if defined?(Itil::ReleaseConstants)
      hide_const('Itil::ReleaseConstants')

      result = evaluator.send(:get_release_constant_options, :priorities_list)
      expect(result).to eq([])

      # Restore the constant
      Itil.const_set(:ReleaseConstants, original_const) if original_const
    end

    it 'passes constant_method as nil and validates [] return' do
      allow(Itil::ReleaseConstants).to receive(:respond_to?).with(nil).and_return(false)

      result = evaluator.send(:get_release_constant_options, nil)
      expect(result).to eq([])
    end

    it 'stubs Itil::ReleaseConstants.send to throw exception and validates logger is called and returns []' do
      allow(Itil::ReleaseConstants).to receive(:respond_to?).with(:priorities_list).and_return(true)
      allow(Itil::ReleaseConstants).to receive(:send).with(:priorities_list).and_raise(StandardError.new('Test error'))
      allow(Rails.logger).to receive(:warn)

      result = evaluator.send(:get_release_constant_options, :priorities_list)

      expect(Rails.logger).to have_received(:warn).with('Failed to get release constant options for priorities_list: Test error')
      expect(result).to eq([])
    end
  end

  describe '#get_release_type_options' do
    it 'stubs Itil::ReleaseConstants to nil and validates [] return' do
      # Temporarily hide the constant
      original_const = Itil::ReleaseConstants if defined?(Itil::ReleaseConstants)
      hide_const('Itil::ReleaseConstants')

      result = evaluator.send(:get_release_type_options)
      expect(result).to eq([])

      # Restore the constant
      Itil.const_set(:ReleaseConstants, original_const) if original_const
    end

    it 'passes constant_method as nil and validates [] return' do
      allow(Itil::ReleaseConstants).to receive(:respond_to?).with(:release_type_list).and_return(false)

      result = evaluator.send(:get_release_type_options)
      expect(result).to eq([])
    end

    it 'stubs Itil::ReleaseConstants.send to throw exception and validates logger is called and returns []' do
      allow(Itil::ReleaseConstants).to receive(:respond_to?).with(:release_type_list).and_return(true)
      allow(Itil::ReleaseConstants).to receive(:release_type_list).and_raise(StandardError.new('Test error'))
      allow(Rails.logger).to receive(:warn)

      result = evaluator.send(:get_release_type_options)

      expect(Rails.logger).to have_received(:warn).with('Failed to get release type options: Test error')
      expect(result).to eq([])
    end
  end
end
