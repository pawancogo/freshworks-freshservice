# frozen_string_literal: true

module ServiceBot::Helpers
  module ResponseHelper
    def error_message_to_freddy(error, code)
      render json: error, status: code || 400
    end

    def error_message_to_channels(error:, log_error: false)
      NewRelic::Agent.notice_error({account_id: Account.current&.id, error: error, params: params}) if log_error
      message = ServiceBot::ChannelMessage.new(params)
      response_data = ServiceBot::ResponseBuilder.build({type: :text, user_message: error, data: {} })
      message.add_response_data(response_data)
      json_response = ServiceBot::MessageBlueprint.render_as_hash(message, view: message.blueprint_view).to_json
      push_response_to_channels(json_response)
    end

    def forbidden_msg
      error_message_to_channels(error: I18n.t('answer_bot.invalid_user'))
      head 202
    end

    def push_response_to_channels(payload)
      ServiceBot::Actions::V1::PostMessage.new(payload: payload).call
    end
  end
end
