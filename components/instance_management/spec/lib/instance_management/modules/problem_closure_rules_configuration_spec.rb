# frozen_string_literal: true
require 'rails_helper'

RSpec.describe InstanceManagement::Modules::ProblemClosureRulesConfiguration do
  let(:configuration) { described_class.new }
  let(:account) { instance_double('Account', id: 123) }
  let(:workspace) { instance_double('Workspace', id: 456, display_id: 789) }
  let(:api_name) { 'test_closure_rule' }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Workspace).to receive(:current).and_return(workspace)
  end

  describe '#import' do
    let(:model_hash) do
      {
        name: 'Test Import Rule',
        api_name: api_name,
        config_type: Config::TYPES[:closure_rules_problem]
      }
    end

    let(:config_class) { Config }
    let(:new_config) { Config.new }
    let(:existing_config) { Config.new }

    before do
      allow(configuration).to receive(:scoper).and_return(config_class)
      allow(config_class).to receive(:new).and_return(new_config)
      allow(new_config).to receive(:assign_attributes)
      allow(new_config).to receive(:save!)
    end

    context 'when creating a new closure rule' do
      it 'creates and saves a new config' do
        result = configuration.import(nil, api_name, model_hash)

        expect(config_class).to have_received(:new).with({ api_name: api_name })
        expect(new_config).to have_received(:assign_attributes).with(model_hash)
        expect(new_config).to have_received(:save!)
        expect(result[0]).to eq(InstanceManagement::ConfigSetItem.statuses[:completed])
        expect(result[2]).to eq(new_config)
      end
    end

    context 'when updating an existing closure rule' do
      before do
        allow(existing_config).to receive(:assign_attributes)
        allow(existing_config).to receive(:save!)
      end

      it 'updates and saves the existing config' do
        result = configuration.import(existing_config, api_name, model_hash)

        expect(existing_config).to have_received(:assign_attributes).with(model_hash)
        expect(existing_config).to have_received(:save!)
        expect(result[0]).to eq(InstanceManagement::ConfigSetItem.statuses[:completed])
        expect(result[2]).to eq(existing_config)
      end
    end
  end

  describe '#construct_hyperlink' do
    let(:model) { instance_double('Config', workspace_id: 456) }

    it 'returns the correct URL format' do
      result = configuration.send(:construct_hyperlink, model)
      expect(result).to eq('/ws/456/admin/closure_rules#problem_closure')
    end

    it 'includes the workspace_id in the URL' do
      result = configuration.send(:construct_hyperlink, model)
      expect(result).to include(model.workspace_id.to_s)
    end

    it 'includes the correct anchor' do
      result = configuration.send(:construct_hyperlink, model)
      expect(result).to end_with('#problem_closure')
    end
  end

  describe '#fallback_url' do
    it 'returns the correct URL format' do
      result = configuration.send(:fallback_url, 456)
      expect(result).to eq('/ws/456/admin/closure_rules#problem_closure')
    end

    it 'includes the provided workspace_id' do
      workspace_id = 789
      result = configuration.send(:fallback_url, workspace_id)
      expect(result).to include(workspace_id.to_s)
    end

    it 'includes the correct anchor' do
      result = configuration.send(:fallback_url, 456)
      expect(result).to end_with('#problem_closure')
    end

    it 'maintains consistent URL structure' do
      result = configuration.send(:fallback_url, 456)
      expect(result).to start_with('/ws/')
      expect(result).to include('/admin/closure_rules')
    end
  end
end
