module Support::SignupsHelper
  def customer_signup_fields
    current_account.contact_form.customer_signup_contact_fields
  end

  def render_as_list(form_builder, field)
    field_value = (field_value = @user.send(field.name)).blank? ? field.default_value : field_value
    required = (field.field_type == :default_email) ? true : field.required_in_portal
    CustomFields::View::DomElement.new(form_builder, :user, :signup, field, field.label_in_portal, field.dom_type,
                      required, true, field_value).construct
  end

  # Finds the workspace ID based on the email domain within a given portal.
  # - Returns the ID of the workspace whose email_domains include the email_domain.
  # - If no exact match, returns the ID of the *single* workspace with no email_domains defined,
  #   or the primary workspace ID if *all* workspaces have no email domains defined.
  # - Returns nil if the domain is restricted by a workspace outside this portal.
  # - Returns nil if no exact match and zero or multiple (>1 and <total) workspaces have no email_domains.
  def find_workspace_by_domain(email_domain, portal)
    return nil if portal.nil? || email_domain.blank?

    # Check if the domain is restricted by any workspace *outside* the current portal
    return nil if domain_restricted_elsewhere?(email_domain, portal)

    # Proceed to find workspace within the current portal
    find_workspace_in_portal(email_domain, portal)
  end

  # Checks if the email domain is restricted by any workspace outside the given portal.
  def domain_restricted_elsewhere?(email_domain, portal)
    domain = email_domain.downcase
    other_workspaces = current_account.workspaces.where.not(display_id: portal.workspace_ids)
    other_workspaces.any? do |workspace|
      workspace.email_domains.any? { |d| d.casecmp?(domain) }
    end
  end

  # Finds the appropriate workspace ID within the portal based on the email domain.
  # Finds the appropriate workspace display ID within a portal based on a given email domain.
  #
  # @param email_domain [String] The email domain to match against workspace email domains.
  # @param portal       [Portal] The portal containing a collection of workspaces.
  # @return [String, nil]
  #   - Returns the matching workspace's display_id as a string if an exact (case‑insensitive) domain match is found.
  #   - If no exact match, and exactly one workspace has no domains defined, returns that workspace's display_id.
  #   - If multiple workspaces have no domains defined, returns Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.
  #   - Returns nil if no conditions are met.
  def find_workspace_in_portal(email_domain, portal)
    workspaces_with_empty_domains = []

    portal.workspaces.each do |workspace|
      # Check for exact domain match (case-insensitive)
      if workspace.email_domains.present? && workspace.email_domains.map(&:downcase).include?(email_domain.downcase)
        return workspace.display_id.to_s # Exact match found, return immediately
      end

      # Track workspaces with no domains
      workspaces_with_empty_domains << workspace if workspace.email_domains.blank?
    end

    return workspaces_with_empty_domains.first.display_id.to_s if workspaces_with_empty_domains.count == 1

    return Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s if workspaces_with_empty_domains.count > 1

    # No exact match and default conditions not met
    nil
  end

  def get_domain_from_email(email)
    valid_emails = fetch_valid_emails(email)
    return false if valid_emails.length == 0

    parse_email_with_domain(valid_emails[0])[:domain]
  end
end
