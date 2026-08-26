# frozen_string_literal: true

module Helpdesk
  class Archived::Ticket
    module CentralV2Methods
      extend ActiveSupport::Concern
    # Combinations of archival payload_type
    # archived_ticket_create - When we archive a ticket with worker
    # archived_ticket_destroy - When we unarchive a ticket
    # ticket_destroy - When we destroy a archived ticket
    # ticket_update - When an archived ticket update payload is being send for major-minor archived ticket
    def central_v2_operation
      destroyed? ? :destroy : :update
    end

    def event_info_for_central_v2
      event_info = super
      event_info.merge!(action_in_bhrs: action_in_bhrs?) unless destroyed?
      event_info
    end

    def collect_properties_v2
      params = super
      params.merge!(
        archived: true,
        parent_class_name: 'Helpdesk::Ticket'
      )
    end

    def push_archival_central_payload
      params = collect_properties_v2
      # handle archived_ticket_create payload

      central_params = params.merge(
        central_properties: (params[:central_properties].merge(is_archived: true)),
        payload_type: 'archived_ticket_create',
        central_operation: 'update',
        central_changes: (params[:central_changes].merge!({model_changes: {is_archived: true}}))
      )
      push_to_central_v2(central_params)
    end

    def destroy_archived_entities
      params = collect_properties_v2
      # handle archived_ticket_destroy payload
      central_params = params.merge(
        central_properties: (params[:central_properties].merge!(is_archived: false)),
        payload_type: 'archived_ticket_destroy',
        central_operation: 'destroy',
        central_changes: (params[:central_changes].merge!({model_changes: {is_archived: false}}))
      )
      push_to_central_v2(central_params)
    end
    end
  end
end
