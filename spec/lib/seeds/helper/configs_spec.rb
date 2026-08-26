# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Helper::Configs, type: :module do
  let(:test_class) { Class.new { include Seeds::Helper::Configs }.new }
  let(:current_workspace) { @account.workspaces.first.make_current }
  let(:current_account) { @account }

  before do
    allow(test_class).to receive(:current_workspace).and_return(current_workspace)
    allow(test_class).to receive(:current_account).and_return(current_account)
    allow(current_account).to receive(:features_included?).with(:major_incident).and_return(true)
  end

  describe '#seed_skillset_config' do
    context 'when freddy_skillsets_feature_enabled? is true' do
      it 'sets ws_skillset config with default skillset config data' do
        allow(current_account).to receive(:freddy_skillsets_feature_enabled?).and_return(true)

        expect(::Config).to receive(:ws_skillset=) do |config|
          expect(config[:workspace]).to eq(current_workspace)
          expect(config.except(:workspace)).to eq(::SkillCore::Skillsets::Constants::WS_SKILLSET_CONFIG)
        end

        test_class.send(:seed_skillset_config)
      end
    end

    context 'when freddy_skillsets_feature_enabled? is false' do
      it 'returns early without setting ws_skillset config' do
        allow(current_account).to receive(:freddy_skillsets_feature_enabled?).and_return(false)

        expect(::Config).not_to receive(:ws_skillset=)

        test_class.send(:seed_skillset_config)
      end
    end
  end

  describe '#status_based_config' do
    it 'returns the correct closure rules configuration' do
      expected_config = {
        closed: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved],
        resolved: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved]
      }
      expect(test_class.status_based_config).to eq(expected_config)
    end

    it 'returns the correct status based configuration' do
      expected_config = {
        closed: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved],
        resolved: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved]
      }
      expect(test_class.status_based_config).to eq(expected_config)
    end
  end

  describe '#template_type' do
    it 'returns the template type from the current workspace creation seeding' do
      allow(Current).to receive(:workspace_creation_seeding).and_return({ template_type: 'it' })
      expect(test_class.template_type).to eq('it')
    end
  end
end
