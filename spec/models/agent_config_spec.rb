# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AgentConfig, type: :model do
  let(:workspace_id) { Workspace.primary_workspace_display_id }

  def build_lnb_config(widgets)
    { 'widgets' => widgets }
  end

  before do
    @account.make_current
    Workspace.primary_workspace&.make_current
    @agent.agent.agent_configs.delete_all
  end

  describe 'associations' do
    it 'persists user and account for a saved lnb config' do
      rec = @agent.agent.agent_configs.create!(
        config_id: :lnb,
        workspace_id: workspace_id,
        config: build_lnb_config([])
      )
      expect(rec.agent).to eq(@agent.agent)
      expect(rec.account_id).to eq(@account.id)
    end
  end

  describe 'validations' do
    it 'requires config_id' do
      rec = described_class.new(
        agent: @agent.agent,
        workspace_id: workspace_id,
        config: build_lnb_config([])
      )
      expect(rec).not_to be_valid
      expect(rec.errors[:config_id]).to be_present
    end

    it 'requires config to be present' do
      rec = described_class.new(
        agent: @agent.agent,
        config_id: :lnb,
        workspace_id: workspace_id,
        config: nil
      )
      expect(rec).not_to be_valid
      expect(rec.errors[:config]).to be_present
    end

    it 'rejects an empty hash for config (blank)' do
      rec = described_class.new(
        agent: @agent.agent,
        config_id: :lnb,
        workspace_id: workspace_id,
        config: {}
      )
      expect(rec).not_to be_valid
      expect(rec.errors[:config]).to be_present
    end

    it 'enforces uniqueness of agent scoped to account, config_id, and workspace_id' do
      attrs = {
        config_id: :lnb,
        workspace_id: workspace_id,
        config: build_lnb_config([])
      }
      @agent.agent.agent_configs.create!(attrs)
      dup = @agent.agent.agent_configs.build(attrs)
      expect(dup).not_to be_valid
      expect(dup.errors[:agent_id]).to be_present
    end

    it 'allows the same user with the same config_id in a different workspace_id' do
      other_workspace_id = 9_999_999
      @agent.agent.agent_configs.create!(
        config_id: :lnb,
        workspace_id: workspace_id,
        config: build_lnb_config([])
      )
      second = @agent.agent.agent_configs.build(
        account_id: @account.id,
        config_id: :lnb,
        workspace_id: other_workspace_id,
        config: build_lnb_config([])
      )
      expect(second).to be_valid
    end
  end

  describe '.module_preferences' do
    it 'includes only rows whose config_id is a module preference key' do
      pref = @agent.agent.agent_configs.create!(
        config_id: :lnb,
        workspace_id: workspace_id,
        config: build_lnb_config([])
      )
      expect(described_class.module_preferences.where(agent_id: @agent.agent.id)).to contain_exactly(pref)
    end
  end

  describe 'sanitize_config_for_storage' do
    it 'keeps only widget persist keys on each widget before validation' do
      rec = @agent.agent.agent_configs.build(
        config_id: :lnb,
        workspace_id: workspace_id,
        config: {
          'widgets' => [
            {
              'identifier' => 'tickets',
              'pinned' => true,
              'locked' => false,
              'noise' => 'strip_me'
            }
          ]
        }
      )
      expect(rec).to be_valid
      expect(rec.config['widgets'].first).to eq({ 'identifier' => 'tickets', 'pinned' => true })
    end

    it 'does not mutate config when widgets key is missing' do
      raw = { 'other' => true }
      rec = @agent.agent.agent_configs.build(
        config_id: :lnb,
        workspace_id: workspace_id,
        config: raw
      )
      expect(rec).to be_valid
      expect(rec.config).to eq(raw)
    end

    it 'does not mutate config when widgets is not an array' do
      raw = { 'widgets' => { 'identifier' => 'tickets' } }
      rec = @agent.agent.agent_configs.build(
        config_id: :lnb,
        workspace_id: workspace_id,
        config: raw
      )
      expect(rec).to be_valid
      expect(rec.config).to eq(raw)
    end
  end

  describe 'callbacks' do
    describe 'after_save' do
      it 'clears the user module preferences cache when an lnb config is saved' do
        calls = []
        allow(@agent.agent).to receive(:clear_module_preferences_cache) { calls << :cleared }
        @agent.agent.agent_configs.create!(
          config_id: :lnb,
          workspace_id: workspace_id,
          config: build_lnb_config([])
        )
        expect(calls).to eq([:cleared])
      end

      it 'clears the user module preferences cache when an lnb config is updated' do
        cfg = @agent.agent.agent_configs.create!(
          config_id: :lnb,
          workspace_id: workspace_id,
          config: build_lnb_config([{ 'identifier' => 'tickets', 'pinned' => true }])
        )
        calls = []
        allow(@agent.agent).to receive(:clear_module_preferences_cache) { calls << :cleared }
        cfg.update!(config: build_lnb_config([{ 'identifier' => 'dashboard', 'pinned' => false }]))
        expect(calls).to eq([:cleared])
      end
    end

    describe 'after_destroy' do
      it 'clears the user module preferences cache when an lnb config is destroyed' do
        cfg = @agent.agent.agent_configs.create!(
          config_id: :lnb,
          workspace_id: workspace_id,
          config: build_lnb_config([])
        )
        calls = []
        allow(@agent.agent).to receive(:clear_module_preferences_cache) { calls << :cleared }
        cfg.destroy!
        expect(calls).to eq([:cleared])
      end
    end
  end
end
