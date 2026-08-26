# frozen_string_literal: true
require 'freshservice_sdk'

module WorkspaceStrategies
  module Scoper
    class Base < FreshserviceSdk::WorkspaceStrategies::Scoper::Base

      private

      def account_scope
        Account.current.public_send(mod)
      end

      def local_scope
        workspace.public_send(mod)
      end

      def global_and_local_scope
        include_global ? account_scope.where(workspace_id: workspace.workspace_condition) : local_scope
      end
    end
  end
end
