# frozen_string_literal: true

module Catalog
  module MspRequestedItemsValidation
    extend ActiveSupport::Concern

    included do
      # MSP domain validations for Request Items context
      validate_for_account :email_validation, mode: :msp, if: -> { email.present? && errors['workspace_id'].blank? }
      validate_for_account :requester_domain_validation, mode: :msp, if: -> { requester.present? }
      validate_for_account :requested_for_email_validation, mode: :msp, if: -> { requested_for.present? }
    end

    private

    def workspace_object
      @_workspace_object ||= Account.current.workspaces_from_cache.find_by(display_id: (workspace_id || @current_context&.display_id))
    end

    def requester_domain_validation
      return unless requester
      return if requester.agent?
      return if Helpdesk::Email::Msp::DomainUtil.new.exactly_one_workspace_without_permissible_domain?

      errors.add(:requester, CustomTranslate.by_strategy('helpdesk.tickets.invalid', value: 'contact')) unless requester.belongs_to_workspace?(workspace_object)
    end

    def requested_for_email_validation
      return unless workspace_object

      validate_existing_user(attribute_name: :requested_for, email: requested_for) unless workspace_object.primary?
      validate_email_domain(attribute_name: :requested_for, email: requested_for) if errors['requested_for'].blank?
    end

    def email_validation
      return unless workspace_object
      validate_existing_user
      validate_email_domain(attribute_name: :email, email: email) if errors['email'].blank?
    end

    def validate_existing_user(attribute_name: :email, email: email)
      contact = contact_by_email(email: email)
      return unless contact
      return if contact.agent? && attribute_name.eql?(:email)

      errors.add(attribute_name, CustomTranslate.by_strategy('helpdesk.tickets.user_email_not_belongs_to_workspace'), code: :user_email_not_belongs_to_client) unless contact.belongs_to_workspace?(workspace_object)
    end

    def validate_email_domain(attribute_name: :email, email: email)
      return if contact_by_email(email: email).present?
      return if @reset_context && Helpdesk::Email::Msp::DomainUtil.new.exactly_one_workspace_without_permissible_domain?

      domain = email.split('@').last
      allowed_domains = workspace_object.email_domains

      # Allow if explicitly configured for the workspace
      return if allowed_domains.include?(domain)

      # Block only when domain is mapped to ANOTHER workspace
      domain_obj = Account.current.helpdesk_permissible_domains.find_by(domain: domain)
      return unless domain_obj
      errors.add(attribute_name, CustomTranslate.by_strategy("helpdesk.tickets.email_domain_error_#{attribute_name.to_s}"), code: :domain_mapped_to_another_client)
    end

    def contact_by_email(email: email)
      Account.current.user_emails.user_for_email(email)
    end
  end
end
