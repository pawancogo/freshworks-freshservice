# frozen_string_literal: true

module Ticket
  class MajorIncidentValidation < ApiValidation
    attr_accessor :item, :action_name

    validate :validate_promote_type, if: :promote_to_mi_api?
    validate :validate_demote_type, if: :demote_mi_api?
    validate :validate_status, if: :promote_demote_api?
    validate :validate_deleted, if: :promote_demote_api?
    validate :validate_spam, if: :promote_demote_api?
    validate :validate_type_field

    def initialize(item, action_name)
      @item = item
      @action_name = action_name
      @error_options ||= {}
    end

    private

    def promote_to_mi_api?
      action_name.to_s == 'promote_to_mi'
    end

    def demote_mi_api?
      action_name.to_s == 'demote_mi'
    end

    def promote_demote_api?
      promote_to_mi_api? || demote_mi_api?
    end

    def validate_promote_type
      append_error(
        private_api? ? :ticket_type : :type,
        :invalid_mi_action,
        { message: 'invalid_mi_action', code: 'invalid_mi_action', action: 'promote', original_type: item.ticket_type, desire_type: TicketConstants::MAJOR_INCIDENT }
      ) unless item.incident?
    end

    def validate_demote_type
      append_error(
        private_api? ? :ticket_type : :type,
        :invalid_mi_action,
        { message: 'invalid_mi_action', code: 'invalid_mi_action', action: 'demote', original_type: item.ticket_type, desire_type: TicketConstants::INCIDENT }
      ) unless item.major_incident?
    end

    def validate_status
      append_error(
        private_api? ? :ticket_type : :type,
        :invalid_ticket_action,
        { message: 'invalid_ticket_action', code: 'invalid_ticket_action', action: promote_demote_action, condition: 'inactive' }
      ) unless item.active?
    end

    def validate_deleted
      append_error(
        private_api? ? :ticket_type : :type,
        :invalid_ticket_action,
        { message: 'invalid_ticket_action', code: 'invalid_ticket_action', action: promote_demote_action, condition: 'deleted' }
      ) if item.deleted?
    end

    def validate_spam
      append_error(
        private_api? ? :ticket_type : :type,
        :invalid_ticket_action,
        { message: 'invalid_ticket_action', code: 'invalid_ticket_action', action: promote_demote_action, condition: 'spam' }
      ) if item.spam?
    end

    def validate_type_field
      append_error(
        private_api? ? :ticket_type : :type,
        :major_incident_type_disabled,
        { message: 'major_incident_type_disabled', code: 'major_incident_type_disabled' }
      ) unless valid_mi_tkt_type?
    end

    def append_error(field, error, error_option)
      errors.add(field, error, **error_option)
    end

    def promote_demote_action
      'promote/demote'
    end

    def valid_mi_tkt_type?
      @item.workspace.major_incident_enabled?
    end
  end
end
