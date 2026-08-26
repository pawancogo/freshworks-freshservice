# frozen_string_literal: true

module ServiceBot
  module Slack
    module Workspace
      class Remove
        def initialize(params:)
          @workspace_id = params[:workspace_id]
          @channel_id = params[:channel_id]
        end

        def call
          @workspace_id ? delete_specific_workspace : delete_slack_app
        end

        private

        def delete_specific_workspace
          return unless valid_channel_id?
          ActiveRecord::Base.transaction do
            update_collaboration_config
            integrated_resource.destroy
            cleanup_ai_agent_mappings(@workspace_id)
            delete_slack_app if last_workspace_deleted?
          end
        end

        def delete_slack_app
          cleanup_all_ai_agent_mappings unless @workspace_id
          slack_app&.destroy
        end

        def last_workspace_deleted?
          slack_app.integrated_resources.reload.empty?
        end

        def valid_channel_id?
          return true unless @channel_id
          slack_app && channel_id_from_resource.eql?(@channel_id)
        end

        def channel_id_from_resource
          integrated_resource && integrated_resource.config_data.with_indifferent_access[:channel_id]
        end

        def integrated_resource
          @_integrated_resource ||= slack_app.integrated_resources.find_by(remote_integratable_id: @workspace_id)
        end

        def slack_app
          @_slack_app ||= Account.current.slack_app
        end

        def primary_workspace
          slack_app.integrated_resources.first
        end

        def cleanup_ai_agent_mappings(workspace_id)
          ServiceBot::AiAgent::Services::ChannelMappingCleanupService.new(
            channel_type: :SLACK, channel_instance_id: workspace_id
          ).call
        end

        def cleanup_all_ai_agent_mappings
          ServiceBot::AiAgent::Services::ChannelMappingCleanupService.new(
            channel_type: :SLACK
          ).call
        end

        def update_collaboration_config
          return if @workspace_id != primary_workspace.remote_integratable_id
          collaboration_config.config = collaboration_config.config.deep_merge(
            { slack: { enabled: false, workspace_id: nil  } } )
          collaboration_config.save!
        end
        def collaboration_config
          @collab_configs ||= ::Config.collaboration
        end
      end
    end
  end
end
