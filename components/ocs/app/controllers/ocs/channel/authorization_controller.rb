# frozen_string_literal: true

module Ocs
  module Channel
    class AuthorizationController < ApiApplicationController
      skip_before_action :check_privilege, only: :show
      before_action :load_object, only: :show

      # Handles claims for different object types.
      # Params:
      # - `params[:object_type]`: (Required) Type of object to fetch claims for (e.g., 'calendar').
      # - `params[:object_id]`: (Optional) Specific Object ID for the claims, for schedule it will be schedule_id and for ticket it will be ticket_display_id.
      # - `params[:user_id]`: (Required) User ID of the signed-in user.
      #
      # Returns: Array of claims or IDs related to the object type (e.g., [123, 456, 789]).
      def show
        object_type = params[:object_type]
        service = claim_service(object_type)
        response = service&.call
        if response
          render_data(response, status: :ok)
        else
          render_data({ error: "Unsupported object type: #{object_type}" }, status: :unprocessable_entity)
        end
      end

      private

      def load_object
        @user = scoper.find_by(id: params[:user_id].to_i)&.make_current
        log_and_render_404 unless @user
      end

      def scoper
        current_account.users
      end

      def claim_service(object_type)
        case object_type
        when 'calendar'
          Services::CalendarAuthorizationService.new(schedule_id: params[:object_id]&.to_i)
        when 'ticket'
          Services::TicketAuthorizationService.new(ticket_display_id: params[:object_id]&.to_i)
        else
          nil
        end
      end
    end
  end
end
