# frozen_string_literal: true

module Channel
  module Internal
    class BusinessCalendarsController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      before_action :sanitize_params
      skip_before_action :load_object, only: :business_hours
      before_action :validate_action_time_params, only: :business_hours

      def index
        super
        render_view(BusinessCalendarBlueprint, @items, :ok, { view: :public_api, root: :business_calendar })
      end

      def business_hours
        business_calendar_config = Account.current.default_business_calendar
        @response_data = {
          time_in_bhrs: Time.zone.parse(params[:previous_action_time].to_s)
                            .business_time_until(Time.zone.parse(params[:action_time].to_s), business_calendar_config)
        }
        render '/response'
      end

      private

      def scoper
        current_account.business_calendar
      end

      def load_objects
        @items = scoper
        @items = @items.default if params[:filter].eql?('default')
      end

      def validate_filter_params(additional_fields = [])
        additional_fields = [:filter]
        super(additional_fields)
      end

      def validate_action_time_params
        render_request_error(:missing_params, 400) if params[:previous_action_time].blank? || params[:action_time].blank?
      end
    end
  end
end
