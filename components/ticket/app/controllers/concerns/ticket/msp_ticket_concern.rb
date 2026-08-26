# frozen_string_literal: true
module Ticket
  module MspTicketConcern
    extend ActiveSupport::Concern

    private

    def assign_workspace
      return unless @reset_context

      @item.workspace_id = @reset_context.display_id
    end

    def reset_current_context
      reset_by_requester_id if requester_id.present?
      reset_by_email if email.present?
    end

    def reset_by_requester_id
      user = Account.current.associated_users.find_by(id: requester_id)
      return unless user

      reset_current_workspace(user.client)
    end

    def reset_by_email
      return reset_current_workspace(existing_user_workspace) if existing_user && existing_user_workspace

      domain_obj = Account.current.helpdesk_permissible_domains.find_by(domain: email_domain)
      return reset_current_workspace(domain_obj.workspace) if domain_obj.present?

      reset_by_workspace_domain_fallbacks
    end

    def reset_current_workspace(workspace)
      params[cname][:workspace_id] = workspace.display_id
      workspace.make_current
      @reset_context = @current_context = workspace
    end

    def existing_user
      @_existing_user ||= Account.current.user_emails.user_for_email(params[cname][:email])
    end

    def existing_user_workspace
      @_existing_user_workspace ||= existing_user.client
    end

    def reset_by_workspace_domain_fallbacks
      return reset_to_primary_workspace if util_klass.all_workspaces_have_permissible_domains?
      return reset_to_only_workspace_without_domain if util_klass.exactly_one_workspace_without_permissible_domain?
      return reset_to_primary_workspace if util_klass.more_than_one_workspace_without_permissible_domain?
    end

    def reset_to_only_workspace_without_domain
      workspace = util_klass.exactly_one_workspace_without_permissible_domain
      reset_current_workspace(workspace)
    end

    def reset_to_primary_workspace
      reset_current_workspace(Workspace.primary_workspace)
    end

    def email
      params[cname][:email]
    end

    def requester_id
      params[cname][:requester_id]
    end

    def email_domain
      email.split('@').last
    end

    def util_klass
      @_util_klass ||= Helpdesk::Email::Msp::DomainUtil.new
    end
  end
end
