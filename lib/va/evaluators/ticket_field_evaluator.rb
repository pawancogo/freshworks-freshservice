# frozen_string_literal: true

module Va
  module Evaluators
    class TicketFieldEvaluator < FieldEvaluatorBase
      include Workflow::Evaluators::Helpers
      include Va::EmailHelperMethods

      # Ticket-specific field type constants
      DEFAULT_TICKET_TYPE = "default_ticket_type".freeze

      # Ticket-specific field mappings for customizable choices
      DEFAULT_FIELD_MAPPINGS = {
        DEFAULT_URGENCY => "urgency",
        DEFAULT_IMPACT => "impact",
        DEFAULT_PRIORITY => "priority"
      }.freeze

      # Usage :
      # evaluator = Va::Evaluators::TicketFieldEvaluator.new(Helpdesk::Ticket.find(393))
      # evaluator.evaluate(["category"], [{"parent_value": "ticket_fields","value": "category","field_type": "nested_field","nested_rules": [{"name": "sub_category","value": "","column_name": "sub_category"},{"name": "item_category","value": "","column_name": "item_category"}]}], {})
      # evaluator = Va::Evaluators::TicketFieldEvaluator.new(Helpdesk::Ticket.find(373))
      # evaluator.evaluate(["msf_untitled_1"], [{"name": "id", "operator": "includes", "parent_value": "ticket_fields","value": "msf_untitled_1"}], {})

      protected

      # @return [String] The field collection name for ticket fields
      def field_collection_name
        "ticket"
      end

      # @return [String] The default entity type for ticket fields
      def default_entity_type
        "ticket"
      end

      private

      # Gets field options for ticket fields
      # @param ticket_field [Object] The ticket field object
      # @param account [Account] The current account
      # @param workspace [Workspace] The current workspace
      # @return [Array] Array of field options
      def get_field_options(ticket_field, account, workspace)
        Rails.logger.info "[TICKET_FIELD_EVALUATOR] getting field options for ticket_field: #{ticket_field} and account: #{account} and workspace: #{workspace}"
        field_type = ticket_field.field_type
        Rails.logger.info "[TICKET_FIELD_EVALUATOR] field_type: #{field_type}"
        # Handle picklist field types
        return get_picklist_values(ticket_field) if PICKLIST_FIELD_TYPES.include?(field_type)
        # Handle ticket-specific default field types with mappings
        return get_ticket_customizable_choices(DEFAULT_FIELD_MAPPINGS[field_type]) if DEFAULT_FIELD_MAPPINGS.key?(field_type)
        # Try common field options
        common_options = get_common_field_options(field_type, ticket_field, account, workspace, "ticket")
        Rails.logger.info "[TICKET_FIELD_EVALUATOR] common_options: #{common_options}"
        return common_options if common_options.present?
        # Handle ticket-specific field types
        handle_ticket_specific_field(field_type, account)
      end

      # Handles ticket-specific field types
      # @param field_type [String] The field type
      # @param account [Account] The current account
      # @return [Array] Array of field options
      def handle_ticket_specific_field(field_type, account)
        Rails.logger.info "[TICKET_FIELD_EVALUATOR] handling ticket-specific field for field_type: #{field_type} and account: #{account}"
        case field_type
        when DEFAULT_TICKET_TYPE
          get_ticket_type_options(account)
        else
          []
        end
      end

      # Gets ticket customizable choices
      # @param field_mapping [String] The field mapping
      # @return [Array] Array of ticket customizable choices
      def get_ticket_customizable_choices(field_mapping)
        Rails.logger.info "[TICKET_FIELD_EVALUATOR] getting ticket customizable choices for field_mapping: #{field_mapping}"
        return [] if field_mapping.blank?
        unless defined?(TicketConstants)
          Rails.logger.warn "Failed to get ticket customizable choices for #{field_mapping}: uninitialized constant TicketConstants"
          return []
        end
        return [] unless TicketConstants.respond_to?(:ticket_customizable_choices)
        begin
          TicketConstants.ticket_customizable_choices(AGENT_CHOICES, field_mapping)
        rescue => e
          Rails.logger.warn "Failed to get ticket customizable choices for #{field_mapping}: #{e.message}"
          []
        end
      end

      # Gets ticket type options
      # @param account [Account] The current account
      # @return [Array] Array of ticket type options
      def get_ticket_type_options(account = nil)
        Rails.logger.info "[TICKET_FIELD_EVALUATOR] getting ticket type options for account: #{account}"
        account ||= Account.current
        return [] unless account
        return [] unless account.respond_to?(:ticket_types_from_cache)
        begin
          account.ticket_types_from_cache.map { |c| [c.value, c.id] }
        rescue => e
          Rails.logger.warn "Failed to get ticket type options: #{e.message}"
          []
        end
      end
    end
  end
end
