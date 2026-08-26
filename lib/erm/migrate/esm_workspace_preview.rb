# frozen_string_literal: true
module Erm
  module Migrate
    class EsmWorkspacePreview
      def self.post_execute!(args = {})
        account_id = Account.current.workspaces
                             .where(state: [0, 1])
                             .where.not(display_id: 1)
                             .having('COUNT(CASE WHEN state = 0 THEN 1 END) = 1')
                             .having('COUNT(CASE WHEN state = 1 THEN 1 END) = 1').exists?

        if account_id
          update_ticket_fields(true)
          update_change_fields(true)
        end
        true
      end
      def self.update_ticket_fields(input)
        workspace_field = Account.current.ticket_fields.find_by(field_type: 'default_workspace')
        workspace_field.visible_in_portal = input
        workspace_field.editable_in_portal = input
        workspace_field.required_in_portal = input
        workspace_field.save
        Account.current.clear_ticket_fields_from_cache
      end

      def self.update_change_fields(input)
        change_workspace_field = Account.current.change_fields.find_by(field_type: 'default_workspace')
        field_options = JSON.parse(change_workspace_field[:field_options]) rescue {} if change_workspace_field[:field_options]
        field_options ||= {}
        field_options['meta'] ||= {}
        field_options['meta'].merge!({ visible_in_portal: input, editable_in_portal: input, required_in_portal: input }.deep_stringify_keys!)
        change_workspace_field.field_options = field_options
        change_workspace_field.save
        Account.current.clear_change_fields_from_cache
      end
    end
  end
end
