# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Itil::Announcement::Audience::GroupedUsers do
  include Itil::AnnouncementHelper
  include GroupHelper
  include Itil::RequesterGroupHelper

  def create_itil_department(params = {})
    test_department = FactoryBot.build(:itil_department, account_id: params[:account_id] || @account.id)
    test_department.name = params[:name] || Faker::Lorem.characters(number: 30)
    test_department.domain_names = params[:domain_names] || ''
    test_department.save
    test_department.reload
  end

  describe '#call' do
    context 'when announcement is visible to agent_groups' do
      it 'returns the active users belonging to the agent_groups' do
        agent_group = create_group_with_agents(@account, agent_list: [@agent.id])
        announcement = create_announcement_with_group_visibility(agent_group_ids: [agent_group.id])
        expect(Itil::Announcement::Audience::GroupedUsers.new(announcement: announcement).call.ids).to match_array([@agent.id])
      end
    end
    context 'when announcement is visible to requester_groups' do
      it 'returns the active users belonging to the requester_groups' do
        requester_group = add_requester_group(@account)
        expected_user_ids = Itil::RequesterGroupMapping.where(group_id: [requester_group.id]).pluck(:requester_id)
        announcement = create_announcement_with_group_visibility(requester_group_ids: [requester_group.id])
        expect(Itil::Announcement::Audience::GroupedUsers.new(announcement: announcement).call.ids).to match_array(expected_user_ids)
      end
    end
    context 'when announcement is visible to departments' do
      it 'returns the active users belonging to the departments' do
        department = create_itil_department
        user = FactoryBot.build(:user, email: Faker::Internet.email, name: Faker::Name.name, user_role: nil)
        user.save
        user.department.new(department_id: department.id).save
        announcement = create_announcement_with_group_visibility(department_ids: [department.id])
        expect(Itil::Announcement::Audience::GroupedUsers.new(announcement: announcement).call.ids).to match_array([user.id])
      end
    end

    context 'when announcement is visibility is agent grouped and grouped_visibility options is all_requesters' do
      it 'returns the active users belonging to the agent group and all active requesters' do
        agent_group = create_group_with_agents(@account, agent_list: [@agent.id])
        announcement = create_announcement_with_group_visibility(agent_group_ids: [agent_group.id], grouped_visibility_options: :all_requesters)
        expected_user_ids = [@agent.id] + @account.users.where("active = 1 AND blocked = 0 and email IS NOT NULL").contacts.ids
        expect(Itil::Announcement::Audience::GroupedUsers.new(announcement: announcement).call.ids).to match_array(expected_user_ids)
      end
    end
    context 'when announcement is visibility is requester grouped and grouped_visibility options is all_agents' do
      it 'returns the active users belonging to the requester group and all active agents' do
        requester_group = add_requester_group(@account)
        expected_user_ids = Itil::RequesterGroupMapping.where(group_id: [requester_group.id]).pluck(:requester_id) + @account.users.where("active = 1 AND blocked = 0 and email IS NOT NULL").technicians.ids
        announcement = create_announcement_with_group_visibility(requester_group_ids: [requester_group.id], grouped_visibility_options: :all_agents)
        expect(Itil::Announcement::Audience::GroupedUsers.new(announcement: announcement).call.ids).to match_array(expected_user_ids)
      end
    end

    context 'when account is in msp mode', account_mode: :msp do
      context 'when announcement is visible to workspace_ids' do
        let(:workspace) { @account.workspaces.find_by(display_id: Client::MSP_CLIENT_DISPLAY_ID) }
        let(:requester) { add_new_user(@account, { active: true }) }
        let(:announcement) { create_announcement_with_group_visibility(visible_to_workspace_ids: [workspace.display_id]) }

        before do
          workspace.workspace_users.create(user_id: requester.id)
        end

        it 'returns the active users belonging to the workspace_ids' do
          expect(described_class.new(announcement: announcement).call.ids).to include(requester.id, @agent.id)
        end

        context 'when announcement is also visible to agent_groups' do
          let(:agent_group) { create_group_with_agents(@account, agent_list: [@agent.id]) }
          let(:announcement) { create_announcement_with_group_visibility(visible_to_workspace_ids: [workspace.display_id], agent_group_ids: [agent_group.id]) }

          it 'returns the active users belonging to the workspace_ids and agent_groups' do
            expect(described_class.new(announcement: announcement).call.ids).to include(requester.id, @agent.id)
          end
        end
      end
    end
  end
end
