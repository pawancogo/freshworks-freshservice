# frozen_string_literal: true

module Helpdesk
  module Email
    module Msp
      class DomainUtil
        def initialize(account = Account.current)
          @account = account
        end

        def all_workspaces_have_permissible_domains?
          workspaces_without_domains.empty?
        end

        def exactly_one_workspace_without_permissible_domain?
          workspaces_without_domains.size == 1
        end

        def exactly_one_workspace_without_permissible_domain
          return unless exactly_one_workspace_without_permissible_domain?

          @account.workspaces.find_by(display_id: workspaces_without_domains.first)
        end

        def more_than_one_workspace_without_permissible_domain?
          workspaces_without_domains.size > 1
        end

        private

        DEFAULT_IDS = [ Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]

        private_constant :DEFAULT_IDS

        def workspace_with_domains
          @workspace_with_domains ||= @account.helpdesk_permissible_domains
                                              .where.not(workspace_id: DEFAULT_IDS)
                                              .distinct
                                              .pluck(:workspace_id)
        end

        def total_workspaces
          @total_workspaces ||= @account.workspaces_from_cache
                                        .where.not(display_id: DEFAULT_IDS)
                                        .pluck(:display_id)
        end

        def workspaces_without_domains
          @workspaces_without_domains ||= total_workspaces - workspace_with_domains
        end
      end
    end
  end
end
