# frozen_string_literal: true

class ChatAiAgentFeature < Features::Feature
  after_create :onboard_account_to_ai_agent_studio, if: :allow_ai_agent_studio?

  def trigger_post_signup_callbacks
    onboard_account_to_ai_agent_studio if allow_ai_agent_studio?
  end

  private

  def allow_ai_agent_studio?
    account.send(:allow_ai_agent_studio?) && !account.msp_account?
  end

  def onboard_account_to_ai_agent_studio
    account.onboard_to_ai_agent_studio
  end
end
