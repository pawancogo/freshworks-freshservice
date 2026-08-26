module Search::UserSearch

  def department_user_query_privilege?
    requester_field = current_account.ticket_fields_from_cache.detect { |field| field.field_type.eql?("default_requester".freeze) }
    requester_field.company_cc_in_portal?
  end

  # Validates CC Emails are from requester's Department
  # rubocop:disable CyclomaticComplexity, PerceivedComplexity
  def validate_cc_emails(cc_email_list, ticket)
    return true if cc_email_list.blank? || current_user&.agent?
    error_msg = I18n.t('validation.field_invalid') && return if current_user.nil?

    Sharding.run_on_replica do
      requester_field = current_account.ticket_fields_from_cache.detect { |field| field.field_type.eql?("default_requester".freeze) }
      return true if requester_field&.all_cc_in_portal?

      department_ids = current_user.department_ids
      error_msg = I18n.t('validation.field_invalid') && return if !requester_field&.company_cc_in_portal? || department_ids.blank?

      department_users = current_account.users.joins(:department_users).where('users.email in (?) AND itil_department_users.department_id in (?)', cc_email_list, department_ids).limit(cc_email_list.length).pluck(:email)
      return true if department_users.length == cc_email_list.length
      error_msg = I18n.t(current_account.msp_enabled? ? 'validation.cc_emails_invalid_msp' : 'validation.cc_emails_invalid')
      return false
    end
  ensure
    ticket.errors.add(:cc_email, error_msg) if error_msg
  end
  # rubocop:enable CyclomaticComplexity, PerceivedComplexity

  def search_users_from_es_v2(query, validate_msp_plugin = false)
    department_search = validate_msp_plugin ? (User.current.customer? && current_account.msp_enabled?) : department_user_query_privilege?
    return [] if department_search && User.current.departments.blank?
    Search::UsersFromEsV2.new(additional_query_params: requester_additional_params, search_term: query, department: department_search).call
  end

  def search_users_for_sharing
    department_search = (User.current.customer? && current_account.msp_enabled?) || current_account.ticket_sharing_department_search?
    return [] if department_search && User.current.departments.blank?

    query_params, search_context, additional_params = freshquery_params_for_ticket_sharing
    Search::UsersFromEsV2.new(additional_query_params: additional_params, search_term: params[:query], department: department_search, freshquery_params: query_params, search_context: search_context).call
  end

  def freshquery_params_for_ticket_sharing
    query = 'deleted:false'
    workspace_restricted = params[:workspace_id].present? && current_account.workspaces.find_by(display_id: params[:workspace_id])&.restricted?
    group_restricted = params[:group_id].present? && current_account.groups.find_by(id: params[:group_id])&.restricted?

    return [query, :requester_autocomplete, requester_additional_params] if current_account.account_additional_settings.additional_settings[:ticket_sharing_restricted_group_or_workspace] || !(workspace_restricted || group_restricted)
    [query, :agent_autocomplete, agent_additional_params(workspace_restricted, group_restricted)]
  end

  def requester_additional_params
    params[:belongs_to_workspace_ids].present? ? { belongs_to_workspace_ids: params[:belongs_to_workspace_ids] } : {}
  end

  def agent_additional_params(workspace_restricted, group_restricted)
    {}.tap do |additional_params|
      additional_params[:workspace_id] = params[:workspace_id] if workspace_restricted
      additional_params[:group_id] = params[:group_id] if group_restricted
    end
  end
end
