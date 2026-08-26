# frozen_string_literal: true
module Seeds
  module Helper
    module TicketFields
      def seed_ticket_fields_data(ticket_type_picklist_values)

        FlexifieldDef.seed(:account_id, :module) do |s|
          s.account_id = current_account.id
          s.module = "Ticket"
          s.name = "Ticket_#{current_account.id}"
          s.active = true
        end

        return if current_account.cloned_account?
        seed_ticket_fields(ticket_fields_data)
        seed_ticket_type_picklist_values(ticket_type_picklist_values)
        seed_ticket_fields(planning_fields_data, current_account.ticket_fields.unscope(:includes).last.position)

        category_nested_fields = [{ name: 'sub_category', label: 'Sub-Category', description: 'Ticket Sub Category', level: 2 },
                                  { name: 'item_category', label: 'Item', description: 'Ticket Item', level: 3 }]
        category_id = Helpdesk::TicketField.category_field.id

        Helpdesk::NestedTicketField.seed_many(:account_id, :name, build_category_nested_fields(category_nested_fields, category_id))
      end

      private

      def ticket_fields_data
        ticket_fields = [
          { name: "requester", label: "Requester", description: "Ticket requester",
            required: true, visible_in_portal: true, editable_in_portal: true,
            required_in_portal: true, field_options: { "portalcc" => false, "portalcc_to" => "company" } },

          { name: "subject", label: "Subject", description: "Ticket subject",
            required: true, visible_in_portal: true, editable_in_portal: true,
            required_in_portal: true },

          { name: "source", label: "Source", description: "Ticket source",
            field_options: { "visible_to_agents" => true } },

          { name: "status", label: "Status", description: "Ticket status",
            required: true, visible_in_portal: true },

          { name: "urgency", label: "Urgency", description: "Ticket urgency",
            required: false },

          { name: "impact", label: "Impact", description: "Ticket impact",
            required: false },

          { name: "priority", label: "Priority", description: "Ticket priority",
            required: true },

          { name: "group", label: "Group", description: "Ticket group" },

          { name: "agent", label: "Assigned to", description: "Agent",
            visible_in_portal: true },

          { name: "department", label: "Department",
            description: "Select the department, the ticket belongs to.",
            visible_in_portal: false, editable_in_portal: false },

          { name: "description", label: "Description", description: "Ticket description",
            required: true, visible_in_portal: true, editable_in_portal: true,
            required_in_portal: true },

          { name: "category", label: "Category", description: "Ticket category" }

        ]
        ticket_fields << { name: 'ticket_type', label: 'Type', description: 'Ticket type', required: false, position: 3 }
        ticket_fields << { name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', visible_in_portal: false }
        ticket_fields
      end

      def seed_ticket_fields(ticket_fields_data, position = 0)
        ticket_fields = build_ticket_fields(ticket_fields_data, position)
        Helpdesk::TicketField.import! ticket_fields, validate: false, on_duplicate_key_update: [:name]
      end

      def build_ticket_fields(ticket_fields_data, position)
        ticket_fields = []
        i = 0
        while i < ticket_fields_data.length
          f = ticket_fields_data[i]
          field = create_ticket_field(f, position + i)
          ticket_fields << field
          i += 1
        end
        ticket_fields
      end

      # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder
      def create_ticket_field(field, pos)
        f = Helpdesk::TicketField.new(
          name: field[:name],
          label: field[:label],
          label_in_portal: field[:label_in_portal] || field[:label],
          description: field[:description],
          field_type: (field[:field_type] || "default_#{field[:name]}"),
          position: (field[:position] || pos + 1),
          required: field[:required] || false,
          visible_in_portal: field[:visible_in_portal] || false,
          editable_in_portal: field[:editable_in_portal] || false,
          required_in_portal: field[:required_in_portal] || false,
          required_for_closure: field[:required_for_closure] || false,
          api_name: field[:label].parameterize(separator: '_'),
          state: (field[:state] || Helpdesk::TicketField::FIELD_STATES[:active]),
          choices: field[:choices] || [],
          field_options: field[:field_options],
          default: true,
          workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        f.created_by = User.current.id
        f.updated_by = User.current.id
        f
      end

      # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder

      def seed_ticket_type_picklist_values(ticket_type_picklist_values)
        current_account.ticket_fields.unscope(:includes, :order).find_by(field_type: 'default_ticket_type').picklist_values.create(ticket_type_picklist_values)
      end

      def planning_fields_data
        [
          { name: "planned_start_date", label: "Planned Start Date", description: "Planned Start Date", state: Helpdesk::TicketField::FIELD_STATES[:inactive] },
          { name: "planned_end_date", label: "Planned End Date", description: "Planned End Date", state: Helpdesk::TicketField::FIELD_STATES[:inactive] },
          { name: "planned_effort", label: "Planned Effort", description: "Planned Effort", state: Helpdesk::TicketField::FIELD_STATES[:inactive] }
        ]
      end

      def build_category_nested_fields(category_nested_fields, category_id)
        result = []
        i = 0
        while i < category_nested_fields.length
          f = category_nested_fields[i]
          result << {
            account_id: current_account.id,
            ticket_field_id: category_id,
            name: f[:name],
            label: f[:label],
            label_in_portal: f[:label],
            description: f[:description],
            level: f[:level],
            workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          }
          i += 1
        end
        result
      end
    end
  end
end
