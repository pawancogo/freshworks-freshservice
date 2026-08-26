# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Channel
      class Slack < BaseChannel
        protected

        def channel_type
          'SLACK'
        end

        def multi_instance?
          true
        end

        def installed?
          @account.slack_app.present?
        end

        def va_enabled?
          workspaces = instances
          return ServiceBot::Slack::CurrentWorkspace.new.virtual_agent_enabled? if workspaces.empty?

          workspaces.any? do |workspace|
            ServiceBot::Slack::CurrentWorkspace.new(workspace_id: instance_id(workspace)).virtual_agent_enabled?
          rescue StandardError => e
            log_warn('Error checking virtual_agent for slack workspace', e)
            false
          end
        end

        def instances
          @instances ||= ServiceBot::Slack::WorkspaceResource.all
        end

        def instance_id(workspace)
          workspace.remote_integratable_id
        end

        def instance_name(workspace)
          workspace.workspace_name || workspace.remote_integratable_id
        end

        def instance_display_name(workspace)
          workspace.workspace_name.presence || workspace.remote_integratable_id
        end

        def extra_instance_fields(workspace)
          current_ws = ServiceBot::Slack::CurrentWorkspace.new(workspace_id: instance_id(workspace))
          { upgrade_available: current_ws.upgrade_available? }
        rescue StandardError => e
          log_warn("Error checking upgrade_available for slack workspace", e)
          { upgrade_available: false }
        end
      end
    end
  end
end
