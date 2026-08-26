# frozen_string_literal: true

module Ticket
  module ServiceObjects
    class TicketCollaboration
      attr_reader :item

      def initialize(ticket)
        @item = ticket
      end

      def default_fields_collaboration(agent_scope)
        workspace.ticket_fields_from_cache.each_with_object([])  do |field_obj, array|
          next unless field_obj.default? && Itil::CustomReports::Constants::ReportConstants::LOCAL_HIT_FIELDS.exclude?(field_obj.field_type.to_sym) && (field_obj.visible_in_portal? || agent_scope)
          name = Helpdesk::TicketField::DEFAULT_FIELDS_COLLABORATION_MAPPING[field_obj.name] || field_obj.field_name
          array << fields_hash(field_obj, name, true)
          field_obj.nested_fields.map { |nested_fields_obj| array << fields_hash(nested_fields_obj, nested_fields_obj.name, true) } if field_obj.field_type.eql? ('default_category')
        end
      end

      def view_all_fields_collaboration
        workspace.ticket_fields_scoper.includes(:nested_ticket_fields).send(:customer_visible).each_with_object([])  do |field_obj, array|
          next if Itil::CustomReports::Constants::ReportConstants::LOCAL_HIT_FIELDS.include?(field_obj.field_type.to_sym)
          if field_obj.section_field?
            field_sec_obj = field_obj.section_fields.first.section.ticket_parent_field
            next unless field_sec_obj.visible_in_portal
          end
          name = Helpdesk::TicketField::DEFAULT_FIELDS_COLLABORATION_MAPPING[field_obj.name] || field_obj.name
          array << fields_hash(field_obj, name, field_obj.default?)
          field_obj.nested_fields.map { |nested_fields_obj| array << fields_hash(nested_fields_obj, nested_fields_obj.name, field_obj.default?) } if field_obj.field_type.eql? ('nested_field')
        end
      end

      def workspace
        @_workspace ||= item.workspace
      end
      
      def fields_hash(field_obj, name, default)
        {
          label: field_obj.label,
          value: default ? item.send(name) : item.custom_field[name],
          type: field_obj.field_type&.sub('custom_', '')
        }
      end
    end
  end
end