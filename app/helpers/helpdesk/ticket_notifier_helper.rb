# frozen_string_literal: true
module Helpdesk::TicketNotifierHelper
  REMARK_DELIMITER = '***---'
  JWT_EMAIL_START_DELIMITER = '[[TID]]:'
  JWT_EMAIL_END_DELIMITER = ':[[TID]]'
  USER_ACTION_REMARK_REQUIRED_KEY = 'remark_required'

  def hidden_ticket_identifier(mod)
    # Added below check to avoid adding hidden identifier for unnecessary modules
    # so that responses to the notification emails sent via email won't appending to the existing ticket IDs
    return unless needs_hidden_identifier?(mod)
    human_display_id = case mod
                        when Itil::ItTask
                          mod.taskable.human_display_id
                        when Itil::Approval, ::Approval::Record::Base
                          mod.approvable.human_display_id
                        else
                          mod.human_display_id
                       end
    encoded_display_id = "[#{mod.account.ticket_id_delimiter}#{human_display_id}]"
    hidden_content = hidden_identifier_content(mod, encoded_display_id, 'tkt') # TODO: cleanup "esm_ws_email_collab_v1" flag in such a way that only non ticket modules use this method
    should_add_ws_identifier = WorkspaceStrategies::Helpers::EmailTicket.fetch(:should_add_ws_identifier?, mod: mod)
    hidden_content += hidden_identifier_content_with_ws_context(mod, encoded_display_id, 'tkt') if should_add_ws_identifier
    hidden_content.html_safe
  end

  def hidden_approval_content(mod, subject, from, user_action_approval_key = nil, lang = nil)
    return unless (mod.is_a?(Itil::Approval) || mod.is_a?(Approval::Record::Base)) && needs_hidden_approval_content?(mod.approvable)

    hidden_identifier_content(mod, mod.id, 'aprvl').html_safe + get_approved_rejected_auto_fill_links(subject, from, mod, user_action_approval_key, lang)
  end

  def needs_hidden_approval_content?(mod)
    Itil::Approval::ITIL_APPROVABLES.include?(mod.class.name) && Account.current.email_approval_enabled?(mod)
  end

  def hidden_identifier_content(mod, id, mod_name)
    %(<span title="fd_#{mod_name}_identifier" style='font-size:0px; font-family:"fd#{mod_name}id"; min-height:0px; height:0px; opacity:0; max-height:0px; line-height:0px; color:#ffffff'>#{id}:#{mod.account_id}:fs</span>)
  end

  def hidden_identifier_content_with_ws_context(mod, id, mod_name)
    %(<span title="fd_#{mod_name}_ws_identifier" style='font-size:0px; font-family:"fd#{mod_name}wsid"; min-height:0px; height:0px; opacity:0; max-height:0px; line-height:0px; color:#ffffff'>#{id}:#{mod.account_id}:#{mod.workspace_id}:fs</span>)
  end

  def get_approved_rejected_auto_fill_links(subject, from, approval, user_action_approval_key, lang = nil)
    return '' unless approval.approval_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
    new_line = generate_body_html('<br>')
    lang = approval.member.language if lang.blank?
    from_refined = get_refined_from_email_address(from)
    rejection_link = get_auto_fill_link(subject, from_refined, lang, approval, :reject)
    return new_line + rejection_link if user_action_approval_key.eql?(USER_ACTION_REMARK_REQUIRED_KEY)
    approval_link = get_auto_fill_link(subject, from_refined, lang, approval, :approve)
    new_line + approval_link + rejection_link
  end

  def get_refined_from_email_address(from)
    # We are doing to send normal email instead of friendly email (e.g Test <helpdesk@localhost.freshservice-dev.com>)
    (from.index('<') && from.index('>')) ? from[(from.index('<') + 1)..(from.index('>') - 1)] : from
  end

  def get_auto_fill_link(subject, from, lang, approval, action)
    action_translated = I18n.t("itil.approvals.#{action}", locale: lang)
    action_token, style, instruction_msg = get_action_related_link_content(approval, action)
    plain_body = "\r\n\r\n#{REMARK_DELIMITER}#{instruction_msg}\r\n\r\n#{JWT_EMAIL_START_DELIMITER}#{action_token}#{JWT_EMAIL_END_DELIMITER}"
    encoded_body = URI.encode_www_form_component(plain_body)
    body = encoded_body.gsub(URI.encode_www_form_component(" "), '%20')
    refined_subject = URI.encode_www_form_component(subject).gsub(URI.encode_www_form_component(" "), '%20')
    generate_body_html("<a href='mailto:#{from}?subject=#{refined_subject}&body=#{body}', style='#{style}'>#{action_translated}</a>")
  end

  def get_action_related_link_content(approval, action)
    if action.eql?(:approve)
      action_token = approval.generate_jwt_token_with_action(:approved)
      style = 'background:#12344d;color:#ffffff;margin-right: 8px;border-radius:4px;padding: 6px 12px;display:inline-block;min-width:85px;text-align:center;font-size: 14px;font-weight: 600;text-decoration:none;'
    else
      action_token = approval.generate_jwt_token_with_action(:rejected)
      style = 'background:#f5f7f9;color:#12344d;border:1px solid #cfd7df;border-radius:4px;padding:6px 12px;display:inline-block;min-width:70px;text-align:center;font-weight:600;text-decoration:none;'
    end
    instruction_msg = "#{I18n.t("itil.approvals.#{action}_instruction")}---***\r\n\r\n***---#{I18n.t('itil.approvals.caution_instruction')}---***"
    [action_token, style, instruction_msg]
  end

  def needs_hidden_identifier?(mod)
    [Helpdesk::Ticket, Itil::Problem, Itil::Change, Itil::Release, Itil::ItTask, Itil::Approval, ::Approval::Record::Base].any? { |klass| mod.is_a?(klass) }
  end

  def survey_url(ticket, rating, id_token)
    support_customer_survey_url(id_token, rating, host: ticket.portal_host, protocol: Account.current.url_protocol)
  end

  def survey_v4_url(ticket, id_token)
    support_fill_customer_survey_url(id_token, host: ticket.portal_host, protocol: Account.current.url_protocol)
  end

  def survey_v4_question_url(ticket, id_token, question_id, choice_id)
    support_fill_customer_survey_url(id_token, host: ticket.portal_host, question_id: question_id, choice_id: choice_id, protocol: Account.current.url_protocol)
  end
end
