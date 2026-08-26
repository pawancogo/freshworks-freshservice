# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Deploy
      class Slack < BaseDeploy
        protected

        def channel_type
          CHANNEL_SLACK
        end

        def instance_name
          workspace = ServiceBot::Slack::CurrentWorkspace.new(workspace_id: @instance_id)
          workspace.inputs_config[:workspace_name].presence || @instance_id
        rescue StandardError
          @instance_id
        end

        private

        def apply_testing_config
          update_launched_channels
          super
        end

        def update_launched_channels
          launched = @params[:launched_channels]
          return if launched.blank?

          @mapping.launched_channels = launched
        end

        def build_response
          result = super
          mapping_data = result[:channel_mapping]
          mapping_data[:launched_channels] = @mapping.launched_channels if @mapping.launched_channels.present? && !@mapping.testing_mode
          result
        end
      end
    end
  end
end
