# frozen_string_literal: true

module Itil
  module MultiPortal
    module Email
      class Sender
        def initialize(params:)
          @params = params
          @portal = params[:portal]
          @removed_workspace_ids = old_workspace_ids - new_workspace_ids
          @added_workspace_ids = new_workspace_ids - old_workspace_ids
        end

        def call
          return unless Account.current.features_included?(:multiple_portals)
          send_access_removed_email
          send_access_modified_email
        end

        private

        def old_workspace_ids
          @old_workspace_ids ||= @params[:old_workspace_ids]
        end

        def new_workspace_ids
          @new_workspace_ids ||= @portal.workspaces.pluck(:display_id)
        end

        def workspace_users(workspace_ids)
          Account.current.workspaces.where(display_id: workspace_ids).index_with(&:associated_users)
        end

        def send_access_removed_email
          Rails.logger.info "MSP:::: Removed WS: #{@removed_workspace_ids}"
          return if @removed_workspace_ids.empty?
          workspace_users(@removed_workspace_ids).each do |workspace, users|
            Itil::MultiPortal::Email::Notifier.new(portal: @portal, workspace: workspace, users: users, notification_type: EmailNotification::PORTAL_ACCESS_REMOVED).call
          end
        end

        def send_access_modified_email
          Rails.logger.info "MSP:::: Modified WS: #{@added_workspace_ids}"
          return if @added_workspace_ids.empty?
          workspace_users(@added_workspace_ids).each do |workspace, users|
            Itil::MultiPortal::Email::Notifier.new(portal: @portal, workspace: workspace, users: users, notification_type: EmailNotification::PORTAL_ACCESS_MODIFIED).call
          end
        end
      end
    end
  end
end
