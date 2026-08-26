# frozen_string_literal: false
module ServiceBot::Slack::Notifications::Dm::ExpectedPayloadHelper
  def expected_welcome_message_output(options = {})
    {is_markdown: false, body: {"SLACK" => {"text" => I18n.t('answer_bot.slack.educate_user', user_name: options[:user_name]), "blocks" => [{"type" => "section", "text" => {"type" => "mrkdwn", "text" => I18n.t('answer_bot.slack.educate_user', user_name: options[:user_name])}}]}}, realm: "slack", realm_thread_id: nil, realm_workspace_id: nil, reference_id: nil, user_email: options[:email]}
  end
end
