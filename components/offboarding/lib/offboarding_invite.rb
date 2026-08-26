# frozen_string_literal: true
module OffboardingInvite
  include Offboarding::Constants
  include OffboardingLookupHelper

  def send_email_invite(offboarding_request, actors, initiator_pending_submission = false, event = :invite) # here actors will always array
    return if actors.blank?
    account = offboarding_request.account
    preload_lookup_fields([offboarding_request])
    placeholder_hash = offboarding_request.placeholders_hash
    actors_info = offboarding_request.get_actors_info
    return if actors_info.blank?

    # fallback for from_email added below to prevent 500 error if user has not configured company-wise helpdesk email in MSP mode
    params = {
      initiator_email:  actors_info[INITIATOR].try('[]', :email),
      from_email: portal_email_config(account).try(:friendly_email) || account.primary_email_config.friendly_email,
      email_config: portal_email_config(account)
    }
    event = event.eql?(:invite) ? "" : I18n.t('support.employee_offboarding.mail.reminder')
    actors.each do |actor_id|
      next if (to_email = actors_info[actor_id].try('[]', :email)).blank?
      email_config = initiator_pending_submission ? asset_form.initiator_email_template : asset_form.email_template(actor_id)
      email_template = email_config.get_requester_template # here 0 returns subject and 1 returns body of the email
      params[:from_email], params[:email_config] = fetch_from_email(account, email_config) if from_email_present?(account, email_config)
      params[:to_email] = to_email
      params[:actor] = actor_id
      params[:subject] = event + Liquid::Template.parse(email_template[0]).render(placeholder_hash)
      params[:link] = Rails.application.routes.url_helpers.get_details_support_offboarding_url(id: offboarding_request.display_id, host: portal_host(account), protocol: portal_protocol(account), actor_id: actor_id)
      params[:body] = Liquid::Template.parse(email_template[1]).render(placeholder_hash.merge("stakeholder_form_url" => params[:link]))
      Offboarding::StakeholderNotifier.send_with_sidekiq(:send_invite, params)
      delegatee_id = actors_info[actor_id].try('[]', "delegatee_id")
      Offboarding::StakeholderNotifier.send_with_sidekiq(:send_delegatee_invite, params, delegatee_id, actors_info) if can_send_delegate_email?(delegatee_id)
    end
  end

  private

  def portal_host(account)
    not_main_portal? ? Portal.current.portal_url : account.host
  end

  def fetch_from_email(account, email_config)
    options = email_config.options.with_indifferent_access
    email_config_id = options.dig(:from_email)
    workspace_id = options.dig(:workspace_id)
    workspaces = account.workspaces.visible
    workspace = workspaces.find_by(display_id: options.dig(:workspace_id) || Workspace.primary_workspace_display_id )
    email_config = workspace.email_configs.find_by(id: email_config_id) || workspace.primary_email_config
    return email_config.friendly_email, email_config
  end

  def from_email_present?(account, email_config)
    email_config.options.present? && email_config.options.with_indifferent_access.dig(:from_email).present?
  end

  def portal_protocol(account)
    Portal.current ? Portal.current.url_protocol : account.url_protocol
  end

  def portal_email_config(account)
    not_main_portal? ? Portal.current.primary_email_config : account.primary_email_config
  end

  def not_main_portal?
    Portal.current && !Portal.current.main_portal
  end

  def can_send_delegate_email?(delegatee_id)
    delegatee_id.present? && !account.skip_delegate_eob_eof?
  end
end
