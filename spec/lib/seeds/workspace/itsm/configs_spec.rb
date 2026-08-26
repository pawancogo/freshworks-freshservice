# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Workspace::Itsm::Configs, type: :model do
  describe '.call' do
    it 'calls the seed method of subclass' do
      expect_any_instance_of(described_class).to receive(:seed).once
      described_class.call
    end

    it 'does not seed if workspace is cloned' do
      allow_any_instance_of(described_class).to receive(:current_workspace).and_return(double(cloned_workspace?: true))
      expect_any_instance_of(described_class).not_to receive(:send)
      described_class.call
    end
  end

  describe '#seed' do
    it 'seeds the workspace data configs' do
      workspace = @account.workspaces.first
      workspace.make_current
      allow(Current).to receive(:workspace_creation_seeding).and_return({ template_type: 'it' })
      expect_any_instance_of(described_class).to receive(:seed_it_workspace_data_configs)
      described_class.new.send(:seed)
    end

    context 'when skillset based routing is enabled' do
      it 'seeds skillset config for the workspace' do
        workspace = @account.workspaces.first
        workspace.make_current
        allow(Current).to receive(:workspace_creation_seeding).and_return({ template_type: 'it' })
        allow(@account).to receive(:freddy_skillsets_feature_enabled?).and_return(true)

        configs_instance = described_class.new
        allow(configs_instance).to receive(:current_account).and_return(@account)
        allow(configs_instance).to receive(:current_workspace).and_return(workspace)

        expect(Config).to receive(:ws_skillset=).with(
          hash_including(workspace: workspace, **SkillCore::Skillsets::Constants::WS_SKILLSET_CONFIG)
        )

        configs_instance.send(:seed)
      end
    end

    context 'when skillset based routing is disabled' do
      it 'does not seed skillset config' do
        workspace = @account.workspaces.first
        workspace.make_current
        allow(Current).to receive(:workspace_creation_seeding).and_return({ template_type: 'it' })
        allow(@account).to receive(:freddy_skillsets_feature_enabled?).and_return(false)

        configs_instance = described_class.new
        allow(configs_instance).to receive(:current_account).and_return(@account)

        expect(Config).not_to receive(:ws_skillset=)

        configs_instance.send(:seed)
      end
    end
  end

  describe '#current_account' do
    it 'returns the current account' do
      expect(described_class.new.send(:current_account)).to eq(@account)
    end
  end

  describe '#current_workspace' do
    it 'returns the current workspace' do
      workspace = double('Workspace')
      allow(::Workspace).to receive(:current).and_return(workspace)
      expect(described_class.new.send(:current_workspace)).to eq(workspace)
    end
  end
end
