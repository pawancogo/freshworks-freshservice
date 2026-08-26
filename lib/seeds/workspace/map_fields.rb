# frozen_string_literal: true
module Seeds
  module Workspace
    class MapFields < Seeds::BaseFixture
      def seed
        workspace = current_workspace
        workspace_id = workspace.display_id
        ::Workspace::FieldMappingHelper.map_all_fields_workspace(workspace_id, workspace) unless workspace.cloned_workspace?
        return unless workspace.template_type == ::Workspace::TEMPLATE_TYPE[:facilities] && !workspace.cloned_workspace?
        field_hash = [{
                        account_id: current_account.id,
                        name: "workplace_location_#{current_account.id}",
                        label: "Workplace Location",
                        label_in_portal: "Workplace Location",
                        description: nil,
                        field_type: "custom_text",
                        position: workspace.ticket_fields.unscope(where: :state).last.position + 1,
                        required: false,
                        visible_in_portal: true,
                        editable_in_portal: true,
                        required_in_portal: false,
                        required_for_closure: false,
                        field_options: nil,
                        choices: [],
                        default: false,
                        workspace_id: workspace_id }]
        ::Helpdesk::TicketField.seed_many(:account_id, :name, :workspace_id, field_hash)
        workspace_field_location = ::Helpdesk::TicketField.find_by({ account_id: current_account.id, workspace_id: workspace_id, name: "workplace_location_#{current_account.id}" })
        ::Helpdesk::TicketFieldWsMapping.create(position: workspace_field_location.position, field_id: workspace_field_location.id, workspace_id: workspace_id)
      end
    end
  end
end
