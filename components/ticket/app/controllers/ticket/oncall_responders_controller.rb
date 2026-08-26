# frozen_string_literal: true

module Ticket
  class OncallRespondersController < Ticket::ApplicationController
    skip_before_action :load_object, :build_object
    before_action :load_parent_ticket, :delegator_validation
    before_action :check_privilege

    def create
      @ticket.ticket_responders_attributes = construct_object_ids
      @ticket.save
      @response_data = { success: true }
      render '/response', status: :ok
    end

    private

    def load_parent_ticket
      @ticket = current_account.tickets.find_by(display_id: params[:ticket_id])
      log_and_render_404 and return unless @ticket
    end

    def construct_object_ids
      {
        group_ids: params[cname][:group_ids],
        user_ids: params[cname][:user_ids]
      }
    end

    def validate_params
      params[cname].permit(:group_ids, :user_ids)
      user_ids = params[cname][:user_ids] || []
      group_ids = params[cname][:group_ids] || []
      responder_validation = OncallResponderValidation.new({group_ids: group_ids, user_ids: user_ids}, @ticket)
      render_errors(responder_validation.errors, responder_validation.error_options) unless responder_validation.valid?
    end

    def delegator_validation
      Rails.logger.info("delegator validation: #{params}")
      responder_delegator = OncallResponderDelegator.new(params[cname], @ticket)
      render_custom_errors(responder_delegator, false) unless responder_delegator.valid?
    end

    def validatable_workspace_id
      @ticket.workspace_id
    end
  end
end
