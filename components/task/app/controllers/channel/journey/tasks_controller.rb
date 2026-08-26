# frozen_string_literal: true

module Channel
  module Journey
    class TasksController < ApiApplicationController
      include ::Channel::Internal::InternalServicesConcern
      include JourneyTasksConcern
      skip_before_action :load_object, only: [:index, :show, :update, :form]
      skip_before_action :before_build_object, :build_object, only: [:create]
      skip_before_action :require_feature, only: [:update]
      skip_before_action :check_permission, only: [:update]
      skip_before_action :check_task_view_permission, only: [:show]
      before_action :validate_index_params, only: [:index]

      def set_time_zone
        Time.zone = TimeZone.set_time_zone
      end

      def user_scoped?
        false
      end

      private

      def update_params
        req_params = super.deep_symbolize_keys
        req_params[:it_task][:skip_form_field_validation] = true
        req_params
      end

      def render_success(data, status = :ok)
        render_data(data, status: status)
      end

      def render_error(error_msgs = [], status = :bad_request)
        render_data({ error: error_msgs }, status: status)
      end

      def validate_filter_params
        super([:include, :ids])
      end

      def expand_field_data?
        index_action? && params[:include]&.split(',')&.include?('data')
      end

      def paginate_action?
        false
      end

      def validate_index_params
        return render_error('ids is required') if params[:ids].blank?

        return render_error('Maximum 4 ids are allowed') if params[:ids].split(',').map(&:to_i).size > 4
      end

      def allowed_to_access?
        true
      end

      def view_type
        expand_field_data? ? :expanded : :not_expanded
      end
    end
  end
end
