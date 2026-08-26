# frozen_string_literal: true
module ServiceBot
  class MentionsHelper
    OTHER_MENTIONS = %w[<FC_GROUP <FC_SM <FC_USER_GROUP_NAME <FC_TEAM_OR_GROUP_NAME <FC_OTHER_MENTION]
    FC_EMAIL = '<FC_EMAIL'
    BOT_MENTIONS = %w[<FC_OTHER_BOT <FC_BOT]
    OTHER_BOT_OR_USER_MENTION = %w[<FC_REALM_USER_ID <FC_OTHER_BOT]

    def initialize(params:)
      @params = params
    end

    # for slack
    def bot_mention_or_only_user_mention?
      bot_mention? || only_user_mention?
    end

    # for msteams
    def other_bot_mention_or_only_user_mention?
      OTHER_BOT_OR_USER_MENTION.any? { |mention| input_text.include? mention } && no_other_mentions
    end

    private

    def bot_mention?
      BOT_MENTIONS.any? { |mention| input_text.include? mention }
    end

    def only_user_mention?
      (input_text.include? FC_EMAIL) && no_other_mentions
    end

    def no_other_mentions
      OTHER_MENTIONS.none? { |mention| input_text.include? mention }
    end

    # use fallback text when markdown text is not present
    def input_text
      @_input_text ||= markdown_text || fallback_text
    end

    def markdown_text
      @params.dig(:message, :content, :markdown_text)
    end

    def fallback_text
      @params.dig(:message, :content, :text)
    end
  end
end
