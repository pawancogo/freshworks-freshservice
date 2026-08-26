# frozen_string_literal: true

module IntegrationServices
  module Services
    module A3
      # Builds Agent Studio (A3) advice payloads for portal, Slack, MS Teams, and other channels.
      class AdvicePayloadBuilder
        include IntegrationServices::Services::Freddy::ContactPropertiesBuilder

        INTENT_CALLBACK_PATH = '/api/channel/service_bot/ai-agent/callback'

        def initialize(input = {})
          @params = input[:params]
          @channel_context = input[:channel_context]
          @is_parent_message = input[:is_parent_message]
          @query_text = input[:query_text]
          @product_ticket_id = input[:product_ticket_id]
          @account = Account.current
          @current_user = User.current
          @portal = ::Portal.current || @account.main_portal_from_cache
        end

        def build
          default_payload.to_json
        end

        private

        def default_payload
          {
            product_trigger_type: @is_parent_message ? :ticket_handover_to_ai_agent : :note_create,
            product_ticket_id: @product_ticket_id,
            product_channel_id: ::ServiceBot::ChannelConstants::AI_AGENT_STUDIO_PRODUCT_CHANNEL_ID[channel_type],
            product_user_id: @current_user.id,
            bot_version_id: bot_version_id,
            bot_type: :agent,
            bot_id: bot_id,
            preview: preview?,
            payload: message_payload,
            callback_url: callback_url,
            metadata: { channel_context: channel_context }
          }
        end

        def message_payload
          {
            messages: [{ type: :text, content: @query_text }],
            contact_id: @current_user.id,
            agent_id: bot_id,
            language: @current_user.language || I18n.default_locale.to_s,
            preview_config: preview_config,
            contact_properties: contact_properties,
            is_requester: @current_user.customer?,
            bot_evaluation: false
          }
        end

        def preview?
          @preview ||= @params[:preview].present?
        end

        def preview_config
          return {} unless preview?
          config = { preview: preview? }
          config[:skill] = preview_skill if @params[:workflow_id].present?
          config
        end

        def preview_skill
          { skill_id: @params[:workflow_id].to_s, skill_version_id: @params[:workflow_version].to_s }
        end

        # In preview, FE sends bot_id (= agent_id) and bot_version_id (= agent_variant_id)
        # PortalParamsValidator enforces presence when preview is true.
        def bot_version_id
          return @params[:bot_version_id].to_s if preview?
          deployed_channel_agent.additional_properties[:agent_variant_id]
        end

        def bot_id
          return @params[:bot_id].to_s if preview?
          deployed_channel_agent.agent_id
        end

        def channel_context
          base_channel_context.merge(@channel_context)
        end

        def base_channel_context
          {
            user_email: @current_user.email,
            account_id: @account.id,
            request_id: @params[:request_id] || @params[:requestId],
            portal_id: @portal.id,
            fs_request_id: Thread.current[:message_uuid],
            user_id: @current_user.id,
            timezone: user_timezone,
            account_domain: @account.full_domain,
            conversation_id: @product_ticket_id,
            preview: ActiveModel::Type::Boolean.new.cast(@params[:preview]),
            channel_unique_id: @params.dig(:client, :channel_unique_id) || @params.dig(:client, :channelUniqueId)
          }
        end

        def contact_properties
          user_acl_properties.merge(build_contact_properties(@current_user))
        end

        def user_acl_properties
          @current_user.user_acl_properties_from_cache || {}
        end

        def callback_url
          URI::HTTPS.build(host: @account.full_domain, path: INTENT_CALLBACK_PATH).to_s
        end

        def channel_type
          @params[:channel_type].presence || @params[:channelType].presence || 'support_portal'
        end

        def dm_thread_id
          first_message[:channel_thread_id].presence || first_message[:channel_message_id]
        end

        def first_message
          @first_message ||= Array(@params[:message]).first || {}
        end

        def user_timezone
          Time.use_zone(@current_user.time_zone) { Time.zone.now.formatted_offset }
        end

        def deployed_channel_agent
          deployed_agent = AiAgentChannelMapping.active_agent_channel_instance_mapping_from_cache(@account.id, channel_type, channel_instance_id)&.ai_agent
          return deployed_agent if deployed_agent.present?

          raise ActiveRecord::RecordNotFound, "No deployed agent found for channel type: #{channel_type}, channel instance id: #{channel_instance_id}"
        end

        def channel_instance_id
          case channel_type
          when 'SLACK', 'MS_TEAMS'
            @params.dig(:client, :channel_unique_id) || @params.dig(:client, :channelUniqueId)
          else
            @portal.id.to_s
          end
        end
      end
    end
  end
end
