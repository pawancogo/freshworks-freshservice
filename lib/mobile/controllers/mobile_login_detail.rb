# frozen_string_literal: true
module Mobile::Controllers::MobileLoginDetail
  # store last app login time
  def store_details_for_app_user(user)
    result = false
    user_agent_mobile = request.headers['User-Agent']
    begin
      if native_mobile_req?(user_agent_mobile) then
        account_details_params = { account_id: user.account_id,
                                   user_id: user.id }
        SidekiqWorker.enqueue(MobilLoginDetailsWorker, account_details_params)
        result = true
      end
    rescue
      Rails.logger.error("Exception in calling MobilLoginDetailsWorker for-#{user.account_id} and userId -#{user.id}")
    end
    return result
  end

  def native_mobile_req?(http_user_agent)
    http_user_agent && Mobile::Constants::INDEXED_SUPPORTED_MOBILE_AGENTS.any? do |pattern|
      http_user_agent.include?(pattern)
    end
  end
end
