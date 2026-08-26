# frozen_string_literal: true

module Csat
  module ChannelServiceHelper
    def process_channel(channel_hash, method = action)
      process_custom_channel(channel_hash) if portal_or_email_embed_channel?(channel_hash) # If a channel does not have an ID, it indicates that it is a support portal channel.
      response = make_client_request_worker(
        body: request_body(channel_hash, method),
        config_endpoint_key: config_keys_for_action(method),
        placeholder_url_params: { surveyId: request_params['survey_id'], surveyCollectorId: channel_hash['id'] },
        payload: survey_serv_claims,
        method: determine_http_method(method)
      )
      handle_response(response)
    end

    def portal_or_email_embed_channel?(channel_hash)
      [Constants::PORTAL_CHANNEL, Constants::EMAIL_EMBED_CHANNEL].include?(channel_hash['type']) && channel_hash['id'].blank?
    end

    def process_custom_channel(channel_hash, channel_data = nil)
      channel_type = get_channel_type(channel_hash)
      body = {
        'surveyId': request_params['survey_id'],
        'channel': channel_type
      }
      body.merge!(channel_data) if channel_data.present?
      response = make_client_request(
        body: body,
        config_endpoint_key: :survey_collectors,
        placeholder_url_params: { surveyId: request_params['survey_id'] },
        payload: survey_serv_claims,
        method: Constants::HTTP_POST
      )
      Rails.logger.error("Error while creating collector account_id: #{account_id} : trigger_id: #{request_params['survey_trigger_id']} : error_msg: #{response.body}") and return unless response.status == 200
      update_channel_id(response.body['id'], channel_hash)
    end

    def update_channel_id(channel_id, channel_hash)
      survey_trigger = current_survey_trigger
      updated_channel_hash = survey_trigger.channels.detect { |hsh| hsh['type'] == channel_hash['type'] }

      action = updated_channel_hash.delete('action') # added key for new signup
      survey_trigger.active = false if action.eql?(Constants::SCHEDULED_CREATE)

      # Update the channel ID and persist the changes
      updated_channel_hash['id'] = channel_id
      channel_hash['id'] = channel_id
      survey_trigger.update_columns(active: survey_trigger.active, channels: survey_trigger.channels)
    end

    def request_body(channel_hash, method)
      { 'channel' => get_channel_type(channel_hash) }.merge(method.in?([Constants::HTTP_DELETE, Constants::HTTP_GET]) ? {} : channel_params(channel_hash, method))
    end

    def get_channel_type(channel_hash)
      return channel_hash['type'] unless channel_hash['type'].eql?(Constants::PORTAL_CHANNEL)
      Constants::WEB_APP
    end

    def channel_params(channel_hash, method)
      return request_params['channel_params'] unless method.eql?(Constants::UPDATE)
      # TODO: Logic to be removed once patch API supported by survey serv team
      existing_channel = process_channel(channel_hash, Constants::HTTP_GET)
      existing_channel_type = existing_channel.dig('channel')
      existing_channel_info = existing_channel.dig('channel_info') || {}
      request_params['channel_params']['channel_info'] = existing_channel_info.each_with_object({}) do |(channel_key, existing_channel_data), updated_channel_info|
        if existing_channel_type == 'EMAIL' && channel_key == 'email_channel_info' && email_channel_info.present?
          updated_channel_info[channel_key] = existing_channel_data.merge(email_channel_info)
          next
        end
        updated_channel_info[channel_key] = existing_channel_data
      end
      request_params['channel_params']
    end

    def config_keys_for_action(method)
      case method
      when Constants::ACTIVATE
        :activate_survey_collector
      when Constants::PAUSE
        :pause_survey_collector
      else
        :survey_collector # get, update & delete survey collector.
      end
    end

    def determine_http_method(method)
      method.in?([Constants::ACTIVATE, Constants::PAUSE, Constants::UPDATE]) ? Constants::HTTP_PUT : method
    end

    def handle_response(response)
      return response.body if response.status.between?(200, 202) # 201 is returned during channel update & 202 is returned during channel activation.

      render_failure_response(response)
    end

    def set_current_workspace(display_id)
      current_account.workspaces.find_by(display_id: display_id).make_current
    end

    def set_system_user
      current_account.system_user_from_cache.make_current
    end

    def get_email_channel_config_info(email_config)
      from_name = email_config.name
      from_email = email_config.reply_email
      custom_smtp_config_id = email_config.id.to_s if email_config.smtp_mailbox.present?
      {
        'from_name' => from_name,
        'from_email' => from_email,
        'custom_smtp_config_id' => custom_smtp_config_id
      }
    end
  end
end
