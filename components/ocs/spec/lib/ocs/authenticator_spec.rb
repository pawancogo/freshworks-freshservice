# frozen_string_literal: true

require 'spec_helper'
require Rails.root.to_s.concat('/spec/api/controllers/channel/iam/shared_examples/required_features.rb')

RSpec.describe Ocs::Authenticator do
  include RolesHelper
  describe '#construct_fsoncall_privilege' do
    context 'for esm accounts' do
      it 'for requester' do
        primary_workspace = Workspace.primary_workspace
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        user_permission = described_class.new(nil).safe_send('construct_fsoncall_privilege', agent)
        expect(user_permission[0][:privileges]).to be_eql('63')
      end

      it 'for sd agent' do
        primary_workspace = Workspace.primary_workspace
        test_role = @account.roles.agent_role
        ws_info = {
          role: test_role.id,
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        user_permission = described_class.new(nil).safe_send('construct_fsoncall_privilege', agent)
        expect(user_permission[0][:privileges]).to be_eql('1')
      end

      it 'for agent with view_schedules' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_schedules])
        ws_info = {
          role: test_role.id,
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        user_permission = described_class.new(nil).safe_send('construct_fsoncall_privilege', agent)
        expect(user_permission[0][:privileges]).to be_eql('3')
      end

      it 'for agent with manage_schedules' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_schedules manage_schedules])
        ws_info = {
          role: test_role.id,
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        user_permission = described_class.new(nil).safe_send('construct_fsoncall_privilege', agent)
        expect(user_permission[0][:privileges]).to be_eql('7')
      end
    end
  end

  describe '#required_features' do
    include_examples 'required_features', nil, %i[oncall_scheduling]
  end

  describe '#build headers' do
    it 'generates jwt for user' do
      user = add_new_user(@account)
      user.make_current
      headers = described_class.new(nil).build_headers
      expect(headers).to have_key('authorization')
    end
  end
end
