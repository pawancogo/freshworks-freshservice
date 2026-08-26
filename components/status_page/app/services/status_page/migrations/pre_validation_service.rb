# frozen_string_literal: true

module StatusPage
  module Migrations
    class PreValidationService < ApplicationService
      include StatusPage::Migrations::Logging

      def initialize(workspace_id: nil, resync: false)
        @workspace_id = workspace_id || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
        @resync = resync
      end

      def call
        log_info("Started for workspace ID: #{workspace_id}")
        validate_status_page_feature
        validate_workspace
        log_info("Completed for workspace ID: #{workspace_id}")
      end

      private

      attr_reader :workspace_id, :resync

      def validate_status_page_feature
        raise StatusPage::Exceptions::ImportException.new('Status page feature is not enabled', self.class.name) unless current_account.features_included?(:status_page)
      end

      def validate_workspace
        workspace = current_account.workspaces_from_cache_by_display_ids[workspace_id]
        raise StatusPage::Exceptions::ImportException.new('Workspace not found', self.class.name) if workspace.blank?
        raise StatusPage::Exceptions::ImportException.new('Workspace does not support status page', self.class.name) unless workspace.non_global_it_like_template?

        workspace.make_current
      end
    end
  end
end
