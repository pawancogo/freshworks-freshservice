# frozen_string_literal: true

module ServiceBot::Slack::DeepLinkUrlHelper
  def self.tab_url(tab_name)
    "slack://app?&id=#{SERVICE_BOT_CONFIG[:slack][:app_id]}&tab=#{tab_name}"
  end
end
