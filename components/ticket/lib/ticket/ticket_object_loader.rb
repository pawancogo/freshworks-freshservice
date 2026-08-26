# frozen_string_literal: true

module Ticket
  module TicketObjectLoader
    extend ActiveSupport::Concern
    include ArchivalConcern
    include Ticket::TicketConcern
    include RenderRequestConcern

    ARCHIVED_LOAD_LEGO_OBJECT = [:show, :unarchive]

    def load_object
      return access_denied if ember_or_native_mobile_show? && !api_current_user
      log_and_render_404 unless ticket_object
    end

    def ember_or_native_mobile_show?
      @ember_or_native_mobile_show ||= ember_or_native_mobile? && show?
    end

    def ticket_object
      @item ||= begin
                  ticket_obj = scoper.find_by(display_id: params[:id]) || fetch_archived_entity(params[:id], true)
                  ticket_obj = Helpdesk::Archived::Ticket.load_archived_associations(ticket_obj.display_id) if ticket_obj && ticket_obj.is_a?(Helpdesk::Archived::Ticket) && ARCHIVED_LOAD_LEGO_OBJECT.include?(action)
                  ticket_obj
                end
    end

    def after_load_object
      return true if shared_ticket_allowed?
      return render_redirect_error(:access_denied, 403, 'ticket_support_portal') if restricted_ticket_access?
      return false unless valid_object_state_and_permissions?
      return unless ::Ticket::ApiTicketConstants::NO_PARAM_ROUTES.include?(action_name) && params[cname].present?
      render_request_error :no_content_required, 400
    end

    def verify_ticket_permission_action?
      ::Ticket::ApiTicketConstants::TICKET_PERMISSION_ACTIONS.each do |action_name|
        return true if action_called?(action_name)
      end
    end

    def action_called?(action)
      @action_called ||= current_action?(action)
    end

    def shared_ticket?
      @item.sharer_access?(current_user)
    end

    def shared_ticket_allowed_api?
      private_ember_show_api? || current_action?('tabs') || current_action?('adjacent_tickets') || current_action?('latest_note')
    end

    def private_ember_show_api?
      @private_ember_show_api ||= ember_source? && show?
    end

    def verify_object_state
      action_scopes = ::Ticket::ApiTicketConstants::SCOPE_BASED_ON_ACTION[action_name] || {}
      action_scopes.each_pair do |scope_attribute, value|
        item_value = @item.send(scope_attribute)
        if item_value != value
          # Rails.logger.debug "Ticket display_id: #{@item.display_id} with #{scope_attribute} is #{item_value}"
          # Render 405 in case of update/delete as it acts on ticket endpoint itself
          # And User will be able to GET the same ticket via Show
          # other URLs such as tickets/id/restore will result in 404 as it is a separate endpoint
          (update? || destroy?) ? render_405_error(['GET']) : head(:not_found)
          return false
        end
      end
      true
    end

    def render_redirect_error(code, status, redirect_location)
      @error = RequestError.new(code)
      log_error_response @error
      @response_data = {
        code: code,
        redirect_location: redirect_location
      }
      render ::Ticket::ApiTicketConstants::RENDER_RESPONSE, status: status
    end

    def archived_ticket?
      params[:archived] || false
    end

    def scoper
      archived_ticket? ? current_account.archived_tickets : current_account.tickets
    end

    def shared_ticket_allowed?
      shared_ticket_allowed_api? && shared_ticket?
    end

    def restricted_ticket_access?
      ember_or_native_mobile_show? && @item.restricted_in_helpdesk?(current_user)
    end

    def valid_object_state_and_permissions?
      verify_object_state && (!verify_ticket_permission_action? || verify_ticket_permission)
    end
  end
end
