# frozen_string_literal: true

module Central::Sync::Models
  class Ticket < Base
    attr_reader :display_id, :resolved_at, :closed_at

    FILTER_ATTRIBUTES = {
        between: {
            created_at: 'helpdesk_tickets',
            updated_at: 'helpdesk_tickets',
            resolved_at: 'helpdesk_ticket_states',
            closed_at: 'helpdesk_ticket_states'
        },
        in: {
            display_id: 'helpdesk_tickets',
            id: 'helpdesk_tickets'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @display_id = args[:display_id]
      @resolved_at = parse_date(args[:resolved_at])
      @closed_at = parse_date(args[:closed_at])
    end

    private

    def association
      :tickets
    end

    def join_tables
      return [] if resolved_at.blank? && closed_at.blank?
      [:ticket_states]
    end

    def push_to_sqs(entity)
      entity.send(:manual_publish_to_rmq, 'update'.freeze, RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY, {manual_publish: true, skip_comparison: true})
      entity.service_request? && entity.requested_catalog_items&.each do |requested_item|
        requested_item.send(:manual_publish_to_rmq, 'update'.freeze, RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY, {manual_publish: true, skip_comparison: true})
      end
    end
  end
end
