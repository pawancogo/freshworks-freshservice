# frozen_string_literal: true

module ServiceBot
  module A3
    class FeedbackPayloadBuilder
      FEEDBACK_TYPE_MAP = {
        support_portal: {
          'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES' => 'HELPFUL',
          'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_NO' => 'UNHELPFUL'
        },
        slack: {
          'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES' => 'HELPFUL',
          'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO' => 'UNHELPFUL',
          'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES' => 'HELPFUL',
          'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO' => 'UNHELPFUL'
        },
        ms_teams: {
          'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES' => 'HELPFUL',
          'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO' => 'UNHELPFUL',
          'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES' => 'HELPFUL',
          'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO' => 'UNHELPFUL'
        }
      }.with_indifferent_access.freeze

      def initialize(params:)
        @params = params
        @account = Account.current
        @current_user = User.current
        @portal = ::Portal.current || @account.main_portal_from_cache
      end

      def build
        {
          product_ticket_id: @params[:conversation_id] || @params.dig(:metadata, :conversation_id),
          feedback_type: feedback_type,
          channel_context: channel_context,
          agent_response: @params[:data]
        }
      end

      private

      def feedback_type
        FEEDBACK_TYPE_MAP.dig(channel_type_key, @params[:action_id])
      end

      def channel_type_key
        (@params[:channel_type].presence || @params.dig(:context, :channel_type)).to_s.downcase
      end

      def channel_context
        {
          trace_id: @params.dig(:metadata, :trace_id),
          channel_type: @params[:channel_type],
          scope: @params[:scope],
          event_type: :message_received,
          user_id: @current_user.id,
          account_id: @account.id,
          portal_id: @portal.id,
          user_email: @current_user.email,
          timezone: user_timezone,
          request_id: @params.dig(:metadata, :request_id) || Thread.current[:message_uuid],
          account_domain: @account.full_domain,
          fs_request_id: Thread.current[:message_uuid],
          preview: @params[:preview],
          reply_to_id: @params[:reply_to_id].presence
        }.merge((@params[:context] || {}).symbolize_keys)
      end

      def user_timezone
        Time.use_zone(@current_user.time_zone) { Time.zone.now.formatted_offset }
      end
    end
  end
end
