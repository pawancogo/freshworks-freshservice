# frozen_string_literal: true

module Support::V2::AgentRedirect
  private

  def check_agent
    return if is_native_mobile?
    redirect_to agent_redirect_url if current_user&.agent? && !preview? && day_pass_granted?
  end

  def day_pass_granted?
    current_user.occasional_agent? ? current_user.day_pass_granted_on : true
  end
end
