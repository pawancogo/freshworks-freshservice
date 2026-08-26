# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Deploy
      class SupportPortal < BaseDeploy
        %i[deploy update_deploy].each do |method_name|
          define_method(method_name) do
            ensure_chatbot_setting_exists
            super()
          end
        end

        protected

        def channel_type
          CHANNEL_SUPPORT_PORTAL
        end

        def instance_name
          return @instance_id unless portal

          "#{portal.full_url.to_s.chomp('/')}/support/home"
        end

        private

        def portal
          @portal ||= @account.portals.find_by(id: @instance_id)
        end

        def ensure_chatbot_setting_exists
          return if @account.chatbot_setting&.rts_account_id.present?

          create_or_update_rts_setting
        end

        def create_or_update_rts_setting
          rts_account = register_rts_account
          save_chatbot_setting(rts_account)
        end

        def register_rts_account
          rts_account = RtsAccount.new(
            host: ConvUiConfig['rts_api_url'],
            app_id: ConvUiConfig['rts_app_id'],
            app_secret: ConvUiConfig['rts_app_secret']
          )
          rts_account.register
          rts_account
        end

        def save_chatbot_setting(rts_account)
          chatbot_setting = @account.chatbot_setting || @account.build_chatbot_setting
          chatbot_setting.assign_attributes(
            rts_account_id: rts_account.id,
            rts_key: rts_account.key,
            portal_id: chatbot_setting.portal_id || @instance_id,
            bot_name: chatbot_setting.bot_name || @ai_agent.name,
            greeting_msg: chatbot_setting.greeting_msg || 'Hi, how can I help you?'
          )
          chatbot_setting.save!
        end
      end
    end
  end
end
