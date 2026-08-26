# frozen_string_literal: true

module Ocs
  module Channel
    class EmailTemplatesController < ApplicationController
      skip_before_action :check_privilege, only: :show
      before_action :load_object

      def show
        @json_response = EmailNotificationBlueprint.render(@item, view: :ocs_template_export, agent_notification: :true)
        render '/json_response'
      end

      private

      def get_context
        Workspace.single_workspace_mode ? current_account.workspaces.primary_workspace : current_account.workspaces.find_by(display_id: params[:workspace_id])
      end

      def load_object
        @item = get_context.email_notifications.find_by(notification_type: params[:notification_type])
        log_and_render_404 unless @item
      end
    end
  end
end
