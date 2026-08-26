# frozen_string_literal: true

require 'spec_helper'

RSpec.describe VaRuleBlueprint do
  include AutomationsHelper

  describe 'config_export view' do
    before_all do
      @test_supervisor_rule = create_supervisor_rule({ account_id: Account.current.id })
    end

    def valid_export_keys
      [:name, :description, :match_type, :filter_data, :action_data, :rule_type, :active, :position]
    end

    it 'includes the specified fields' do
      view = described_class.render_as_hash(@test_supervisor_rule, view: :config_export)

      expect(view.keys).to match_array(valid_export_keys)
      expect(view[:filter_data]).to eq(@test_supervisor_rule.filter_data)
    end

    it 'handles missing optional fields gracefully' do
      test_rule = create_supervisor_rule({account_id: Account.current.id})
      test_rule.update(description: nil, filter_data: nil)
      view = described_class.render_as_hash(test_rule, view: :config_export)

      expect(view.count).to eq(valid_export_keys.count)
      expect(view.keys).to match_array(valid_export_keys)
      expect(view.key?(:description)).to be true
      expect(view[:description]).to be_nil
      expect(view.key?(:filter_data)).to be true
      expect(view[:filter_data]).to be_nil
    end

    it 'should transform the view using VaRuleTransformer' do
      object_hash = @test_supervisor_rule.slice(valid_export_keys).deep_symbolize_keys
      result_hash = object_hash.clone
      result_hash[:filter_data] = [{ name: 'transformed_api_name', operator: 'is', value:'question_transformed' }]
      dependencies_hash = { dependencies: [] }
      allow(SupervisorRuleTransformer).to receive(:transform).with(object_hash, @test_supervisor_rule, {}).and_return([result_hash, dependencies_hash])
      view = described_class.render_as_hash(@test_supervisor_rule, view: :config_export)

      expect(view.keys).to match_array(valid_export_keys)
      expect(view.count).to eq(valid_export_keys.count)
      expect(SupervisorRuleTransformer).to have_received(:transform).with(object_hash, @test_supervisor_rule, {})
    end
  end

  describe 'config_dependencies view' do
      before_all do
        @test_supervisor_rule = create_supervisor_rule({ account_id: Account.current.id })
      end

      it 'includes the specified fields and applies transformations' do
        view = described_class.render_as_hash(@test_supervisor_rule, view: :config_dependencies)

        expect(view.keys).to match_array([:dependencies])
        # Two default fields are there
        # Dependency: type and priority are default fields so, wont be added in dependency
        expect(view[:dependencies].map { |dependency| dependency[:api_name] }).to match_array([])
      end

      it 'handles missing optional fields gracefully' do
        @test_supervisor_rule.update(description: nil, filter_data: nil)
        view = described_class.render_as_hash(@test_supervisor_rule, view: :config_dependencies)

        expect(view.keys).to match_array([:dependencies])
        expect(view[:dependencies].map { |dependency| dependency[:api_name] }).to match_array([])
      end
    end
end
