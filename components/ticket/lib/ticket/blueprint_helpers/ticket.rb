# frozen_string_literal: true

module Ticket
  module BlueprintHelpers
    module Ticket
      MAX_CHILD_TICKETS_COUNT = 50
      include Support::EmployeeOnboardingHelper
      include Support::EmployeeOffboardingHelper
      include ::Journeys::RequestAssociationConcern

      def support_url(ticket)
        ServiceBot::Helpers::Ticket::UrlHelper.support_ticket_url(ticket)
      end

      def get_related_tickets(ticket)
        return {} if ticket.orphan_ticket?
        ticket.minor_ticket? ? get_parent_id(ticket) : get_child_ticket_details(ticket)
      end

      def created_within_business_hours?(ticket)
        old_time_zone = Time.zone
        BusinessCalendar.set_time_zone(ticket.group)
        created_within_business_hours = ticket.action_occured_in_bhrs?(ticket.created_at, ticket.group)
        Time.zone = old_time_zone
        created_within_business_hours
      end

      def onboarding_context(ticket)
        @multiselect_fields = JSON.parse(Account.current.employee_onboarding_form.reload.actor_form(FormService::EmpOnboardingConstants::INITIATOR).multi_select_fields.to_json)
        @multiselect_field_values = {}
        construct_onb_field_data(ticket.onboarding_data.field_data)
        result_hash = { fields: @res_data.map { |item| [item[:name], item[:value]] }.to_h }
        lookup_values = @datasource_value_hash.present? ? get_api_source_values(@datasource_value_hash) : {}
        result_hash[:lookup_values] = @bo_value_hash.present? ? lookup_values.merge!(bo_values(@bo_value_hash)) : lookup_values
        result_hash
      end

      def offboarding_context(ticket)
        @multiselect_fields = JSON.parse(Account.current.employee_offboarding_form.reload.actor_form(Offboarding::Constants::INITIATOR).multi_select_fields.to_json)
        @multiselect_field_values = {}
        construct_offb_field_data(ticket.offboarding_data.field_data)
        result_hash = { fields: @res_data.map { |item| [item[:name], item[:value]] }.to_h }
        lookup_values = @datasource_value_hash.present? ? get_api_source_values(@datasource_value_hash) : {}
        result_hash[:lookup_values] = @bo_value_hash.present? ? lookup_values.merge!(bo_values(@bo_value_hash)) : lookup_values
        result_hash
      end

      def get_journey_requests(ticket)
        return unless Account.current.journeys_enabled?
        Rails.logger.info("Fetching journey requests for ticket #{ticket.id}")
        journey_data = get_journey_request_data(ticket)
        render_journey_request_blueprint(journey_data)
      end

      def get_journey_data(ticket)
        return unless Account.current.journeys_enabled?
        Rails.logger.info("Fetching journey data for ticket #{ticket.display_id}")
        journey_fields = Journeys::JourneyService.new.get_journey_data_response(ticket.display_id)
        return nil if journey_fields.blank?
        # Transform the array of field data into grouped form objects to avoid duplicate field_label conflicts
        # Returns: [{form_name: "Form1", fields: {"label1" => "value1"}}, {form_name: "Form2", fields: {"label1" => "value2"}}]
        format_journey_data(journey_fields)
      end

      private

      def format_journey_data(journey_fields)
        grouped_fields = journey_fields.each_with_object({}) do |field, result|
          form_name = field['form_name']
          field_label = field['field_label']
          next if form_name.blank? || field_label.blank?

          result[form_name] ||= {}
          result[form_name][field_label] = field['field_value']
        end

        grouped_fields.map do |form_name, fields|
          { form_name: form_name, fields: fields }
        end
      end

      def get_parent_id(ticket)
        { parent_id: Account.current.ticket_archival? ? (ticket.major_ticket&.from_non_archived_ws&.display_id || ticket.major_archived_ticket&.from_non_archived_ws&.display_id) : ticket.major_ticket&.from_non_archived_ws&.display_id }
      end

      def get_child_ticket_details(ticket) # Status, Priority, Agent, Requester
        tickets = ticket.minor_tickets.exclude_archived_ws.includes(:responder, :requester).first(MAX_CHILD_TICKETS_COUNT) # eager loading responder & requester to avoid N+1 queries
        ticket_ids = tickets.map(&:display_id)
        if Account.current.ticket_archival?
          archived_tickets = ticket.minor_archived_tickets.exclude_archived_ws.includes(:responder, :requester)
          remaining_count = MAX_CHILD_TICKETS_COUNT - ticket_ids.size
          if remaining_count > 0
            archived_tickets = archived_tickets.first(remaining_count)
            archived_ticket_ids = archived_tickets.map(&:display_id)
            ticket_ids += archived_ticket_ids
            tickets += archived_tickets
          end
        end
        {
          child_ids: ticket_ids,
          child_tickets_details: ::Ticket::TicketBlueprint.render_as_hash(tickets, view: :related_ticket_info)
        }
      end
    end
  end
end
