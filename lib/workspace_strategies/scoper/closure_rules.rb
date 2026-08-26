# frozen_string_literal: true

module WorkspaceStrategies
  module Scoper
    class ClosureRules < WorkspaceStrategies::Scoper::Base
      def initialize(mod:, workspace:, config_type:, runtime_scope: nil)
        @config_type = config_type
        super(mod: mod, workspace: workspace, runtime_scope: runtime_scope)
      end

      private

      attr_reader :config_type

      def account_scope
        Config.public_send("ws_closure_rules_#{config_type}_config", Account.current.global_workspace_from_cache)
      end

      def local_scope
        Config.public_send("ws_closure_rules_#{config_type}_config", workspace)
      end
    end
  end
end
