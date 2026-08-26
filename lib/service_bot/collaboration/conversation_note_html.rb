# frozen_string_literal: true
module ServiceBot
  module Collaboration
    class ConversationNoteHtml
      include ServiceBot::Collaboration::Utils
      include ServiceBot::Collaboration::FetchNConversations
      include DateTimeFormatter

      def initialize(params)
        @params = params
      end

      def call
        conversation_note_size = @params[:text_size] || 0
        conversations = fetch_conversations
        return conversations if conversations.blank?
        conversations_partial_array = []
        conversations.each do |conversation|
          next if conversation['body'].blank? && conversation['attachments'].blank? || (conversation['type'].present? && @params[:tool].eql?(ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL)) || (conversation['type'].present? && conversation['attachments'].blank?)
          transformed_conversation = transform_message(conversation)
          conversation_partial = VIEW.render('conversation_partial', locals: { conversation: transformed_conversation, conversation_time: formated_date(transformed_conversation['created_at'].to_datetime.in_time_zone(Time.zone.name)) } )
          conversation_note_size += conversation_partial.size
          break if conversation_note_size > ServiceBot::Collaboration::Constants::CONVERSATION_NOTE_CHARACTER_LIMIT_IN_BYTES
          conversations_partial_array << conversation_partial
        end
        locals = {
          conversations_partial_array: conversations_partial_array.reverse,
          thread_url: @params[:thread_url],
          channel_name: @params[:channel_name],
          tool_icon: AssetHelper.cdn_url("collaboration/#{@params[:tool]}.png", { host: Account.current.host, protocol: Account.current.url_protocol })
        }
        conversations_html = VIEW.render('import_conversations', locals: locals)
        conversations_html.gsub("\n", '')
      end

      VIEW = ActionView::Base.with_empty_template_cache.new(ActionView::LookupContext.new(ServiceBot::Collaboration::Constants::COLLABORATION_TEMPLATES_PATH), {}, nil)
      private_constant :VIEW
    end
  end
end
