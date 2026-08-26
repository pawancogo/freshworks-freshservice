# frozen_string_literal: true

module Journeys
  module RequestAssociationConcern
    extend ActiveSupport::Concern

    # Method to define the association type for journey requests
    # Can be overridden by including entities to customize the association type
    def journey_request_association_type
      Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:journey_request]
    end

    def should_associate_request?(primary_item, source_entity_id)
      Rails.logger.info("Request association enabled for ticket #{primary_item.id} with source_id: #{source_entity_id}")
      return primary_item.source == TicketConstants::SOURCE_KEYS_BY_TOKEN[:journey] &&
        Account.current.journeys_enabled? && source_entity_id.present?
    end

    def associate_request(primary_item, source_entity_id)
      return unless should_associate_request?(primary_item, source_entity_id)

      # Use MultiAssociationService to create the association in itil_module_mappings table
      # Primary item: Ticket, Secondary item: JourneyRequest
      Itil::MultiAssociationService.call(
        base_item: primary_item,
        associated_items: [source_entity_id],
        associated_item_type: journey_request_association_type,
        action: :link
      )
    rescue => e
      Rails.logger.error("Error while creating request association: #{e.message}")
      raise e
    end

    def should_delete_request_association?(source_entity_id)
      Account.current.journeys_enabled? && source_entity_id.blank?
    end

    def delete_request_association(primary_item, source_entity_id)
      return unless should_delete_request_association?(source_entity_id)

      # Find and delete entries in itil_module_mappings table
      associations = Itil::ModuleMapping.where(
        primary_item_id: primary_item.id,
        primary_item_type: primary_item.class.name,
        secondary_item_type: journey_request_association_type
      )

      if associations.exists?
        deleted_count = associations.destroy_all
        Rails.logger.info("Successfully deleted #{deleted_count} request associations for ticket #{primary_item.id}")
      else
        Rails.logger.info("No request associations found for ticket #{primary_item.id}")
      end
    rescue => e
      Rails.logger.error("Error deleting request association: #{e.message}")
      NewRelic::Agent.notice_error(e, custom_params: {
        source_entity_id: source_entity_id,
        primary_item: primary_item.id
      })
    end

    def find_journey_request_for_ticket(primary_item)
      return nil unless Account.current.journeys_enabled?

      Itil::ModuleMapping.find_by(
        account_id: primary_item.account_id,
        primary_item_id: primary_item.id,
        primary_item_type: primary_item.class.name,
        secondary_item_type: journey_request_association_type
      )
    end

    def get_journey_request_data(ticket)
      association = find_journey_request_for_ticket(ticket)
      return nil unless association&.secondary_item_id
      association.secondary_requestable
    end

    def render_journey_request_blueprint(journey_data, view: :ticket_assoc_response)
      return [] if journey_data.nil?
      data = journey_data.is_a?(Array) ? journey_data : [journey_data]
      ::Journeys::JourneyRequestBlueprint.render_as_hash(data, { view: view })
    end

    def render_user_data(journey)
      return {} unless journey&.requester
      ::UserBlueprint.render_as_hash(journey.requester, { view: :service_bot })
    end
  end
end
