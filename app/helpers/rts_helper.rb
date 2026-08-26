# frozen_string_literal: true
module RtsHelper
  def chatbot_setting
    @chatbot_setting ||= current_account.chatbot_setting
  end

  def generate_rts_jwt_token(channel_names, source)
    expiry_time = Time.zone.now + 1.day
    expire = (expiry_time.to_f * 1000).to_i.to_s # must be in milli_sec
    payload = {
      accId: chatbot_setting.rts_account_id,
      userId: current_user.id.to_s,
      exp: expiry_time.to_i.to_s, # must be in sec
      credentials: channel_names.map { |channel| { resource: channel, perms: channel_perms(source), expire: expire } }
    }
    JWT.encode(payload, chatbot_setting.rts_key)
  end

  def channel_perms(source)
    %w[ticket_details fs_solution_article].include?(source) ? %w(subscribe channel_who) : %w(subscribe)
  end
end
