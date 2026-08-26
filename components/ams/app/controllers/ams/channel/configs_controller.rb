# frozen_string_literal: true

module Ams
  module Channel
    class ConfigsController < Ams::ChannelController
      include RenderRequestConcern

      # POST /api/channel/alert-management/configs
      def create
        Config.alert_management = ams_config
        head :ok
      end

      private

      # Override the feature name to save the AMS workspace config, in case the plan is in either Growth or Starter stages.
      def feature_name
        nil
      end

      def ams_config
        {
          ams_account_id: params[:ams_account_id],
          secret: params[:secret],
          url: params[:url],
          workspace: Workspace.current
        }
      end
    end
  end
end
