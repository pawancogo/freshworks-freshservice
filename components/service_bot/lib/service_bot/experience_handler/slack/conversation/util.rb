# frozen_string_literal: false

module ServiceBot::ExperienceHandler::Slack::Conversation::Util
  private

  MESSAGE_LIMIT = 4000

  def thread_description(message)
    "<b>#{user_name(message)}</b>: #{conversation_message(message)}"
  end

  def conversation_message(message)
    "#{conversation_text(message)}#{conversation_attachment(message)}"
  end

  def conversation_text(message)
    "#{message[:text].gsub(ServiceBot::MESSAGE_LINK_SEARCH_REGEX, ServiceBot::MESSAGE_LINK_TAG_MODIFIER)
                     .gsub(ServiceBot::MESSAGE_SLACK_CHANNEL_NAME_SEARCH_REGEX) { |_match| ($1) ? '#' + $1 : '' }

    }<br>\n".squish if message[:text].present?
  end

  def conversation_attachment(message)
    return if message[:files].blank?
    content = message[:files].each_with_object('') do |file, file_content|
      file_content << file_description(file)
    end
    "<b>Attachment(s)</b>: #{content}"
  end

  def file_description(file)
    "<a href='#{file[:url_private]}'><b>#{file[:name]}<b></a><br>"
  end

  def reply_users(replies)
    return {} unless replies[:users]
    @_reply_users ||= Hash[replies[:users].map { |user| [user[:profile][:external_user_id], user[:profile][:name]] }]
  end

  def user_name(message)
    conversation_users[message[:user]] || message[:user]
  end

  def raise_ticket_message
    @_raise_ticket_message ||= @params.dig(:action_block, :payload, :message)
  end

  def all_users
    @params.dig(:app_users) + (@params.dig(:additional_data, :users) || [])
  end

  def conversation_users
    @_conversation_users ||= Hash[all_users.map { |user| [user[:profile][:external_user_id], user[:profile][:name]] }]
  end

  def conversation_messages
    @_conversation_messages ||= @params.dig(:additional_data, :messages).select { |message| message[:bot_id].nil? }
  end

  def all_mentioned_users
    @params[:additional_data][:users].each_with_object({}) { |user, output| output[user.dig(:profile, :external_user_id)] = user.dig(:profile, :name) }
  end

  def add_user_mentions(text)
    return text.gsub(ServiceBot::MESSAGE_USER_ID_STRING_SEARCH_REGEX, '') if @params.dig(:additional_data, :users).blank?
    text.gsub!(ServiceBot::MESSAGE_USER_ID_STRING_SEARCH_REGEX, '\1')
    all_mentioned_users.each_with_object(text) do |(profile_id, email), text|
      text.gsub!(profile_id, email)
    end
  end
end
