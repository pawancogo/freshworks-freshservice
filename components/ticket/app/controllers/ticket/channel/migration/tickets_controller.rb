# frozen_string_literal: true
module Ticket::Channel::Migration
  class TicketsController < ::Ticket::TicketsController
    include MigrationConcern

    private

    def validation_class
      Ticket::MigrationTicketValidation
    end

    def sanitize_params
      super
      assign_dueby_value if params[cname][:manual_dueby]
      build_ticket_state_attributes
      disassociate_date_attributes
    end

    def action_required
      "migration_#{action_name}"
    end

    def disassociate_date_attributes
      ::Ticket::ApiTicketConstants::TICKET_STATES_ATTRIBUTES.each do |attribute|
        params[cname].delete(attribute) if params[cname].key?(attribute)
      end
    end

    # rubocop:disable  Metrics/AbcSize
    def build_ticket_state_attributes
      ticket_state_values = {}
      params[cname][:updated_at] ||= Time.now.utc.to_datetime
      tkt_assigned_values(ticket_state_values) if params[cname][:responder_id]
      safe_send("tkt_#{::Ticket::ApiTicketConstants::TICKET_STATUS_BY_KEY[params[cname][:status]]}_values" , ticket_state_values) if ::Ticket::ApiTicketConstants::TICKET_STATUS_BY_KEY[params[cname][:status]]
      params[cname].merge!({ticket_states_attributes: ticket_state_values})
    end
    # rubocop:enable  Metrics/AbcSize

    def tkt_assigned_values(ticket_state_values)
      ::Ticket::ApiTicketConstants::TICKET_ASSIGNED_ATTRIBUTES.each do |attribute|
        ticket_state_values[attribute] = params[cname].delete(attribute) || ticket_state_values['first_assigned_at'] || params[cname][:created_at]
      end
    end

    def tkt_closed_values(ticket_state_values)
      ::Ticket::ApiTicketConstants::TICKET_CLOSED_ATTRIBUTES.each do |attribute|
        ticket_state_values[attribute] = params[cname].delete(attribute) || ticket_state_values['closed_at'] || params[cname][:updated_at]
      end
    end

    def tkt_resolved_values(ticket_state_values)
      ::Ticket::ApiTicketConstants::TICKET_RESOLVED_ATTRIBUTES.each do |attribute|
        ticket_state_values[attribute] = params[cname].delete(attribute) || ticket_state_values['resolved_at'] || params[cname][:updated_at]
      end
    end

    def tkt_pending_values(ticket_state_values)
      ::Ticket::ApiTicketConstants::TICKET_PENDING_ATTRIBUTES.each do |attribute|
        ticket_state_values[attribute] = params[cname].delete(attribute) || ticket_state_values['pending_since'] || params[cname][:updated_at]
      end
    end

    def assign_dueby_value
      ::Ticket::ApiTicketConstants::DUE_BY_VALS.each do |atrribute|
        params[cname][atrribute] = fetch_date_diff(params[cname][atrribute] , params[cname][:created_at]) if params[cname][atrribute] && params[cname][:created_at]
      end
    end

    def fetch_date_diff(val, created_at)
      date_diff = Time.parse(val).utc.to_datetime - Time.parse(created_at).utc.to_datetime
      ((date_diff.to_i) < Import::Constants::ALLOWED_DUE_DATE_RANGE) ? val : nil
    end
  end
end
