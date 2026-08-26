# frozen_string_literal: true
class Ember::RtsController < ApiApplicationController
  include RtsHelper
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
end
