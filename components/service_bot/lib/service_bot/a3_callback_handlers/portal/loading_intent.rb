# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      class LoadingIntent < BaseIntent
        private

        def template_name
          :simple_message
        end

        def template_params
          { message: I18n.t('integrations.service_bot.portal.wait_a_moment') }
        end

        def mime_type
          'text/loading'
        end

        def annotations
          []
        end
      end
    end
  end
end
