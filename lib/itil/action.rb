module Itil::Action

  include WhiteListHelper
  include ParserUtil
  include ::Workflow::WorkflowHelperUtil
  include Utils::Sanitizer
  include DocumentGenerator::Ticket::CommonMethods

  def itil_email_to_requester(act_on)
    if act_on.requester_has_email?
      act_on.account.make_current
      Itil::Notifier.email_notification({
        mod: act_on,
        orig_content: act_hash[:email_body].to_s,
        email_body: substitute_placeholders_for_requester(act_on, :email_body, act_hash).html_safe,
        recipients: act_on.requester.email,
        subject: substitute_placeholders_for_requester(act_on, :email_subject, act_hash),
        email_type: EmailHelper::SYSTEM
      }).deliver_custom
      add_activity("Sent an email to the requester")
      self.external_attr[:rule].set_action_change(:send_email_to_requester,{
        id: act_on.requester.id,
        name: act_on.requester.name
      }) if self.external_attr[:rule]
    end
  end

  def add_note(act_on)
    emails = Array(act_hash[:"value_#{act_hash[:identity]}"])
    if lookup_data?(act_on)
      user_ids = handle_lookup_data(act_on, [])
      emails.concat(lookup_all_users(user_ids, :email).map(&:email)) if user_ids.present?
    end
    emails.concat(user_lookup_data(act_on, :email).map(&:email)) if service_request_lookup?(act_on)
    body_key = :"body_html_#{act_hash[:identity]}"
    template = act_hash[body_key]
    body_text = substitute_placeholders(act_on,body_key,act_hash)
    if act_on.is_a?(Helpdesk::Ticket)
      attachments = act_on.attachment_list({ attachments: true, item_attachments: true }) if template.to_s =~ /{{include_attachments}}/
      add_ticket_note(act_on, emails, body_text, attachments)
    else
      note = add_itil_note(act_on, emails, body_text)
      add_system_changes(note, act_on) if note
      external_attr[:rule].set_action_change(:add_note, note_type(act_on, note, emails)) if external_attr[:rule] && note
    end
  end

  def add_ticket_note(act_on, emails, body_text, act_attachments)
    note = act_on.notes.build(:private => "true".eql?(act_hash[:"private_#{act_hash[:identity]}"]))
    note.build_note_body
    note.note_body.body_html = body_text
    note.schema_less_note.to_emails = emails
    note.account_id = act_on.account_id
    note.user_id = Account.current.system_user_from_cache.id
    note.source = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"]
    note.incoming = false
    note.attachments = include_note_attachments(act_on, act_attachments) if act_attachments && act_attachments[0]
    add_system_changes(note, act_on)
    self.external_attr[:rule].set_action_change(:add_note, {
      private: note.private ? 1 : 0,
      to_emails: emails
    }) if self.external_attr[:rule]
    note.skip_automation = true
    note.save_note!
    #Explicity setting updated_at of the ticket, because update_parent in note callbacks would be skipped(skip_automation) and if note addition is the only action in workflow, 
    #ticket object wont be saved as there wont be any change in the ticket.
    act_on.updated_at = note.created_at
  ensure
    note.attachments.destroy_all if note.new_record?
  end

  def set_description(act_on)
    entity_body = act_on.safe_send("#{act_on.class.name.demodulize.downcase}_body")
    description_placeholders_substituted = substitute_placeholders(act_on, :'description', act_hash)
    attributes = { ticket_body_attributes: { description_html: description_placeholders_substituted } }
    sanitize_body_hash(attributes, :ticket_body_attributes, 'description')
    entity_body.description = attributes[:ticket_body_attributes][:description]
    entity_body.description_html = attributes[:ticket_body_attributes][:description_html]
    external_attr[:rule].set_action_change(:description, Enrichment::Constant::DONT_CARE_VALUE) if external_attr[:rule]
  end

  def add_responder_group(act_on)
    # for `value' of length 1 we receive it as a String, Array of stringified integers otherwise
    check_and_add_active_responder_groups(ticket: act_on, group_ids: Array(value).map(&:to_i))
  end

  def generate_document(act_on)
    return unless act_on.service_request?

    service_catalog_ids = act_hash[:value] || []

    act_on.requested_catalog_items.where(item_id: service_catalog_ids).includes(:item).each do |requested_item|
      result = DocumentGenerator::GenerationValidator.validate(requested_item)
      if result.success?
        requested_item.auto_generate_document
      else
        error_msg = construct_document_generation_error(result.errors.first.code)
        if Account.current.er_subflows?
          action_changes = external_attr[:rule].instance_variable_get(:@action_changes) || {}
          action_changes[:generate_document] ||= {}
          action_changes[:generate_document][:messages] ||= []
          action_changes[:generate_document][:messages].push(error_msg[:value][:message])
          true
        else
          actions_performed = external_attr[:rule].instance_variable_get(:@actions_performed)
          actions_performed.push(error_msg)
          false
        end
      end
    end
  end

  private

  def construct_document_generation_error(message)
    { name: :generate_document, value: { message: } }
  end

  def include_note_attachments(act_on, act_on_attachments)
    account = act_on.account
    act_on_attachments.each_with_object([]) do |attach, created_attachments|
      attributes = attach.attributes.except('id', 'attachable_id', 'attachable_type', 'created_at', 'updated_at')
      attributes['attachable_type'] = 'Helpdesk::Note'
      att = account.attachments.new(attributes)
      if att.save
        Helpdesk::Attachment.copy_attachment_to_s3(att.id, att.get_attachment_name, attach.content.bucket_name, attach.content.path)
        created_attachments << att
      end
    end
  end

  def send_internal_email act_on, receipients
    act_on.account.make_current
    Itil::Notifier.email_notification({
      mod: act_on, 
      email_body: substitute_placeholders(act_on, :email_body, act_hash).html_safe,
      recipients: receipients,
      subject: substitute_placeholders(act_on, :email_subject, act_hash),
      email_type: EmailHelper::SYSTEM
    }).deliver_custom
  end

  def add_system_changes(obj, act_on)
    return unless self.external_attr[:rule]
    # hack to add simple system_changes on child_entities
    # if the event has system_changes, hypertrail will ignore these events
    if self.external_attr[:rule].is_a?(VaRule)
      obj.system_changes= self.external_attr[:rule].collect_action_changes(act_on, {})
    else
      obj.system_changes= self.external_attr[:rule].collect_action_changes(act_on, {}, 
        self.external_attr[:rule].workflow, {}, act_on.workflow_owner)
    end
  end

  def system_changes_for_task(act_on)
    return unless external_attr[:rule]
    if external_attr[:rule].is_a?(VaRule)
      external_attr[:rule].collect_action_changes(act_on, {})
    else
      external_attr[:rule].collect_action_changes(act_on, {}, external_attr[:rule].workflow, {}, act_on.workflow_owner)
    end
  end

  def add_itil_note(act_on, emails, body_text)
    if act_on.is_a?(Itil::Change)
      is_private_note = private_note?
      build_itil_note(act_on, emails, body_text, is_private_note) if Account.current.portal_config?(:request_for_change) || is_private_note
    else
      build_itil_note(act_on, emails, body_text)
    end
  end

  def build_itil_note(act_on, emails, body_text, note_type = 1)
    act_on.notes.build(user_id: Account.current.system_user_from_cache.id, to_emails: emails, body_html: body_text, private: note_type)
  end

  def private_note?
    "true".eql?(act_hash[:"private_#{act_hash[:identity]}"])
  end

  def note_type(act_on, note, emails)
    act_on.is_a?(Itil::Change) ? { private: note.private, to_emails: emails } : { private: 0, to_emails: emails }
  end

  def resolve_cc_users(act_on, recipients) # todo: clean up er_wf_email_cc_bcc
    return [], nil unless (Va::Action::CC_MAPPING.keys & recipients).present?
    curr_account = Account.current || act_on.account
    white_listed_cc_users = {tkt_cc: [], reply_cc: [], cc_emails: []}
    white_listed_cc_emails = []
    ignorable_emails = curr_account.all_email_configs.pluck("LOWER(reply_email), LOWER(to_email)").flatten
    ignorable_emails << curr_account.system_user_from_cache.email.downcase
    recipients.delete_if do |recipient|
      if Va::Action::CC_MAPPING.key?(recipient)
        email_list = act_on.cc_email[Va::Action::CC_MAPPING[recipient]]
        email_list.each do |cc_user|
          cc_user_email = parse_email(cc_user)[:email].downcase
          unless ignorable_emails.include?(cc_user_email)
            white_listed_cc_users[Va::Action::CC_MAPPING[recipient]] << cc_user
            white_listed_cc_emails << cc_user_email
          end
        end
      end
    end
    white_listed_cc_emails.uniq!
    white_listed_cc_users.each { |_key, value| value.uniq! }
    return white_listed_cc_emails, white_listed_cc_users
  end

  def lookup_all_users(user_list, field_list)
    Account.current.users.where(id: user_list).select(field_list)
  end

  def check_and_add_active_responder_groups(ticket:, group_ids:)
    responders_validator = Ticket::OncallWorkflowResponderDelegator.new({group_ids: group_ids}, ticket)
    if responders_validator.valid?
      valid_group_ids = group_ids
    else
      error_msgs = responders_validator.errors.messages.to_h.reject { |_key, value| value.empty? }
      valid_group_ids = log_failures_and_filter_valid_group_ids(errors: error_msgs, ticket: ticket, group_ids: group_ids)
    end
    return if valid_group_ids.blank?
    ticket.ticket_responders_attributes = { group_ids: valid_group_ids }
    set_action_changes_for_responder_groups(group_ids: valid_group_ids, ticket: ticket)
  end

  # this method will filter out invalid group ids and log the failures for the activities in hypertrail
  def log_failures_and_filter_valid_group_ids(errors:, ticket:, group_ids:)
    erroneous_group_ids = []
    failure_msgs = []
    errors.each do |error_category, error_list|
      if [:ticket_id, :responder_limit].include?(error_category)
        failure_msgs = construct_group_failure_msgs(error_list: error_list, ticket: ticket)
        # there is no scope of collating valid group ids if its a invalid ticket or if responder limit is reached
        break
      elsif error_category == :group_ids
        failure_msgs = construct_group_failure_msgs(error_list: error_list, ticket: ticket)
        erroneous_group_ids.concat(error_list.flat_map { |error_msg| error_msg[:group_ids] }).compact
      end
    end

    eligible_group_ids = group_ids - erroneous_group_ids
    complete_failure = eligible_group_ids.blank? || erroneous_group_ids.blank?
    set_responder_group_failure_for_activities(failure_msgs, complete_failure: complete_failure)
    erroneous_group_ids.blank? ? nil : eligible_group_ids
  end

  # this is required for populating the activities in hypertrail
  def set_action_changes_for_responder_groups(group_ids:, ticket:)
    return unless external_attr[:rule]
    external_attr[:rule].set_action_change(:ticket_responders_from_workflow, group_id_and_name_mapping(group_ids: group_ids, ticket: ticket))
  end

  def set_responder_group_failure_for_activities(failure_msgs, complete_failure:)
    return unless external_attr[:rule]
    external_attr[:rule].failed_actions_performed({ name: :add_responder_group, value: []}) if complete_failure
    external_attr[:rule].set_action_change(:ticket_responders_workflow_failures, failure_msgs)
  end

  def construct_group_failure_msgs(error_list:, ticket:)
    error_list.map do |error|
      {
        groups: error[:group_ids].present? ? group_id_and_name_mapping(group_ids: error[:group_ids], ticket: ticket) : nil,
        err_msg: error[:message]
      }
    end
  end

  def group_id_and_name_mapping(group_ids:, ticket:)
    # fetching groups from ticket instead of Account.current as global workflows might be configured for the account with groups from multiple workspaces.
    matching_groups = ticket.workspace.groups_from_cache.select { |group| group_ids.include?(group.id) }
    matching_groups.map { |group| { id: group.id, name: group.name } }
  end
end
