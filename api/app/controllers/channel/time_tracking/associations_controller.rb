# frozen_string_literal: true
module Channel
  module TimeTracking
    class AssociationsController < ApiApplicationController
      include Channel::Common::TcprAssociationConcern
      include Channel::TimeTracking::AssociationsConstants
      include ::TimeTracking::RenderConcern

      skip_before_action :load_object, only: %i[workable agent tickets]
      before_action :validate_account_in_jwt
      before_action :validate_required_params, only: [:workable, :tickets]
      before_action :load_parent_object, :check_privilege, except: [:agent, :tickets]
      before_action :load_item_ids, only: %i[tickets]

      def workable
        @task = current_account.itil_tasks.where(display_id: params[:workable_id], taskable_id: @parent.id, taskable_type: @parent.class.name).first
        return render_error_and_return(:record_not_found, 404) unless @task

        render_view(Itil::ItTaskBlueprint, @task, 200, { view: :time_tracking_workable_association, root: :workable })
      end

      def agent
        access_denied and return unless current_user.agent?
        render_data(agent_additional_fields(current_user))
      end

      private

      # Legacy: when Redis CHANNEL_API_JWT_ENFORCED is off, force JWT for this controller.
      # When Redis is on, use base flow (channel_api? || channel_private_api?) with except_actions.
      def force_jwt_auth?
        return super if channel_api_jwt_enforced?

        true
      end

      def validate_required_params
        required_params = action.eql?(:tickets) ? REQUIRED_TCPR_PARAMS : REQUIRED_WORKABLE_PARAMS
        missing_params = required_params.select { |key| params[key].blank? }
        render_error_and_return(:missing_required_params, 400) if missing_params.any?
      end

      def validate_account_in_jwt
        render_error_and_return(:unauthorized_error, 401) unless AuthHelper.validate_account_in_jwt_token(request.headers['Authorization'])
      end

      def load_parent_object
        @parent_association = PARENT_MAPPING[params[:parent_workable_type]]
        return render_error_and_return(:missing_type, 400) unless @parent_association

        @parent = current_account.public_send(@parent_association).find_by(display_id: params[:parent_workable_id])
        render_error_and_return(:record_not_found, 404) unless @parent
      end

      def check_privilege
        mod = @parent_association.gsub('itil_', '').singularize
        permission_method = "has_#{mod}_permission?"
        render_error_and_return(:access_denied, 403) unless api_current_user.respond_to?(permission_method) && api_current_user.public_send(permission_method, @parent)
      end

      def set_user_from_jwt
        return render_error_and_return(:unauthorized_error, 401) if request.headers['Authorization'].blank?
        super
      end

      def load_tickets
        current_account.tickets.where(display_id: @item_ids)
      end

      def view_name
        :time_tracking_service_view
      end
    end
  end
end
