# frozen_string_literal: true
require 'spec_helper'

RSpec.describe AgentRoleValidation, type: :validation do
  include RolesHelper

  let(:ei_role) do
    Account.current.roles.find_by(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME, default: true) ||
      Account.current.roles.create!(
        name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME,
        privilege_list: Itil::RolesConstants::EXECUTIVE_INSIGHTS,
        role_type: Role::ROLE_TYPES[:data],
        default: true
      )
  end

  let(:other_role) do
    create_role(
      name: Faker::Lorem.unique.word,
      privilege_list: [:manage_tickets],
      role_type: Role::ROLE_TYPES[:data]
    )
  end

  def build_validator(params)
    described_class.new(params)
  end

  context '#check_roles_format — Executive Insights scope restriction' do
    context 'when assigning with entire_helpdesk scope' do
      it 'does not add a scope error' do
        params = {
          roles: [{ role_id: ei_role.id, assignment_scope: 'entire_helpdesk' }],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        }
        validator = build_validator(params)
        expect(validator).to be_valid
        roles_errors = validator.errors[:roles] || []
        expect(roles_errors).not_to include('Executive Insights role can only have assignment scope as entire_helpdesk')
      end
    end

    context 'when assigning with member_groups scope' do
      it 'adds invalid_scope_for_executive_insights_role error' do
        params = {
          roles: [{ role_id: ei_role.id, assignment_scope: 'member_groups' }],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        }
        validator = build_validator(params)
        expect(validator).not_to be_valid
        expect(validator.errors[:roles]).to include('Executive Insights role can only have assignment scope as entire_helpdesk')
      end
    end

    context 'when assigning with specified_groups scope' do
      it 'adds invalid_scope_for_executive_insights_role error' do
        allow(Account.current).to receive(:advanced_access_control_enabled?).and_return(true)
        params = {
          roles: [{ role_id: ei_role.id, assignment_scope: 'specified_groups', groups: [1] }],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        }
        validator = build_validator(params)
        expect(validator).not_to be_valid
        expect(validator.errors[:roles]).to include('Executive Insights role can only have assignment scope as entire_helpdesk')
      end
    end

    context 'when a non-EI role is assigned with member_groups scope' do
      it 'does not add the EI scope error' do
        params = {
          roles: [{ role_id: other_role.id, assignment_scope: 'member_groups' }],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        }
        validator = build_validator(params)
        validator.valid?
        roles_errors = validator.errors[:roles] || []
        expect(roles_errors).not_to include('Executive Insights role can only have assignment scope as entire_helpdesk')
      end
    end
  end
end
