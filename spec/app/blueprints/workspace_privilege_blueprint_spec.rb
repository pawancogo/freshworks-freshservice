# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspacePrivilegeBlueprint, type: :blueprint do
  let(:workspace) do
    FactoryBot.build_stubbed(
      :workspace,
      account: @account,
      display_id: 100,
      name: 'Test Workspace'
    )
  end

  let(:agent) do
    FactoryBot.build_stubbed(:agent, id: 1)
  end

  let(:user) do
    FactoryBot.build_stubbed(:user, id: 1, agent: agent)
  end

  let(:workspace_privilege) do
    FactoryBot.build_stubbed(
      :workspace_privilege,
      account: @account,
      user: user,
      workspace: workspace,
      user_id: user.id,
      agent_id: agent.id,
      id: 1,
      leader: false,
      scoreboard_level_id: nil,
      created_at: Time.zone.now,
      updated_at: Time.zone.now,
    )
  end

  describe 'basic view' do
    context 'when user has agent' do
      it 'renders basic workspace privilege fields' do
        expected_values = {
          id: workspace_privilege.id,
          user_id: workspace_privilege.user_id,
          workspace_id: workspace_privilege.workspace_id,
          leader: workspace_privilege.leader,
          agent_id: agent.id
        }

        data = described_class.render_as_hash(workspace_privilege, { view: :basic })

        assert_values(data, expected_values)
      end
    end

    context 'when user.agent is nil' do
      before do
        allow(workspace_privilege.user).to receive(:agent).and_return(nil)
      end

      it 'uses agent_id from workspace_privilege' do
        expected_values = {
          id: workspace_privilege.id,
          user_id: workspace_privilege.user_id,
          workspace_id: workspace_privilege.workspace_id,
          leader: workspace_privilege.leader,
          agent_id: workspace_privilege.agent_id
        }

        data = described_class.render_as_hash(workspace_privilege, { view: :basic })

        assert_values(data, expected_values)
      end
    end
  end

  describe 'central_heavy_fields view' do
    context 'when user has agent' do
      it 'renders agent_id field' do
        expected_values = {
          agent_id: agent.id
        }

        data = described_class.render_as_hash(workspace_privilege, { view: :central_heavy_fields })

        assert_values(data, expected_values)
      end
    end

    context 'when user.agent is nil' do
      before do
        allow(workspace_privilege.user).to receive(:agent).and_return(nil)
      end

      it 'renders agent_id as nil' do
        expected_values = {
          agent_id: nil
        }

        data = described_class.render_as_hash(workspace_privilege, { view: :central_heavy_fields })

        assert_values(data, expected_values)
      end
    end
  end

  describe 'associated_skeleton view' do
    before do
      allow(workspace_privilege).to receive(:matching_scopes_adv).and_return([])
    end

    it 'renders agent_scopes_adv field along with basic fields' do
      expected_values = {
        id: workspace_privilege.id,
        created_at: workspace_privilege.created_at,
        updated_at: workspace_privilege.updated_at,
        agent_id: agent.id,
        leader: workspace_privilege.leader,
        user_id: workspace_privilege.user_id,
        workspace_id: workspace_privilege.workspace_id,
        agent_scopes_adv: []
      }

      data = described_class.render_as_hash(workspace_privilege, { view: :associated_skeleton })

      assert_values(data, expected_values)
    end
  end

  describe 'central_associations view' do
    before do
      allow(workspace).to receive(:logo_url).and_return(nil)
    end

    it 'renders workspace association' do
      data = described_class.render_as_hash(workspace_privilege, { view: :central_associations })

      expect(data[:workspace]).to be_present
      expect(data.keys).to contain_exactly(:workspace)
    end
  end

  describe 'achievement_info view' do
    before do
      allow(workspace).to receive(:logo_url).and_return(nil)
      allow(workspace_privilege).to receive(:achieved_quests).and_return([])
      allow(workspace).to receive(:scoreboard_levels).and_return(double(level_up_for: []))
    end

    context 'when level and next_level are nil' do
      before do
        allow(workspace_privilege).to receive(:level).and_return(nil)
        allow(workspace_privilege).to receive(:next_level).and_return(nil)
      end

      it 'renders achievement_info fields with nil level names' do
        expected_values = {
          workspace_id: workspace_privilege.workspace_id,
          scoreboard_level_id: workspace_privilege.scoreboard_level_id,
          points: workspace_privilege.points,
          name: workspace.name,
          workspace_logo: nil,
          current_level_name: nil,
          next_level_name: nil,
          req_next_level_points: 0,
          quests: [],
          scoreboard_levels: []
        }

        data = described_class.render_as_hash(workspace_privilege, { view: :achievement_info })

        assert_values(data, expected_values)
      end
    end

    context 'when level and next_level are present' do
      let(:level) { double('ScoreboardLevel', name: 'current_level', points: 100) }
      let(:next_level) { double('ScoreboardLevel', name: 'next_level', points: 200) }

      before do
        allow(workspace_privilege).to receive(:level).and_return(level)
        allow(workspace_privilege).to receive(:next_level).and_return(next_level)
      end

      it 'renders achievement_info fields with level names' do
        expected_values = {
          workspace_id: workspace_privilege.workspace_id,
          scoreboard_level_id: workspace_privilege.scoreboard_level_id,
          points: workspace_privilege.points,
          name: workspace.name,
          workspace_logo: nil,
          current_level_name: 'current_level',
          next_level_name: 'next_level',
          req_next_level_points: 200,
          quests: [],
          scoreboard_levels: []
        }

        data = described_class.render_as_hash(workspace_privilege, { view: :achievement_info })

        assert_values(data, expected_values)
      end
    end
  end

  describe 'config_export view' do
    before do
      allow(workspace_privilege.user).to receive(:api_name).and_return('test_user')
    end

    it 'renders user field' do
      data = described_class.render_as_hash(workspace_privilege, { view: :config_export })

      expect(data[:user]).to eq('test_user')
      expect(data.keys).to include(:user)
    end
  end

  private

  def assert_values(data, expected_values)
    expect(data.keys).to contain_exactly(*expected_values.keys)

    expected_values.each do |key, expected_value|
      expect(data[key]).to eq(expected_value), "Expected #{key} to be #{expected_value.inspect}, but got #{data[key].inspect}"
    end
  end
end
