# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::Announcement::AgentVisibilityQuery do
  include GroupHelper
  include Itil::AnnouncementHelper
  include Cmdb::CmdbTestHelper

  describe '#call' do
    context 'when agent is an admin' do
      it 'returns all portal announcements' do
        @account_admin = @agent.make_current
        query = Itil::Announcement::AgentVisibilityQuery.new(user: @account_admin)
        subject = query.call
        expect(subject.to_sql).to eq(account.itil_announcements.left_outer_joins(:accessibles).distinct.to_sql)
      end
    end

    context 'when agent is not admin' do
    end

    context 'when user part of agent group' do
      it 'shows announcements of agent group' do
        @account.make_current
        @restricted_agent = add_agent(@account, { name: Faker::Lorem.characters(number: 30), email: Faker::Internet.email,
                      active: 1, role: 1, agent: 1, role_ids: [@account.roles.find_by(name: 'IT Agent').id.to_s]})
        dept = create_department
        @restricted_agent.department_users.create(department_id: dept.id)
        @restricted_agent.make_current
        agent_group = create_group_with_agents(@account, agent_list: [@restricted_agent.id])
        announcement = create_announcement_with_group_visibility(agent_group_ids: [agent_group.id])
        query = Itil::Announcement::AgentVisibilityQuery.new(user: @restricted_agent)
        subject = query.call
        expect(subject).to include(announcement)
      end
    end
  end
end
