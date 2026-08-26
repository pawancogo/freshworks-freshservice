# frozen_string_literal: true

module Ticket
  module MspTicketValidation
    extend ActiveSupport::Concern

    included do
      validate_for_account :client_validation, mode: :msp

      # Contact related validation for strategy
      validate_for_account :email_validation, mode: :msp, if: -> { email.present? && errors['workspace_id'].blank? }
      validate_for_account :requester_id_domain_validation, mode: :msp, if: -> { requester_id.present? }
      validate_for_account :requested_for_email_validation, mode: :msp, if: -> { requested_for_email.present? }
      validate_for_account :requested_for_id_domain_validation, mode: :msp, if: -> { requested_for_id.present? }
    end

    private

    def workspace_object
      @_workspace_object ||= Account.current.workspaces_from_cache.find_by(display_id: (@item&.workspace_id || @current_context&.display_id || workspace_id))
    end

    def client_validation
      return if workspace_id.nil?

      errors.add(:workspace_id, CustomTranslate.by_strategy('helpdesk.tickets.invalid_workspace')) if invalid_workspace?
      errors.add(:workspace_id, CustomTranslate.by_strategy('validation.inactive_ws')) if workspace_object&.inactive?

      # Check workspace access when MSP client ACL is enabled
      return unless ::Account.current.msp_client_acl? && ::User.current&.agent?
      errors.add(:workspace_id, ::CustomTranslate.by_strategy('helpdesk.tickets.workspace_not_accessible')) unless ::WorkspaceStrategies::Helpers::User.fetch(:workspace_access, ::User.current, workspace_id)
    end

    def invalid_workspace?
      workspace_object.nil? ||
      (!workspace_id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) &&
        (workspace_object.display_id != workspace_id) && (workspace_object.display_id != @item&.workspace_id))
    end

    def requester_id_domain_validation
      return if @reset_context && workspace_object.primary? && !@item&.service_request?
      return if Helpdesk::Email::Msp::DomainUtil.new.exactly_one_workspace_without_permissible_domain?

      user = Account.current.associated_users.find_by(id: requester_id)
      return unless user
      return if user.agent? && @item&.service_request?

      errors.add(:requester_id, CustomTranslate.by_strategy('helpdesk.tickets.invalid', value: 'contact')) unless user.belongs_to_workspace?(workspace_object)
    end

    def requested_for_email_validation
      return unless workspace_object

      validate_existing_user(attribute_name: :requested_for, email: requested_for_email) unless @reset_context && workspace_object.primary?
      validate_email_domain(attribute_name: :requested_for, email: requested_for_email) if errors['requested_for'].blank?
    end

    def requested_for_id_domain_validation
      return unless workspace_object

      user = Account.current.associated_users.find_by(id: requested_for_id)
      return unless user
      return if user.agent?

      errors.add(:requested_for_id, CustomTranslate.by_strategy('helpdesk.tickets.user_email_not_belongs_to_workspace', value: 'requested_for_id')) unless user.belongs_to_workspace?(workspace_object)
    end

    def email_validation
      return unless workspace_object
      # catch all client doesn't need domain validation only if @reset_context is set
      #
      # WHEN @reset_context is set:
      # Example (fallback flow):
      # - Client A → pepsi.com, Client B → coke.com, Client C → miranda.com
      # - Request: workspace_id: 1, email: ajmal@zepto.com
      # - Behavior: set @reset_context and route to primary workspace (workspace_id: 2)
      # - Action: skip domain validation here (only in this fallback case)
      #
      # WHEN @reset_context is not set:
      # validation must run:
      # - A contact belonging to another client cannot create a ticket in the default client
      # - This closes the loophole where, after creating a new user in a specific client, subsequent tickets
      #   could be created in the primaryworkspace (workspace_id: 2) without proper validation
      validate_existing_user(attribute_name: :email, email: email) unless @reset_context && workspace_object.primary?
      validate_email_domain(attribute_name: :email, email: email) if errors['email'].blank?
    end

    def validate_existing_user(attribute_name: :email, email: email)
      return unless contact_by_email(email: email) # check if contact exists

      errors.add(attribute_name, CustomTranslate.by_strategy('helpdesk.tickets.user_email_not_belongs_to_workspace'), code: :user_email_not_belongs_to_client) unless contact_by_email(email: email).belongs_to_workspace?(workspace_object)
    end

    def validate_email_domain(attribute_name: :email, email: email)
      return if @reset_context && workspace_object.primary? && !@item&.service_request? # catch all client doesn't need domain validation for incident
      return if contact_by_email(email: email).present? # existing contact doesn't need domain validation
      return if @reset_context && Helpdesk::Email::Msp::DomainUtil.new.exactly_one_workspace_without_permissible_domain?

      domain = email.split('@').last
      allowed_domains = workspace_object.email_domains

      # VALIDATION CASES AND OUTCOMES:
      #
      # CLIENT A - HAS EMAIL DOMAINS CONFIGURED (allowed_domains present):
      # ----------------------------------------------------------------
      # Case A1: Email domain IS in allowed_domains list
      #   → Outcome: ALLOWED (early return)
      #
      # Case A2: Email domain is NOT in allowed_domains list:
      #   → Case A2a: Domain mapped to another client (exists in helpdesk_permissible_domains)
      #     → Outcome: BLOCKED with error "email_domain_error" + code :domain_mapped_to_another_client
      #   → Case A2b: Domain not mapped to any client (doesn't exist in helpdesk_permissible_domains)
      #     → Outcome: ALLOWED (early return)
      #
      # CLIENT B - NO EMAIL DOMAINS CONFIGURED (allowed_domains blank/nil):
      # -------------------------------------------------------------------
      # Case B1: Email domain mapped to another client (exists in helpdesk_permissible_domains)
      #   → Outcome: BLOCKED with error "email_domain_error" + code :domain_mapped_to_another_client
      #
      # Case B2: Email domain not mapped to any client (doesn't exist in helpdesk_permissible_domains)
      #   → Outcome: ALLOWED (early return)
      #
      # SUMMARY: Only blocks domains that are mapped to OTHER clients. Allows:
      # - Explicitly allowed domains (for clients with configured domains)
      # - Unmapped domains (for all clients)
      return if allowed_domains&.include?(domain)

      domain_obj = Account.current.helpdesk_permissible_domains.find_by(domain: domain)
      return unless domain_obj
      errors.add(attribute_name, CustomTranslate.by_strategy('helpdesk.tickets.email_domain_error'), code: :domain_mapped_to_another_client)
    end

    def contact_by_email(email: email)
      @contact_by_email ||= Account.current.user_emails.user_for_email(email)
    end
  end
end
