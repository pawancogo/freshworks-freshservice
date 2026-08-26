# encoding: utf-8
class Integrations::LogmeinController < ApplicationController
  include Redis::RedisKeys
  include Redis::IntegrationsRedis
  include Integrations::AppsUtil
  include Integrations::IntegrationHelper

  skip_before_action :check_privilege, :verify_authenticity_token

  def rescue_session
    begin
      normalized_params = normalize_logmein_params(params)
      tracking = normalized_params['tracking0']
      return if tracking.blank?
      redis_val = tracking.split(":")
      redis_key = tracking.gsub(/:\w*$/, "")
      secret = redis_val[4]
      ticket_id = redis_val[2]
      account_id = redis_val[1]
      Rails.logger.info "Adding logging session. Redis Key #{redis_key}"
      redis_key_string = get_integ_redis_key(redis_key)
      acc_ticket = JSON.parse(redis_key_string) unless redis_key_string.nil?
      if acc_ticket.present?
        if acc_ticket["secret"] == secret
          note_body = render_to_string(partial: "integrations/logmein/logmein_ticket_note", formats: [:html], locals: { params: normalized_params })
          Sharding.select_shard_of(account_id) do
            ticket = Helpdesk::Ticket.find_by(id: ticket_id, account_id: account_id)
            render json: {'error': ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket]}, status: :forbidden and return if ticket.nil? && archived_ticket?(ticket_id)
            if ticket.present?
              note = ticket.notes.build(
                note_body_attributes: {body_html: note_body},
                private: true,
                incoming: true,
                source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"],
                account_id: account_id,
                user_id: acc_ticket["agent_id"]
              )
              note.save_note!
            end
          end
          remove_integ_redis_key(redis_key)
        end
      end
      render json: {status: "Success" }
    rescue => e
      Rails.logger.error "Error in logmein rescue session. \n#{e.message}"
      render json: { error: 'Error while adding note' }
    end
  end

  def update_pincode
    begin
      redis_key = "INTEGRATIONS_LOGMEIN:#{params['account_id']}:#{params['ticket_id']}:#{params['agent_id']}"
        # cache_val = get_integ_redis_key(redis_key)
        set_integ_redis_key(redis_key, params['logmein_session'])
      render :json => {:status => "Success"}  
    rescue Exception => e
      render :json => {:error => e}
    end
    
  end

  def normalize_logmein_params(params)
    normalized_params = params['session'].presence || params
    normalized_params.transform_keys(&:downcase)
  end
end
