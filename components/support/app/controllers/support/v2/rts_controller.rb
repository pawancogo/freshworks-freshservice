# frozen_string_literal: true

module Support
  module V2
    class RtsController < BaseController
      include RtsHelper
      before_action :validate_filter_params
      before_action :validate_chatbot_setting

      def index
        @response_data = { rts: {
          rts_account_id: chatbot_setting.rts_account_id,
          url: RTS_CONFIG[:socket_url],
          cdn_url: IrisNotificationsConfig['rtsUrl'],
          token: generate_rts_jwt_token(params[:channel_name], params[:source])
        }
        }
        render '/response'
      end

      private

      def validate_filter_params
        params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, :channel_name, :source)
        params[:channel_name] = params[:channel_name]&.split(',')
        validation = RtsValidation.new(params)
        render_errors(validation.errors, validation.error_options) unless validation.valid?
      end

      def validate_chatbot_setting
        head :not_found if chatbot_setting.nil? || chatbot_setting.rts_key.nil?
      end

      def render_errors(errors, meta = {})
        if errors.present?
          @errors = ErrorHelper.format_error(errors, meta)
          log_error_response @errors
          render '/bad_request_error', status: error_response_status
        else
          Rails.logger.error("API Error Hash empty :: Params: #{params.inspect}")
          render_base_error(:internal_error, 500)
        end
      end

      def error_response_status
        ErrorHelper.find_http_error_code(@errors)
      end
    end
  end
end
