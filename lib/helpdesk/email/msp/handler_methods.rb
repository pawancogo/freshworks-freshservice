# frozen_string_literal: true
# This module provides methods to reset the email context when the recipient email is the global mailbox.
# When an email is sent to the global mailbox, it determines the appropriate client for ticket creation, facilitating the ticketing process.

module Helpdesk
  module Email
    module Msp
      module HandlerMethods
        private

        # Sets the email processing context based on the sender's domain.
        # Returns true if the context is successfully set; false otherwise.
        # reset_cache to explicitly reset memoized variables(@_existing_user and @_existing_user_workspace)
        def set_context_based_on_msp
          reset_cache
          reset_email_config(existing_user_workspace) and return if existing_user && existing_user_workspace

          domain_obj = Account.current.helpdesk_permissible_domains.find_by(domain: from_email[:domain])
          reset_email_config(domain_obj.workspace) and return if domain_obj.present?

          reset_based_on_ws_domains
        end

        def reset_based_on_ws_domains
          reset_to_catch_all_workspace and return if util_klass.all_workspaces_have_permissible_domains?
          reset_to_workspace_without_domain and return if util_klass.exactly_one_workspace_without_permissible_domain?
          reset_to_catch_all_workspace and return if util_klass.more_than_one_workspace_without_permissible_domain?
        end

        # We give priority to original_email for the case where disable_agent_forward is false
        def existing_user
          @_existing_user ||= account.user_emails.user_for_email(from_email[:original_email] || from_email[:email]) || false
        end

        def existing_user_workspace
          @_existing_user_workspace ||= existing_user.workspace_users.first&.workspace
        end

        def reset_email_config(workspace)
          @reset_context = workspace
        end

        def reset_to_workspace_without_domain
          workspace = util_klass.exactly_one_workspace_without_permissible_domain
          reset_email_config(workspace)
        end

        def reset_to_catch_all_workspace
          workspace = Account.current.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          reset_email_config(workspace)
        end

        def util_klass
          @_util_klass ||= DomainUtil.new
        end

        def reset_cache
          @_existing_user = nil
          @_existing_user_workspace = nil
        end
      end
    end
  end
end
