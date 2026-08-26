# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class Configs < Seeds::BaseFixture
        include Seeds::Helper::Configs

        STATUS_BASED_CONFIG = %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved].freeze

        def seed
          seed_ticket_closure_rules unless current_account.cloned_account?
        end

        private

        ## Saving Closure Rules
        def seed_ticket_closure_rules
          global_workspace = current_account.workspaces_from_cache_by_display_ids[::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID].make_current

          ticket_closure_rules_config = {
            ticket: ticket_types_closure_config,
            workspace: global_workspace
          }

          Config.ws_closure_rules_ticket = ticket_closure_rules_config
          # We need to manually clear the cache for the global workspace as this class is wrapped in an ActiveRecord transaction and callbacks are triggered after the transaction is committed
          # During the callback execution, the last workspace set in the thread is not the global workspace and hence the cache is not cleared.
          Config.clear_cache_for(:ws_closure_rules_ticket, global_workspace.display_id)
        end

        def status_based_config
          { closed: STATUS_BASED_CONFIG, resolved: STATUS_BASED_CONFIG }
        end

        def ticket_types_closure_config
          {
            incident: status_based_config
          }.tap do |config|
            # Add service request closure rules if service catalog is enabled
            config[:service_request] = status_based_config if current_account.features_included?(:service_catalog)
          end
        end
      end
    end
  end
end
