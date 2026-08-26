# frozen_string_literal: true

module Ticket
  module MajorIncidentConcern
    extend ActiveSupport::Concern
    include Helpdesk::TicketsHelper

    included do
      # Including individual before actions will override any existing ones
      # and to prevent double render errors using the performed? method in the validate_mi_action method.
      before_action(only: [:create], if: :create_mi?) do |c|
        set_mim_request_store
        c.requires_feature :major_incident
        validate_mi_action
      end

      before_action(only: [:promote_to_mi, :demote_mi]) do |c|
        set_mim_request_store
        c.requires_feature :major_incident
        validate_promote_demote_params if public_api?
        validate_mi_action
      end
    end

    private

    def allowed_to_access?
      create_mi? ? api_current_user.privilege?(:mi_create) : super
    end

    def create_mi?
      TicketConstants::MAJOR_INCIDENT == (params.dig('ticket', 'ticket_type') || params['type'] || params.dig('ticket', 'type') )
    end

    def item_valid?
      true
    end

    # performed? is checked here to avoid double render error.
    # item_valid? is checked to avoid 5xx issue on invalid workspace_id.
    def validate_mi_action
      return if performed? || !item_valid?
      mi_validation = ::Ticket::MajorIncidentValidation.new(@item, action_name)
      mi_validation.valid?(action_name.to_sym)
      render_errors(mi_validation.errors, mi_validation.error_options) and return false if mi_validation.errors.present?
    end

    def set_mim_request_store
      Current::MajorIncident.mim_event!
    end

    def permitted_params
      Ticket::ApiTicketConstants::PROMOTE_DEMOTE_FIELDS
    end

    def validate_promote_demote_params
      params[cname] = params[cname].permit(*permitted_params)
      validator = ::Ticket::PromoteDemoteValidation.call(params[cname], action_name)
      render_custom_errors(validator, true) unless validator.valid?
    end
  end
end
