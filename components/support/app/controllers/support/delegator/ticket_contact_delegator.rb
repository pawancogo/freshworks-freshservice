# frozen_string_literal: true

# == TicketContactDelegator
#
# Delegates validation of requester and requested-for contacts (emails) in the
# Support Portal. Ensures the users are active and belong to the appropriate
# workspace as determined by email domain mappings and the current portal
# context.
#
# @example Validate requester and requested-for
#   delegator = Support::Delegator::TicketContactDelegator.new(
#     requester_email: "alice@example.com",
#     requested_for_email: "bob@client.com",
#     ticket_type: :service_request
#   )
#   delegator.valid? # runs all validations and populates `errors`
#
# @note Validation outcome is reported via `errors`. Methods add errors with
#   keys :requester and :requested_for using message 'support_portal_invalid_contact'.
# @note In Client Portal contexts, agents may also be treated as contacts of the
#   MSP client when validating membership and domains.
# @see #validate_contacts

module Support
  module Delegator
    class TicketContactDelegator < BaseDelegator
      validate :validate_email_presence
      validate :validate_contacts, if: -> { errors.blank? }

      # Initializes delegator with requester and requested-for context
      #
      # @param requester_email [String] Email of the user creating the ticket
      # @param requested_for_email [String, nil] Email of the user on whose behalf the ticket is created
      # @param ticket_type [Symbol, String] ticket type (e.g., :service_request, :incident)
      # @return [void]
      def initialize(requester_email:, requested_for_email: nil, ticket_type: :incident)
        @requester_email = requester_email
        @requested_for_email = requested_for_email
        @ticket_type = ticket_type
        @logged_in_user = User.current
      end

      private

      attr_reader :requester_email, :requested_for_email, :ticket_type, :logged_in_user

      # Runs the full validation sequence for both requester and requested-for emails.
      #
      # The checks run in order with short-circuiting on error:
      # 1. Presence for requester
      # 2. Deactivation for requester (and requested-for if applicable)
      # 3. Workspace/domain checks based on whether a user is logged in or guest
      #
      # @return [void] Adds errors to `errors` for invalid contacts
      def validate_contacts
        validate_deactivated_email(requester_email, :requester)
        return if errors.present?

        if requested_for_applicable?
          validate_deactivated_email(requested_for_email, :requested_for)
          return if errors.present?
        end

        logged_in_user ? validate_logged_in_user_for_email(requester_email, :requester) : validate_guest_user_for_email(requester_email, :requester)
        return if errors.present?

        validate_logged_in_user_for_email(requested_for_email, :requested_for) if requested_for_applicable? && service_request?
      end

      # Validates presence of requester email and adds an error when blank.
      #
      # @return [void]
      def validate_email_presence
        errors.add(:requester, message: 'support_portal_invalid_contact') if requester_email.blank?
      end

      # Validates the email is not deactivated as a requester in the portal context.
      #
      # @param email [String]
      # @param error_key [Symbol] :requester or :requested_for
      # @return [void]
      def validate_deactivated_email(email, error_key)
        contact = contact_for(email)
        errors.add(error_key, message: 'support_portal_invalid_contact') if contact&.deactivated_requester? || logged_in_user&.deactivated_requester?
      end

      # Validates that a logged-in user's email aligns with the current workspace/domain rules.
      #
      # @param email [String]
      # @param error_key [Symbol]
      # @return [void]
      def validate_logged_in_user_for_email(email, error_key)
        contact = contact_for(email)
        domain = domain_for(email)
        valid = valid_logged_in_user?(contact, domain)
        errors.add(error_key, message: 'support_portal_invalid_contact') unless valid
      end

      # Validates that a guest user's email aligns with the portal workspaces and domain rules.
      #
      # @param email [String]
      # @param error_key [Symbol]
      # @return [void]
      def validate_guest_user_for_email(email, error_key)
        contact = contact_for(email)
        domain = domain_for(email)
        valid = valid_guest_user?(contact, domain)
        errors.add(error_key, message: 'support_portal_invalid_contact') unless valid
      end

      # Determines validity for logged-in users.
      #
      # - Ensures the contact belongs to the logged-in user's workspace
      # - If workspace has email domains, domain must match one of them
      # - If workspace has no email domains, the domain must not match any active workspace
      #
      # @param contact [User, nil]
      # @param domain [String, nil]
      # @return [Boolean]
      def valid_logged_in_user?(contact, domain)
        workspace = logged_in_user.client
        return false unless workspace

        if contact.present?
          contact_workspace_id = contact.tagged_workspace_id
          return false if contact_workspace_id != workspace.display_id
        end

        if workspace.email_domains.present?
          email_matches_workspace?(domain, workspace)
        else
          !domain_matches_any_workspace?(domain)
        end
      end

      # Determines validity for guest users.
      #
      # - With contact: must belong to a workspace available in the current portal and
      #   satisfy domain checks if the workspace has domains
      # - Without contact: falls back to domain-only heuristics across portal workspaces
      #
      # @param contact [User, nil]
      # @param domain [String, nil]
      # @return [Boolean]
      def valid_guest_user?(contact, domain)
        return validate_guest_user(contact.client, domain) if contact.present?

        fallback_guest_validation(domain)
      end

      # Validates that a workspace (client) is part of the current portal and
      # the domain is permissible when the workspace has domain mappings.
      #
      # @param workspace [Client]
      # @param domain [String, nil]
      # @return [Boolean]
      def validate_guest_user(workspace, domain)
        is_ws_in_portal = current_portal_workspaces.include?(workspace)
        return email_matches_workspace?(domain, workspace) if is_ws_in_portal && workspace.email_domains.present?

        is_ws_in_portal
      end

      # Fallback validation used for guests without a matching contact.
      #
      # @param domain [String, nil]
      # @return [Boolean]
      def fallback_guest_validation(domain)
        if matching_workspace_for_domain(domain).present? && Portal.current
          current_portal_workspaces.any? { |ws| ws.display_id == matching_workspace_for_domain(domain).display_id }
        elsif workspaces_without_domain_mapping.size >= 1
          !domain_matches_any_workspace?(domain)
        else
          false
        end
      end

      # --- Helper Methods ---
      # Indicates whether the ticket is a service request.
      #
      # @return [Boolean]
      def service_request?
        ticket_type == :service_request
      end

      # Returns whether `requested_for_email` should be validated (present and different from requester).
      #
      # @return [Boolean]
      def requested_for_applicable?
        requested_for_email.present? && requested_for_email != requester_email
      end

      # Checks if a given domain matches one of the workspace's configured email domains.
      #
      # @param domain [String, nil]
      # @param workspace [Client]
      # @return [Boolean]
      def email_matches_workspace?(domain, workspace)
        workspace.email_domains.include?(domain)
      end

      # Returns true if the domain is mapped to any active workspace in the account.
      #
      # @param domain [String, nil]
      # @return [Boolean]
      def domain_matches_any_workspace?(domain)
        domain_obj = Account.current.helpdesk_permissible_domains.find_by(domain: domain)
        domain_obj && domain_obj.workspace.active?
      end

      # Returns all active workspaces available in the current portal.
      #
      # @return [Array<Client>]
      def current_portal_workspaces
        @current_portal_workspaces ||= Portal.current.workspaces.active_workspaces
      end

      # Returns display IDs of workspaces in the portal that have no domain mappings.
      #
      # @return [Array<Integer>] display_id collection
      def workspaces_without_domain_mapping
        current_portal_workspaces.filter_map { |ws| ws.display_id if ws.email_domains.blank? }
      end

      # Finds a workspace in the portal whose domain mappings include the given domain.
      # Results are memoized per domain.
      #
      # @param domain [String, nil]
      # @return [Client, nil]
      def matching_workspace_for_domain(domain)
        @matching_workspace_for_domain ||= {}
        @matching_workspace_for_domain[domain] ||= current_portal_workspaces.find { |ws| email_matches_workspace?(domain, ws) }
      end

      # Looks up a contact by email within the current account. Results are cached per email.
      #
      # @param email [String, nil]
      # @return [User, nil]
      def contact_for(email)
        Account.current.all_users.find_by(email: email)
      end

      # Extracts the domain portion from an email address. Results are cached per email.
      #
      # @param email [String, nil]
      # @return [String, nil]
      def domain_for(email)
        email.to_s.split('@').last
      end
    end
  end
end
