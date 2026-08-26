# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Support::BlueprintHelpers::TicketField do
  include TicketHelper
  include UsersHelper
  include WorkspaceHelper
  class TicketFieldBlueprintHelperTest
    include Support::BlueprintHelpers::TicketField
  end

  class ItilFieldBlueprintHelperTest
    include Itil::BlueprintHelpers::FormField
  end

  before { @agent.make_current }
  describe '#choices' do
    context 'when field type is default_department' do
      it 'loads the department choices' do
        department_field = @account.ticket_fields.find_by(name: 'department')
        expect(TicketFieldBlueprintHelperTest.new.choices(department_field)).eql?(Itil::Department.support_choices)
      end
    end
    context 'when field type is location lookup' do
      it 'loads the ticlet field type' do
        ticket_field = @account.ticket_fields.last
        allow(ticket_field).to receive(:all_lookup_location_field?).and_return(true)
        expect(Object.new.extend(Itil::BlueprintHelpers::LookupField).safe_send(:field_type, ticket_field)).eql?('custom_multi_select_dropdown')
      end
    end
  end

  context 'when field type is workspace' do
    it 'loads the workspace choices' do
      workspace_field = @account.ticket_fields.find_by(field_type: 'default_workspace') || @account.ticket_fields.new(field_type: 'default_workspace')
      workspace_choices = WorkspaceBlueprint.render_as_hash(Account.current.workspaces.visible.active_workspaces, view: :private_api)
      expect(TicketFieldBlueprintHelperTest.new.choices(workspace_field)).eql?(workspace_choices)
    end

    it 'loads the workspace choices flag enabled and ticket' do
      workspace_field = @account.ticket_fields.find_by(field_type: 'default_workspace') || @account.ticket_fields.new(field_type: 'default_workspace')
      ticket = create_ticket({ workspace_id: @account.workspaces.primary_workspace&.display_id})
      workspace_choices = WorkspaceBlueprint.render_as_hash(ticket.workspace, view: :private_api)
      expect(TicketFieldBlueprintHelperTest.new.choices(workspace_field , ticket)).eql?(workspace_choices)
    end

    it 'loads the workspace ticket choices' do
      Helpdesk::TicketField.where(account_id: @account.id).each do |field|
        mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: @account.workspaces.primary_workspace&.display_id)
        Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @account.workspaces.primary_workspace&.display_id) unless mapping
      end
      workspace_field = @account.ticket_fields.find_by(field_type: 'default_workspace') || @account.ticket_fields.new(field_type: 'default_workspace')
      ticket = create_ticket({ workspace_id: @account.workspaces.primary_workspace&.display_id})
      workspace_choices = WorkspaceBlueprint.render_as_hash(ticket.workspace, view: :private_api)
      expect(TicketFieldBlueprintHelperTest.new.choices(workspace_field, ticket)).eql?(workspace_choices)
    ensure
      ticket&.destroy
    end

    it 'loads the workspace choices including draft workspace when the agent is a workspace member' do
      @draft_workspace = create_workspaces(state: Workspace::WORKSPACE_STATE[:draft])
      ws_info = {
        workspace_info: [
          { workspace_id: @draft_workspace.display_id, observer_of: [], member_of: [], roles: [] }
        ]
      }
      @draft_ws_member = add_test_esm_agent(@account, ws_info).make_current
      allow(User).to(receive(:current).and_return(@draft_ws_member))
      workspace_field = @account.ticket_fields.find_by(field_type: 'default_workspace') || @account.ticket_fields.new(field_type: 'default_workspace')
      workspace_choices = WorkspaceBlueprint.render_as_hash(Account.current.workspaces.fetch_accessible_workspaces, view: :private_api)
      expect(TicketFieldBlueprintHelperTest.new.choices(workspace_field)).eql?(workspace_choices)
    end

    it 'loads only the published workspace choices when the user is not logged in and workspace preview flag is turned on' do
      @draft_workspace = create_workspaces(state: Workspace::WORKSPACE_STATE[:draft])
      ws_info = {
        workspace_info: [
          { workspace_id: @draft_workspace.display_id, observer_of: [], member_of: [], roles: [] }
        ]
      }
      @draft_ws_member = add_test_esm_agent(@account, ws_info).make_current
      allow(User).to(receive(:current).and_return(nil))
      allow_any_instance_of(Workspace).to receive(:favourite_workspace?).and_return(false)
      workspace_field = @account.ticket_fields.find_by(field_type: 'default_workspace') || @account.ticket_fields.new(field_type: 'default_workspace')
      workspace_choices = WorkspaceBlueprint.render_as_hash(Account.current.workspaces.fetch_accessible_workspaces, view: :private_api)
      expect(TicketFieldBlueprintHelperTest.new.choices(workspace_field)).eql?(workspace_choices)
    end

    it 'returns workspaces ordered by position' do
      workspace_field = @account.ticket_fields.find_by(field_type: 'default_workspace') || @account.ticket_fields.new(field_type: 'default_workspace')
      workspace_choices = WorkspaceBlueprint.render_as_hash(Account.current.workspaces.fetch_accessible_workspaces.reorder(:position), view: :support_v2_choice)
      expect(TicketFieldBlueprintHelperTest.new.choices(workspace_field)).eql?(workspace_choices)
    end
  end

  describe 'itil blue prunt helper for form field' do
    context 'when field type is workspace' do
      it 'loads the workspace choices' do
        workspace_field = @account.ticket_fields.find_by(field_type: 'default_workspace') || @account.ticket_fields.new(field_type: 'default_workspace')
        workspace_choices = WorkspaceBlueprint.render_as_hash(Account.current.workspaces.all_workspaces, view: :private_api)
        expect(ItilFieldBlueprintHelperTest.new.choices(workspace_field, {})).eql?(workspace_choices)
      end
      it 'loads the workspace choices with flag' do
        workspace_field = @account.ticket_fields.find_by(field_type: 'default_workspace') || @account.ticket_fields.new(field_type: 'default_workspace')
        workspace_choices = WorkspaceBlueprint.render_as_hash(Account.current.workspaces.all_workspaces, view: :private_api)
        expect(ItilFieldBlueprintHelperTest.new.choices(workspace_field, {})).eql?(workspace_choices)
      end
    end

    context 'when field type is default_department' do
      it 'loads the department choices' do
        department_field = @account.ticket_fields.find_by(field_type: 'default_department') || @account.ticket_fields.new(field_type: 'default_department')
        department_choices = Itil::Department.get_departments.collect { |dept| { id: dept[0], value: dept[1] } }
        expect(ItilFieldBlueprintHelperTest.new.choices(department_field, { array_format: true })).eql?(department_choices)
      end
    end
  end
end
