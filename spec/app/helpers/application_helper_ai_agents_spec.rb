# frozen_string_literal: false

require 'spec_helper'

RSpec.describe ApplicationHelper, type: :helper do
  let(:account) { @account.make_current }
  include UsersHelper
  include RolesHelper

  before(:each) do
    @account.make_current
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#ai_agents_path' do
    it 'returns the AI agents path constant' do
      expect(helper.ai_agents_path).to eq(Ember::PathConstants::AI_AGENTS_PATH)
    end
  end

  describe 'agent_tabs ai_agents menu item' do
    before do
      user = add_test_agent(@account)
      user.make_current
      allow(helper).to receive(:current_user).and_return(user)
      allow(helper).to receive(:current_account).and_return(@account)
      allow(helper).to receive(:feature?).and_return(false)
      allow(helper).to receive(:privilege?).and_return(false)
      allow(helper).to receive(:itam_powered_from_d42?).and_return(false)
      allow(helper).to receive(:allowed_in_portal?).and_return(false)
      allow(helper).to receive(:admin_setting_privilege).and_return(false)
      allow(helper).to receive(:ai_agents_path).and_return(Ember::PathConstants::AI_AGENTS_PATH)
      allow_any_instance_of(User).to receive(:user_workspaces).and_return([])
    end

    it 'includes ai_agents tab with path and show_ai_agents? visibility' do
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      allow(helper).to receive(:show_ai_agents?).and_return(true)
      tabs = helper.agent_tabs
      ai_agents_tab = tabs.find { |tab| tab.is_a?(Array) && tab[1] == :ai_agents }
      expect(ai_agents_tab).to be_present, "expected ai_agents tab in agent_tabs, got tabs: #{tabs.map { |t| t.is_a?(Array) ? t[1] : t }.inspect}"
      expect(ai_agents_tab[0]).to eq(Ember::PathConstants::AI_AGENTS_PATH)
      expect(ai_agents_tab[1]).to eq(:ai_agents)
      expect(ai_agents_tab[2]).to be true
      expect(ai_agents_tab[3]).to eq(:"ai-agents")
    end

    it 'uses show_ai_agents? false to hide ai_agents tab' do
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      allow(helper).to receive(:show_ai_agents?).and_return(false)
      tabs = helper.agent_tabs
      ai_agents_tab = tabs.find { |tab| tab.is_a?(Array) && tab[1] == :ai_agents }
      expect(ai_agents_tab).to be_present, "expected ai_agents tab in agent_tabs, got tabs: #{tabs.map { |t| t.is_a?(Array) ? t[1] : t }.inspect}"
      expect(ai_agents_tab[2]).to be false
    end
  end

  describe '#show_ai_agents?' do
    it 'delegates to current_user.show_ai_agents?' do
      allow(helper).to receive(:current_user).and_return(@agent)
      allow(@agent).to receive(:show_ai_agents?).and_return(true)
      expect(helper.send(:show_ai_agents?)).to be true
    end

    it 'returns false when current_user.show_ai_agents? is false' do
      allow(helper).to receive(:current_user).and_return(@agent)
      allow(@agent).to receive(:show_ai_agents?).and_return(false)
      expect(helper.send(:show_ai_agents?)).to be false
    end

    it 'returns nil when current_user is nil' do
      allow(helper).to receive(:current_user).and_return(nil)
      expect(helper.send(:show_ai_agents?)).to be_nil
    end
  end
end
