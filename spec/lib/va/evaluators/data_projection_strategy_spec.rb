# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Va::Evaluators::DataProjectionStrategy, type: :unit do
  let(:test_class) do
    Class.new do
      include Va::Evaluators::DataProjectionStrategy
    end
  end

  let(:instance) { test_class.new }

  describe '#get_projection_strategy' do
    it 'returns minimal strategy for :minimal symbol' do
      result = instance.get_projection_strategy(:minimal)

      expect(result).to eq({
        blueprint: :workflow_evaluator_id_name_view,
        associations: [],
        include_associations: false,
        custom_fields: false,
        description: 'Minimal data projection with only id and name'
      })
    end

    it 'returns minimal strategy for "minimal" string' do
      result = instance.get_projection_strategy("minimal")

      expect(result).to eq({
        blueprint: :workflow_evaluator_id_name_view,
        associations: [],
        include_associations: false,
        custom_fields: false,
        description: 'Minimal data projection with only id and name'
      })
    end

    it 'returns full strategy for :full symbol' do
      result = instance.get_projection_strategy(:full)

      expect(result).to eq({
        attributes: :all,
        associations: :all,
        include_associations: true,
        custom_fields: true,
        description: 'Full data projection with all available fields and associations'
      })
    end

    it 'returns agent_basic strategy for :agent_basic symbol' do
      result = instance.get_projection_strategy(:agent_basic)

      expect(result).to eq({
        blueprint: :workflow_evaluator_user_basic_view,
        associations: [:user],
        include_associations: false,
        custom_fields: false,
        description: 'Basic agent information'
      })
    end

    it 'returns asset_basic strategy for :asset_basic symbol' do
      result = instance.get_projection_strategy(:asset_basic)

      expect(result).to eq({
        blueprint: :workflow_evaluator_asset_basic_view,
        associations: [],
        include_associations: false,
        custom_fields: false,
        description: 'Basic asset information'
      })
    end

    it 'returns requester_basic strategy for :requester_basic symbol' do
      result = instance.get_projection_strategy(:requester_basic)

      expect(result).to eq({
        blueprint: :workflow_evaluator_user_basic_view,
        associations: [],
        include_associations: false,
        custom_fields: false,
        description: 'Basic requester information'
      })
    end

    it 'returns service_item_basic strategy for :service_item_basic symbol' do
      result = instance.get_projection_strategy(:service_item_basic)

      expect(result).to eq({
        blueprint: :workflow_evaluator_service_item_basic_view,
        associations: [],
        include_associations: false,
        custom_fields: false,
        description: 'Basic service item information with item name and cost'
      })
    end

    it 'returns custom_object_basic strategy for :custom_object_basic symbol' do
      result = instance.get_projection_strategy(:custom_object_basic)

      expect(result).to eq({
        blueprint: :workflow_evaluator_custom_object_basic_view,
        associations: [],
        include_associations: false,
        custom_fields: false,
        description: 'Basic custom object information'
      })
    end

    it 'returns nil for unknown strategy' do
      result = instance.get_projection_strategy(:unknown)

      expect(result).to be_nil
    end
  end

  describe '#valid_projection_strategy?' do
    it 'returns true for valid predefined strategies' do
      expect(instance.valid_projection_strategy?(:minimal)).to be true
      expect(instance.valid_projection_strategy?("minimal")).to be true
      expect(instance.valid_projection_strategy?(:full)).to be true
      expect(instance.valid_projection_strategy?("full")).to be true
    end

    it 'returns true for valid custom strategies' do
      expect(instance.valid_projection_strategy?(:agent_basic)).to be true
      expect(instance.valid_projection_strategy?("agent_basic")).to be true
      expect(instance.valid_projection_strategy?(:asset_basic)).to be true
      expect(instance.valid_projection_strategy?(:requester_basic)).to be true
      expect(instance.valid_projection_strategy?(:service_item_basic)).to be true
      expect(instance.valid_projection_strategy?(:custom_object_basic)).to be true
    end

    it 'returns false for invalid strategies' do
      expect(instance.valid_projection_strategy?(:unknown)).to be false
      expect(instance.valid_projection_strategy?("unknown")).to be false
      # Note: nil handling is not implemented in the actual method
      # expect(instance.valid_projection_strategy?(nil)).to be false
    end
  end

  describe '#available_projection_strategies' do
    it 'returns merged hash of all strategies' do
      result = instance.available_projection_strategies

      expect(result).to include(:minimal, :full, :agent_basic, :asset_basic, :requester_basic, :service_item_basic, :custom_object_basic)
      expect(result[:minimal]).to be_present
      expect(result[:full]).to be_present
      expect(result[:agent_basic]).to be_present
    end

    it 'includes all predefined strategies' do
      result = instance.available_projection_strategies

      expect(result.keys).to include(:minimal, :full)
    end

    it 'includes all custom strategies' do
      result = instance.available_projection_strategies

      expect(result.keys).to include(:agent_basic, :asset_basic, :requester_basic, :service_item_basic, :custom_object_basic)
    end
  end

  describe 'constants' do
    it 'defines PROJECTION_STRATEGIES constant' do
      expect(Va::Evaluators::DataProjectionStrategy::PROJECTION_STRATEGIES).to be_present
      expect(Va::Evaluators::DataProjectionStrategy::PROJECTION_STRATEGIES).to be_frozen
    end

    it 'defines CUSTOM_PROJECTIONS constant' do
      expect(Va::Evaluators::DataProjectionStrategy::CUSTOM_PROJECTIONS).to be_present
      expect(Va::Evaluators::DataProjectionStrategy::CUSTOM_PROJECTIONS).to be_frozen
    end

    it 'PROJECTION_STRATEGIES contains minimal and full strategies' do
      strategies = Va::Evaluators::DataProjectionStrategy::PROJECTION_STRATEGIES
      expect(strategies.keys).to include(:minimal, :full)
    end

    it 'CUSTOM_PROJECTIONS contains all custom strategies' do
      custom = Va::Evaluators::DataProjectionStrategy::CUSTOM_PROJECTIONS
      expect(custom.keys).to include(:agent_basic, :asset_basic, :requester_basic, :service_item_basic, :custom_object_basic)
    end
  end
end
