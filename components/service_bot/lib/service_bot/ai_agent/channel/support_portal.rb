# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Channel
      class SupportPortal < BaseChannel
        protected

        def channel_type
          'support_portal'
        end

        def installed?
          true
        end

        def va_enabled?
          @account.virtual_agent_portal_enabled?
        end

        def instances
          @instances ||= @account.portals.to_a
        end

        def instance_id(portal)
          portal.id.to_s
        end

        def instance_name(portal)
          "#{portal.full_url.to_s.chomp('/')}/support/home"
        end

        def instance_display_name(portal)
          portal.name
        end
      end
    end
  end
end
