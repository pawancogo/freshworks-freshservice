# frozen_string_literal: true

module Integration
  module Admin
    # ════════════════════════════════════════════════════════════════════════
    # Business Rules API Helper
    #
    # Private API CRUD operations for ticket and change business rules.
    # Routes: /api/_/business_rules, /api/_/change_business_rules
    # Workspace-scoped: /api/_/ws/:workspace_id/business_rules
    # ════════════════════════════════════════════════════════════════════════
    module BusinessRulesApiHelper
      include Integration::BaseApiHelper

      TICKET_BR_PATH = '/api/_/business_rules'
      CHANGE_BR_PATH = '/api/_/change_business_rules'

      # ════════════════════════════════════════════════════════════════════
      # Ticket Business Rules
      # ════════════════════════════════════════════════════════════════════

      # Create a ticket business rule.
      #
      # @param headers [Hash] request headers (must include HTTP_COOKIE)
      # @param workspace_id [Integer, nil] workspace display_id for ws-scoped route
      # @param attrs [Hash] business rule attributes
      # @return [Hash] parsed JSON response body
      def create_ticket_business_rule(headers:, workspace_id: nil, **attrs)
        path = workspace_id ? "/api/_/ws/#{workspace_id}/business_rules" : TICKET_BR_PATH
        payload = { business_rule: default_ticket_br_attrs.merge(attrs) }
        post path, params: payload.to_json, headers: headers
        parse_response_body
      end

      # Create a ticket business rule, raising on non-success.
      #
      # @param headers [Hash] request headers
      # @param workspace_id [Integer, nil] workspace display_id
      # @param attrs [Hash] business rule attributes
      # @return [Hash] parsed JSON response body
      def create_ticket_business_rule!(headers:, workspace_id: nil, **attrs)
        create_ticket_business_rule(headers: headers, workspace_id: workspace_id, **attrs)
        parse_response_body!
      end

      # List all ticket business rules.
      #
      # @param headers [Hash] request headers
      # @param workspace_id [Integer, nil] workspace display_id
      # @return [Hash] parsed JSON response body
      def list_ticket_business_rules(headers:, workspace_id: nil)
        path = workspace_id ? "/api/_/ws/#{workspace_id}/business_rules" : TICKET_BR_PATH
        get path, headers: headers.except('Content-Type')
        parse_response_body
      end

      # Show a single ticket business rule.
      #
      # @param id [Integer] business rule id
      # @param headers [Hash] request headers
      # @param workspace_id [Integer, nil] workspace display_id
      # @return [Hash] parsed JSON response body
      def view_ticket_business_rule(id:, headers:, workspace_id: nil)
        path = workspace_id ? "/api/_/ws/#{workspace_id}/business_rules/#{id}" : "#{TICKET_BR_PATH}/#{id}"
        get path, headers: headers.except('Content-Type')
        parse_response_body
      end

      # Update a ticket business rule.
      #
      # @param id [Integer] business rule id
      # @param headers [Hash] request headers
      # @param workspace_id [Integer, nil] workspace display_id
      # @param attrs [Hash] attributes to update
      # @return [Hash] parsed JSON response body
      def update_ticket_business_rule(id:, headers:, workspace_id: nil, **attrs)
        path = workspace_id ? "/api/_/ws/#{workspace_id}/business_rules/#{id}" : "#{TICKET_BR_PATH}/#{id}"
        payload = { business_rule: attrs }
        put path, params: payload.to_json, headers: headers
        parse_response_body
      end

      # Delete a ticket business rule.
      #
      # @param id [Integer] business rule id
      # @param headers [Hash] request headers
      # @param workspace_id [Integer, nil] workspace display_id
      def delete_ticket_business_rule(id:, headers:, workspace_id: nil)
        path = workspace_id ? "/api/_/ws/#{workspace_id}/business_rules/#{id}" : "#{TICKET_BR_PATH}/#{id}"
        delete path, headers: headers.except('Content-Type')
      end

      # ════════════════════════════════════════════════════════════════════
      # Change Business Rules
      # ════════════════════════════════════════════════════════════════════

      # Create a change business rule.
      #
      # @param headers [Hash] request headers
      # @param workspace_id [Integer, nil] workspace display_id
      # @param attrs [Hash] business rule attributes
      # @return [Hash] parsed JSON response body
      def create_change_business_rule(headers:, workspace_id: nil, **attrs)
        path = workspace_id ? "/api/_/ws/#{workspace_id}/change_business_rules" : CHANGE_BR_PATH
        payload = { change_business_rule: default_change_br_attrs.merge(attrs) }
        post path, params: payload.to_json, headers: headers
        parse_response_body
      end

      # Create a change business rule, raising on non-success.
      #
      # @param headers [Hash] request headers
      # @param workspace_id [Integer, nil] workspace display_id
      # @param attrs [Hash] business rule attributes
      # @return [Hash] parsed JSON response body
      def create_change_business_rule!(headers:, workspace_id: nil, **attrs)
        create_change_business_rule(headers: headers, workspace_id: workspace_id, **attrs)
        parse_response_body!
      end

      # List all change business rules.
      #
      # @param headers [Hash] request headers
      # @param workspace_id [Integer, nil] workspace display_id
      # @return [Hash] parsed JSON response body
      def list_change_business_rules(headers:, workspace_id: nil)
        path = workspace_id ? "/api/_/ws/#{workspace_id}/change_business_rules" : CHANGE_BR_PATH
        get path, headers: headers.except('Content-Type')
        parse_response_body
      end

      # Show a single change business rule.
      #
      # @param id [Integer] business rule id
      # @param headers [Hash] request headers
      # @param workspace_id [Integer, nil] workspace display_id
      # @return [Hash] parsed JSON response body
      def view_change_business_rule(id:, headers:, workspace_id: nil)
        path = workspace_id ? "/api/_/ws/#{workspace_id}/change_business_rules/#{id}" : "#{CHANGE_BR_PATH}/#{id}"
        get path, headers: headers.except('Content-Type')
        parse_response_body
      end

      # Update a change business rule.
      #
      # @param id [Integer] business rule id
      # @param headers [Hash] request headers
      # @param workspace_id [Integer, nil] workspace display_id
      # @param attrs [Hash] attributes to update
      # @return [Hash] parsed JSON response body
      def update_change_business_rule(id:, headers:, workspace_id: nil, **attrs)
        path = workspace_id ? "/api/_/ws/#{workspace_id}/change_business_rules/#{id}" : "#{CHANGE_BR_PATH}/#{id}"
        payload = { change_business_rule: attrs }
        put path, params: payload.to_json, headers: headers
        parse_response_body
      end

      # Delete a change business rule.
      #
      # @param id [Integer] business rule id
      # @param headers [Hash] request headers
      # @param workspace_id [Integer, nil] workspace display_id
      def delete_change_business_rule(id:, headers:, workspace_id: nil)
        path = workspace_id ? "/api/_/ws/#{workspace_id}/change_business_rules/#{id}" : "#{CHANGE_BR_PATH}/#{id}"
        delete path, headers: headers.except('Content-Type')
      end

      private

      def default_ticket_br_attrs
        {
          module_type: 'ticket',
          user_type: 'agent',
          form_type: 'new_form',
          rule_type: 'both',
          state: 'active',
          is_reversible: true,
          is_validation: true
        }
      end

      def default_change_br_attrs
        {
          module_type: 'change',
          user_type: 'agent',
          form_type: 'new_form',
          rule_type: 'both',
          state: 'active',
          is_reversible: true,
          is_validation: true
        }
      end
    end
  end
end
