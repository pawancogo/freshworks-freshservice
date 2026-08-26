# frozen_string_literal: true
module Users::Helper
  def ba_in_it_workspace?(workspace_id)
    workspace = find_workspace(workspace_id)
    workspace.it_like_template?
  end

  def non_it_primary_workspace?(workspace_id)
    workspace = find_workspace(workspace_id)
    Workspace.single_workspace_mode && workspace.business_workspace?
  end

  def find_client_based_on_email_domain(email)
    domain = email.split('@').last
    msp_client = Account.current.msp_client
    return nil unless msp_client
    permissible_domains = msp_client.email_domains
    if permissible_domains.present?
      return msp_client if permissible_domains.include?(domain)
    else
      permissible_domains = Account.current.helpdesk_permissible_domains.map(&:domain)
      return msp_client unless permissible_domains.include?(domain)
    end

    nil
  end

  # Finds another user with the same email (primary/secondary) in the current account.
  # Returns nil if no such user is found, or the email already belongs to the passed user_id.
  def other_user_with_email_in_current_account(email, user_id)
    user_email = Account.current.user_emails.find_by(email: email.to_s.downcase)
    return if user_email.nil?
    return if user_id.present? && user_email.user_id == user_id.to_i
    user_email.user
  end

  # Checks if the given email is already taken as an alias (secondary) by another user in the current org.
  # Returns true if the email is already taken as an alias, false otherwise.
  def email_already_taken_as_alias?(new_eml, is_edit_call, old_eml)
    new_eml = new_eml.to_s.downcase
    old_eml = old_eml.to_s.downcase
    response = Freshid::V2::Models::User.find_by_alias(new_eml)
    email_taken_as_alias = response && response.email != new_eml
    alias_belongs_to_other_user = (is_edit_call && response && response.email != old_eml)
    (email_taken_as_alias && (alias_belongs_to_other_user || (!is_edit_call))) ? true : false
  end

  private

  def find_user(user_id, email)
    @user = nil # reset the user object.
    @user = current_account.user_emails.user_for_email(email) unless email.blank?
    @user = current_account.all_users.find(user_id) if @user.blank?
  end

  def find_workspace(workspace_id)
    current_workspace = Workspace.current if Workspace.current.try(:display_id) == workspace_id
    current_workspace || Workspace.find_by(display_id: workspace_id)
  end
end
