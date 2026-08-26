# frozen_string_literal: true

module Va::EmailHelperMethods

  include Workflow::FunctionalDataUtil
  include AccountConstants
  include LookupDataHelperMethods

  IGNORE_LIST = [:email_subject, :external_emails]

  def substitute_placeholders_for_requester(act_on, content_key, act_hash)
    act_hash[content_key] = act_hash[content_key].to_s.gsub("{{ticket.status}}",
                                                            "{{ticket.requester_status_name}}")
    substitute_placeholders act_on, content_key, act_hash
  end

  def substitute_placeholders(act_on, content_key, act_hash)
    begin
      content = act_hash[content_key].to_s
      unless IGNORE_LIST.include?(content_key)
        content = RedCloth.new(content).html_safe
        content = parse_content(content)
      end
      render_hash = get_render_hash(act_on, content)
      Liquid::TemplateWrapper.parse(content).render(render_hash)
    rescue Liquid::SyntaxError, Liquid::FilterNotFound, Liquid::StandardError => ex
      # todo: raise InvalidConfigException - FS-252838
      Rails.logger.info("Exception raised while liquid parsing - substitute_placeholders, error_message: #{ex.message}, error_class: #{ex.class}")
      return ''
    end
  end

  def get_render_hash(act_on, content)
    render_hash = build_base_render_hash(act_on)
    add_conditional_attributes(render_hash, act_on, content)
    add_service_desk_url(render_hash, act_on)
    add_doer_attributes(render_hash) if @doer.present?
    add_parent_entity(render_hash, act_on) if act_on.is_a?(Itil::ItTask)
    resolved_placeholders(render_hash, act_on)
    render_hash
  end

  private

  def build_base_render_hash(act_on)
    module_name = (act_on.class == Cmdb::ConfigItem) ? 'asset' : act_on.class.name.demodulize.downcase
    {
      module_name => act_on,
      'service_desk_name_source' => { entity: act_on },
      'current_date_and_time' => Time.zone.now.strftime(Account.current.date_type(:short_day_with_time_and_zone)),
      'current_date_and_time_iso' => current_date_and_time_in_iso
    }
  end

  def add_conditional_attributes(render_hash, act_on, content)
    module_name = render_hash.keys.first
    add_comment_attribute(render_hash, act_on, module_name, content)
    add_ittask_attribute(render_hash, act_on, content)
    add_approval_attribute(render_hash, act_on, content)
  end

  def add_comment_attribute(render_hash, act_on, module_name, content)
    render_hash.update({'comment' => act_on.notes.last}) if module_name.eql?('ticket') && content =~ /comment/i
  end

  def add_ittask_attribute(render_hash, act_on, content)
    return unless content.include?('ittask')

    associated_entity = act_on.instance_variable_get(:@associated_evaluate_on)
    render_hash.update({ 'ittask' => associated_entity }) if associated_entity.present? && associated_entity.is_a?(Itil::ItTask)
  end

  def add_approval_attribute(render_hash, act_on, content)
    render_hash.update({'approval' => act_on.get_final_approval}) if act_on.respond_to?(:approvals) && content =~ /approval/i
  end

  def add_service_desk_url(render_hash, act_on)
    service_desk_url = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('service_desk_url', act_on)
    render_hash.update({'service_desk_url' => service_desk_url})
  end

  def add_doer_attributes(render_hash)
    render_hash.update({
      'event_performer_id' => @doer.id,
      'event_performer_name' => @doer.name,
      'event_performer_email' => @doer.email
    })
  end

  def add_parent_entity(render_hash, act_on)
    parent_entity = act_on.taskable
    render_hash.update({ Va::Util::ATTR_MAP[parent_entity.class.name] => parent_entity })
  end

  def parse_content(content)
    content_html = Nokogiri.HTML(content)
    content_html.css('p:contains("|")').each do |para|
      para.search('span').each do |s|
        s.replace(s.text)
      end
    end
    return URI::DEFAULT_PARSER.unescape(content_html.inner_html)
  end

  def collect_cc_emails(current_account, act_on, act_hash)
    cc_email_values = Set.new
    cc_email_values.merge(fetch_user_emails(act_on, act_hash))
    cc_email_values.merge(fetch_agent_group_emails(current_account, act_hash))
    cc_email_values.merge(fetch_requester_group_emails(act_hash))
    cc_email_values.merge(fetch_external_emails(act_on, act_hash))
    cc_email_values
  end

  def fetch_user_emails(act_on, act_hash)
    cc_email_values = Set.new
    values = act_hash.dig(:value)
    if values.is_a?(String) && values.match?(EMAIL_REGEX)
      # When flag is enabled, still the value key is mapped to external email
      # handling this case in this if condition to avoid breaking existing actions
      cc_email_values.merge([values.downcase.strip])
    else
      user_ids = Array(values).grep(/\A-?\d+\z/).map(&:to_i)
      if user_ids.any? || act_hash.key?(:lookup_data) || act_hash.key?(:sr_lookup_fields)
        user_id_values = Set.new(get_lookup_fields_and_additional_users(act_on, user_ids))
        user_emails = entity_metadata_for_record_ids(:all_users, user_id_values, blueprint_options: { include_workspace_data: "WorkspaceStrategies::Helpers::Workflow::#{Account.current.mode.to_s.camelize}::BaseConfiguration".constantize.fetch('workspace_data') }).values.map { |user| user[:email] }
        cc_email_values.merge(user_emails)
      end
    end
    cc_email_values
  end

  def fetch_agent_group_emails(current_account, act_hash)
    ag_ids = Array(act_hash.dig(:ag_list)).map(&:to_i)
    return [] if ag_ids.blank?
    current_account.groups.where(id: ag_ids).flat_map { |ag| ag.agents.collect(&:email) }
  end

  def fetch_requester_group_emails(act_hash)
    rg_ids = Array(act_hash.dig(:rg_list)).map(&:to_i)
    return [] if rg_ids.blank?
    rg_emails = entity_metadata_for_record_ids(:requester_groups, rg_ids, additional_associations: [:requesters], blueprint_options: { include_workspace_data: "WorkspaceStrategies::Helpers::Workflow::#{Account.current.mode.to_s.camelize}::BaseConfiguration".constantize.fetch('workspace_data'), include_requester_email: true })
    rg_emails.values.map { |rg| rg[:email] }.flatten!
  end

  def update_and_send_cc_emails(act_on, cc_email_values)
    ticket_cc_email_hash = act_on.cc_email_hash
    existing_emails = ticket_cc_email_hash[:cc_emails].map { |email| parse_email_text(email.downcase)[:email] }
    return if existing_emails.to_set == cc_email_values.to_set || cc_email_values.to_set.subset?(existing_emails.to_set)
    act_on.cc_email ||= ticket_cc_email_hash
    new_cc_emails = update_cc_emails(act_on, cc_email_values.to_a)
    return if new_cc_emails.blank?
    external_attr[:rule].set_action_change(:add_a_cc, new_cc_emails) if external_attr[:rule]
    Helpdesk::TicketNotifier.send_cc_email(act_on, { cc_emails: new_cc_emails, email_type: EmailHelper::SYSTEM })
    true
  end

  def update_cc_emails(act_on, cc_email_values)
    new_cc_emails = []
    [:cc_emails, :reply_cc].each do |key|
      if Account.current.er_wf_sep_observability?
        # Enhanced array conversion to prevent "no implicit conversion of nil into Array" errors
        next if (emails = cc_email_values - Array(act_on.cc_email[key])).blank?
        new_cc_emails |= emails
        act_on.cc_email[key] = Array(act_on.cc_email[key]) + emails
      else
        # Existing behavior
        next if (emails = cc_email_values - act_on.cc_email[key]).blank?
        new_cc_emails |= emails
        act_on.cc_email[key] = act_on.cc_email[key] + emails
      end
    end
    new_cc_emails
  end

  def get_lookup_fields_and_additional_users(act_on, target_users)
    handle_lookup_data(act_on, target_users) if lookup_data?(act_on)
    handle_lookup_fields(act_on, target_users) if service_request_lookup?(act_on)
    target_users = get_department_head(act_on, target_users)
    index_of_reporting_manager = target_users.index(Va::Action::REPORTING_MANAGER)
    target_users = get_reporting_manager(act_on, index_of_reporting_manager, target_users) if index_of_reporting_manager
    get_event_performing_agent(act_on, target_users)
    get_requested_for(act_on, target_users)
    get_cc_emails_for_share(act_on, target_users)
    get_owner(act_on, target_users)
    get_impacted_services_owner(act_on, target_users) if target_users.delete(Va::Action::IMPACTED_SERVICES_OWNERS)
    get_assignee_of_tasks(act_on, target_users)
    get_approvers_of_ticket(act_on, target_users)
    target_users
  end

  def fetch_external_emails(act_on, act_hash)
    external_emails = Array(act_hash.dig(:external_emails)).map(&:strip).reject(&:blank?)
    return [] if external_emails.blank?
    emails = substitute_placeholders(act_on, :external_emails, act_hash.deep_symbolize_keys!).gsub(/\s/, '')
    fetch_valid_emails(emails)
  end
end
