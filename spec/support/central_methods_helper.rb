# frozen_string_literal: false
module CentralMethodsHelper
  # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
  def ticket_v2_model_changes(ticket, type = 'create')
    model_changes_hsh = {}
    changes_hash = {
      account_id: [nil, Account.current.id],
      status: [1, ticket.status],
      to_email: [nil, ticket.to_email],
      ticket_type: [nil, ticket.ticket_type],
      subject: [Helpdesk::Ticket::DONT_CARE_VALUE, Helpdesk::Ticket::MODIFIED_FIELD],
      cc_email: [nil, ticket.cc_email],
      requester_id: [nil, ticket.requester_id],
      source: [0, ticket.source],
      flexifield_def_id: [nil, ticket.flexifield.flexifield_def_id],
      flexifield_changes: {
        account_id: [nil, Account.current.id],
        flexifield_def_id: [nil, ticket.flexifield.flexifield_def_id]
      },
      description: [Helpdesk::Ticket::DONT_CARE_VALUE, Helpdesk::Ticket::MODIFIED_FIELD],
      sla_policy_id: [nil, ticket.sla_policy_id],
      due_by: [Helpdesk::Ticket::DONT_CARE_VALUE, ticket.due_by],
      frDueBy: [nil, ticket.frDueBy],
      created_at: [nil, ticket.created_at],
      updated_at: [nil, ticket.updated_at],
      display_id: [nil, ticket.display_id],
      id: [nil, ticket.id],
      priority: [nil, ticket.priority],
      priority_name: [Helpdesk::Ticket::DONT_CARE_VALUE, ticket.priority_name],
      urgency: [nil, ticket.urgency],
      urgency_name:[Helpdesk::Ticket::DONT_CARE_VALUE, ticket.urgency_name],
      impact: [nil, ticket.impact],
      impact_name: [Helpdesk::Ticket::DONT_CARE_VALUE, ticket.impact_name],
      requested_for: {
        id: ticket.requested_for,
        name: ticket.requester.name
      },
      sla_policy_name: ticket.sla_policy.name,
      sla_policy: {
        id: ticket.sla_policy.id,
        name: ticket.sla_policy.name,
        workspace_id: ticket.sla_policy.workspace_id
      },
      sla_workspace_id: ticket.sla_policy.workspace_id,
      status_name: [Helpdesk::Ticket::DONT_CARE_VALUE, ticket.status_name],
      source_name: [Helpdesk::Ticket::DONT_CARE_VALUE, ticket.source_name],
      type_name: [Helpdesk::Ticket::DONT_CARE_VALUE, ticket.ticket_type]
    }
    model_changes_hsh.merge!(model_changes: changes_hash, system_changes: {}, misc_changes: {})
    if type == 'update'
      ticket_prev_changes = ticket.previous_changes.deep_symbolize_keys
      model_changes_hsh[:model_changes].merge!(ticket_prev_changes.except(:updated_at))
      model_changes_hsh[:model_changes].except!(:due_by)
    end
    model_changes_hsh
  end

  def ticket_v2_model_create_changes(ticket)
    model_changes_hsh = {}
    changes_hash = {
      account_id: [nil, Account.current.id],
      status: [1, ticket.status],
      to_email: [nil, ticket.to_email],
      ticket_type: [nil, ticket.ticket_type],
      subject: [nil, ticket.subject],
      cc_email: [nil, ticket.cc_email],
      requester_id: [nil, ticket.requester_id],
      source: [0, ticket.source],
      flexifield_def_id: [nil, ticket.flexifield.flexifield_def_id],
      flexifield_changes: {
        account_id: [nil, Account.current.id],
        flexifield_def_id: [nil, ticket.flexifield.flexifield_def_id]
      },
      description: [Helpdesk::Ticket::DONT_CARE_VALUE, Helpdesk::Ticket::MODIFIED_FIELD],
      sla_policy_id: [nil, ticket.sla_policy_id],
      due_by: [nil, ticket.due_by],
      frDueBy: [nil, ticket.frDueBy],
      created_at: [nil, ticket.created_at],
      updated_at: [nil, ticket.updated_at],
      display_id: [nil, ticket.display_id],
      id: [nil, ticket.id],
      priority: [nil, ticket.priority],
      priority_name: [Enrichment::Constant::NONE, ticket.priority_name],
      urgency: [nil, ticket.urgency],
      urgency_name:[Enrichment::Constant::NONE, ticket.urgency_name],
      impact: [nil, ticket.impact],
      impact_name: [Enrichment::Constant::NONE, ticket.impact_name],
      requested_for: {
        id: ticket.requested_for,
        name: ticket.requester.name,
        old_id: nil,
        old_name: Enrichment::Constant::NONE
      },
      sla_policy_name: ticket.sla_policy.name,
      sla_policy: {
        id: ticket.sla_policy.id,
        name: ticket.sla_policy.name,
        workspace_id: ticket.sla_policy.workspace_id
      },
      sla_workspace_id: ticket.sla_policy.workspace_id,
      status_name: [nil, ticket.status_name],
      source_name: [Enrichment::Constant::NONE, ticket.source_name],
      type_name: [nil, ticket.ticket_type]
    }
    model_changes_hsh.merge!(model_changes: changes_hash, system_changes: {}, misc_changes: {system_user_id: Account.current.system_user_from_cache.id})
    model_changes_hsh
  end

  def ticket_v2_model_properties(ticket)
    {
      id: ticket.id,
      created_at: ticket.created_at,
      updated_at: ticket.updated_at,
      responder_email: ticket.responder_email,
      sla_policy: ticket.sla_policy_hash,
      department_name: ticket.get_department_name,
      responder_name: ticket.responder_name,
      group_name: ticket.group_name,
      parent_ticket_id: ticket.parent_ticket,
      closed_at: ticket.closed_at,
      resolved_at: ticket.resolved_at,
      assigned_at: ticket.assigned_at,
      fcr_violation: ticket.tkt_fcr_violation,
      resolution_status: ticket.resolution_status,
      first_response_status: ticket.first_response_status,
      is_merged_ticket: ticket.is_merged_ticket,
      agent_reassigned_count: ticket.agent_reassigned_count,
      group_reassigned_count: ticket.group_reassigned_count,
      child_tickets_count: ticket.child_tickets_count,
      reopened_count: ticket.reopened_count,
      associated_ci_count: ticket.associated_ci_count,
      task_count: ticket.task_count,
      requester_update_count: ticket.requester_update_count,
      total_cost: ticket.total_cost,
      total_qty_requested: ticket.total_qty_requested,
      avg_response_time_chrs: ticket.avg_response_time_chrs,
      avg_response_time_bhrs: ticket.avg_response_time_bhrs,
      first_resp_time_bhrs: ticket.first_resp_time_bhrs,
      first_response_time: ticket.first_response_time,
      resolution_time_bhrs: ticket.resolution_time_bhrs_cal,
      first_response_group_id: ticket.first_response_group_id,
      first_response_department_id: ticket.first_response_department_id,
      first_response_agent_id: ticket.first_response_agent_id,
      sla_timer_stopped_at: ticket.ticket_states&.sla_timer_stopped_at&.utc,
      ticket_created_by: ticket.ticket_created_by,
      approval_status: ticket.approval_status_value,
      private_note_count: ticket.private_note_count,
      public_note_count: ticket.public_note_count,
      agent_reply_count: ticket.agent_reply_count,
      customer_reply_count: ticket.customer_reply_count,
      description: ticket.description,
      description_html: ticket.description_html,
      description_text_truncated: ticket.description.length > 10000,
      description_html_truncated: ticket.description_html.length > 10000,
      watchers: ticket.get_watchers_info,
      sharers: ticket.get_sharers_info,
      agent_notifiers: ticket.get_agent_notifiers,
      group_agent_ids: ticket.get_iris_group_agent_info,
      tags: ticket.tags_list,
      custom_fields: ticket.custom_field_hash_v2,
      ticket_type: ticket.ticket_type,
      display_id: ticket.display_id,
      human_display_id: ticket.human_display_id,
      to_email: ticket.to_email,
      requester_name: ticket.requester_name,
      status: ticket.status_hash,
      source: ticket.source_hash,
      priority: ticket.priority_hash,
      urgency: ticket.urgency_hash,
      impact: ticket.impact_hash,
      subject: ticket.subject,
      group_id: ticket.group_id,
      department_id: ticket.department_id,
      category: ticket.category,
      sub_category: ticket.sub_category,
      item_category: ticket.item_category,
      requester_id: ticket.requester_id,
      responder_id: ticket.responder_id,
      due_by: ticket.due_by,
      fr_escalated: ticket.fr_escalated,
      deleted: ticket.deleted,
      spam: ticket.spam,
      email_config_id: ticket.email_config_id,
      fwd_emails: ticket.get_cc_emails(:fwd_emails),
      reply_cc_emails: ticket.get_cc_emails(:reply_cc),
      cc_emails: ticket.get_cc_emails(:cc_emails),
      is_escalated: ticket.isescalated,
      fr_due_by: ticket.frDueBy,
      from_email: ticket.from_email,
      ticket_states_agent_responded_at: ticket.ticket_states_agent_responded_at,
      ticket_states_closed_at: ticket.ticket_states_closed_at,
      ticket_states_requester_responded_at: ticket.ticket_states_requester_responded_at,
      ticket_states_resolved_at: ticket.ticket_states_resolved_at,
      ticket_states_status_updated_at: ticket.ticket_states_status_updated_at,
      itil_ticket_hierarchy: ticket.itil_ticket_hierarchy,
      itil_ticket_change_cause_id: ticket.itil_ticket_change_cause_id,
      itil_ticket_change_id: ticket.itil_ticket_change_id,
      itil_ticket_problem_id: ticket.itil_ticket_problem_id,
      itil_ticket_project_id: ticket.itil_ticket_project_id,
      st_survey_rating: ticket.st_survey_rating,
      status_stop_sla_timer: ticket.status_stop_sla_timer,
      status_deleted: ticket.status_deleted,
      approval_status_id: ticket.approval_status_id,
      requested_for_id: ticket.requested_for_id,
      custom_multi_select_dropdowns: [],
      custom_multi_select_dropdown_tags: [],
      association_type: ticket.formatted_hierarchy.to_s,
      ticket_association_fields: ticket.ticket_association_fields,
      workspace_id: ticket.workspace_id,
      ticket_type_id: ticket.ticket_type_id,
      custom_dropdown_tags: ticket.custom_dropdown_tags,
      custom_dropdown_values: ticket.custom_dropdown_values,
      custom_paragraphs: ticket.custom_paragraphs,
      custom_boolean_tags: ticket.custom_boolean_tags,
      ff_single_line_tf: ticket.ff_single_line_tf,
      watcher_ids: ticket.watcher_ids,
      approval_status_name: ticket.approval_status_name,
      custom_multi_select_dropdown_fieldids: ticket.multi_select_hash[:filled_field_ids],
      lookup_field_values_hash: ticket.lookup_field_values_hash,
      responder_group_ids: ticket.ticket_responders.pluck(:object_id),
      sharer_ids: ticket.sharer_subscriptions.map(&:user_id),
      show_ml_tfs: ticket.ml_tfs_attributes.present? && ticket.ml_tfs_attributes[:show_predicted]
    }
  end

  def common_properties_v2(obj = 'ticket', type = 'create', options = {})
    {
      service: 'freshservice',
      account_id: "#{Account.current.id}",
      freshid_account_id: Account.current.freshid_account_id.to_s,
      pod: 'poduseast1',
      region: 'us-east-1',
      payload_type: "#{obj}_#{type}",
      payload_version: '1.0.0'
    }.merge!(options)
  end

  def ticket_v1_base_payload(ticket, type = :ticket, options = {}, actor_name)
    v1_base_payload = {
      service: :freshservice,
      account_id: Account.current.id.to_s,
      payload: {
        object: {
          type: type,
            properties: {
              id: ticket.id,
              display_id: ticket.display_id,
              requester_id: ticket.requester_id,
              responder_id: ticket.responder_id,
              department_id: ticket.department_id,
              group_id: ticket.group_id,
              subject: ticket.subject,
              agent_notifiers: [],
              watchers: [],
              sharers: [],
              group_agent_ids: [],
              requester_name: ticket.requester_name,
              human_display_id: ticket.human_display_id,
              created_at: ticket.created_at,
              updated_at: ticket.updated_at,
              actor: {
                name: actor_name
              }
            }
          }
      }
    }
    v1_base_payload[:payload].merge!(options)
    v1_base_payload.merge!({ payload_type: "#{type}_#{options[:action]}" })
  end

  def ticket_v1_model_properties(ticket)
    {
      account_id: Account.current.id,
      account_full_domain: Account.current.full_domain,
      model_properties: {
        version: '2.0',
        service: :freshservice,
        display_id: ticket.display_id,
        human_display_id: ticket.human_display_id,
        requester_id: ticket.requester_id,
        responder_id: ticket.responder_id,
        department_id: ticket.department_id,
        group_id: ticket.group_id,
        subject: ticket.subject,
        status: ticket.status,
        source: ticket.source,
        urgency: ticket.urgency,
        impact: ticket.impact,
        category: ticket.category,
        responder_email: ticket.responder_email,
        group_agent_ids: ticket.get_iris_group_agent_info,
        watchers: ticket.get_watchers_info,
        sharers: ticket.get_sharers_info,
        agent_notifiers: ticket.get_agent_notifiers,
        created_at: ticket.created_at,
        updated_at: ticket.updated_at,
        description_text: ticket.safe_send(:process_description, false),
        description_text_truncated: ticket.safe_send(:process_description, false, true),
        description_html: ticket.safe_send(:process_description, true),
        description_html_truncated: ticket.safe_send(:process_description, true, true),
        due_by: ticket.due_by,
        fr_due_by: ticket.frDueBy,
        fr_escalated: ticket.fr_escalated,
        is_escalated: ticket.isescalated,
        fwd_emails: ticket.get_cc_emails(:fwd_emails),
        reply_cc_emails: ticket.get_cc_emails(:reply_cc),
        cc_emails: ticket.get_cc_emails(:cc_emails),
        to_email: ticket.to_email,
        email_config_id: ticket.email_config_id,
        group_name: ticket.group_name,
        responder_name: ticket.responder_name,
        department_name: ticket.get_department_name,
        status_name: ticket.status_name,
        priority: ticket.priority,
        priority_name: ticket.priority_name,
        type_name: ticket.ticket_type,
        tags: ticket.safe_send(:collect_tags),
        spam: ticket.spam,
        source_name: ticket.source_name,
        urgency_name: ticket.urgency_name,
        impact_name: ticket.impact_name,
        sub_category: ticket.sub_category,
        item_category: ticket.item_category,
        requester: {
          id: ticket.requester.id,
          name: ticket.requester.name,
          email: ticket.requester.email,
          phone: ticket.requester.phone,
          mobile: ticket.requester.mobile,
          language: ticket.requester.language,
          created_at: ticket.requester.created_at
        },
        attachments: [],
        associated_problem: [],
        associated_change: [],
        associated_assets: [],
        custom_fields: ticket.safe_send(:associated_custom_fields)
      }
    }
  end

  def ticket_v1_model_changes(ticket, type = 'create')
    model_changes_hsh = {
      subject: [Helpdesk::Ticket::DONT_CARE_VALUE, Helpdesk::Ticket::MODIFIED_FIELD],
      source_name: [Helpdesk::Ticket::DONT_CARE_VALUE, ticket.source_name],
      source: [0, ticket.source],
      status_name: [Helpdesk::Ticket::DONT_CARE_VALUE, ticket.status_name],
      status: [1, ticket.status],
      type_name: [Helpdesk::Ticket::DONT_CARE_VALUE, ticket.ticket_type],
      description: [Helpdesk::Ticket::DONT_CARE_VALUE, Helpdesk::Ticket::MODIFIED_FIELD],
      sla_policy: {
        id: ticket.sla_policy.id,
        name: ticket.sla_policy.name
      },
      due_by: [Helpdesk::Ticket::DONT_CARE_VALUE, ticket.due_by],
      priority_name: [Helpdesk::Ticket::DONT_CARE_VALUE, ticket.priority_name],
      priority: [nil, ticket.priority],
      urgency_name:[Helpdesk::Ticket::DONT_CARE_VALUE, ticket.urgency_name],
      urgency: [nil, ticket.urgency],
      impact_name: [Helpdesk::Ticket::DONT_CARE_VALUE, ticket.impact_name],
      impact: [nil, ticket.impact],
      requested_for: {
        id: ticket.requested_for,
        name: ticket.requester.name
      }
    }
    if type == 'update'
      ticket_prev_changes = ticket.previous_changes.deep_symbolize_keys
      model_changes_hsh.merge!(ticket_prev_changes.except(:updated_at))
      model_changes_hsh.except!(:due_by)
    end
    model_changes_hsh
  end

  def change_v2_model_properties(change)
    {
      id: change.id,
      created_at: change.created_at,
      updated_at: change.updated_at,
      requester_id: change.requester_id,
      owner_id: change.owner_id,
      group_id: change.group_id,
      release_id: change.release_id,
      department_id: change.department_id,
      project_id: change.project_id,
      display_id: change.display_id,
      human_display_id: change.human_display_id,
      subject: change.subject,
      deleted: change.deleted,
      category: change.category,
      sub_category: change.sub_category,
      item_category: change.item_category,
      planned_start_date: change.planned_start_date,
      planned_end_date: change.planned_end_date,
      import_id: change.import_id,
      requester_name: change.requester_name,
      status: {
        id: change.status,
        name: change.status_name
      },
      priority: {
        id: change.priority,
        name: change.priority_name
      },
      impact: {
        id: change.impact,
        name: change.impact_name
      },
      risk: {
        id: change.risk,
        name: change.risk_type
      },
      change_type: {
        id: change.change_type,
        name: change.change_type_name
      },
      approval_status: {
        id: change.approval_status,
        name: change.approval_status_name
      },
      associated_problem_count: 0,
      associated_incident_count: 0,
      associated_change_caused_count: 0,
      associated_ci_count: 0,
      closed_at: change.closed_at,
      planning_at: change.planning_at,
      assigned_at: change.assigned_at,
      approval_at: change.approval_at,
      pending_release_at: change.pending_release_at,
      pending_review_at: change.pending_review_at,
      resolution_time_by_bhrs: nil,
      description: change.description,
      description_html: change.description_html,
      custom_fields: change.custom_field_hash_v2.select { |f| f[:column] != nil }.uniq { |f| f[:name] }, # removed duplicate fields and unwanted columns from payload due to test cache
      change_reason: {},
      change_impact: {},
      change_plan: {},
      backout_plan: {},
      change_review: {},
      requester_details: change.requester_details,
      change_window_id: change.change_window_id,
      custom_multi_select_dropdown_tags: change.multi_select_hash[:ids],
      custom_multi_select_dropdowns: change.multi_select_hash[:values],
      custom_multi_select_dropdown_with_tags:change.multi_select_hash[:ids],
      custom_multi_select_and_lookup_dropdowns: change.multi_select_hash[:values],
      workspace_id: change.workspace_id,
      watcher_ids: change.watcher_ids,
      is_escalated: change.is_escalated,
      custom_lookup_tags: change.ms_and_lookup_hash[:lookup_ids],
      custom_lookup_values: change.ms_and_lookup_hash[:lookup_values],
      custom_global_dropdowns_tags: change.custom_global_dropdowns_tags,
      custom_global_dropdowns_values: change.custom_global_dropdowns_values,
      custom_global_paragraphs: change.custom_global_paragraphs,
      custom_global_boolean_tags: change.custom_global_boolean_tags,
      custom_planning_fields: change.custom_planning_field_hash,
      custom_multi_select_dropdowns_field_ids: change.multi_select_hash[:filled_field_ids],
      lookup_field_values_hash: change.lookup_field_values_hash,
      tasks_dependency_type: change.tasks_dependency_type || Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency],
      change_association_fields: change.change_association_fields,
      planned: change.planned,
      trashed: change.trashed
    }
  end

  def change_v2_model_changes(change, type = 'create')
    model_changes_hsh = {}
    changes_hash = {
      requester_id: [nil, change.requester_id],
      subject: [nil, change.subject],
      change_type: [nil, change.change_type],
      status: [nil, change.status],
      priority: [nil, change.priority],
      impact: [nil, change.impact],
      risk: [nil, change.risk],
      state_traversal:[nil, change.state_traversal],
      display_id: [nil, change.display_id],
      state_flow_id: [nil, change.state_flow_id],
      requester_name:[Itil::Change::DONT_CARE_VALUE, change.requester_name],
      risk_name: [Itil::Change::DONT_CARE_VALUE, change.risk_type],
      priority_name: [Itil::Change::DONT_CARE_VALUE, change.priority_name],
      impact_name: [Itil::Change::DONT_CARE_VALUE, change.impact_name],
      change_type_name:[Itil::Change::DONT_CARE_VALUE, change.change_type_name],
      status_name: [Itil::Change::DONT_CARE_VALUE, change.status_name],
      custom_fields: []
    }
    model_changes_hsh.merge!(model_changes: changes_hash, system_changes: [], misc_changes: {})
    if type == 'update'
      prev_changes = change.previous_changes.deep_symbolize_keys
      model_changes_hsh[:model_changes].merge!(prev_changes.except(:updated_at))
      model_changes_hsh[:model_changes].merge!(description: [Itil::Change::DONT_CARE_VALUE, Itil::Change::MODIFIED_FIELD])
    end
    model_changes_hsh
  end

  def survey_create_model_properties(survey)
    {
      id: survey.id,
      created_at: survey.created_at,
      updated_at: survey.updated_at,
      name: survey.name,
      active: survey.active,
      feedback_options: survey.feedback_options
    }

  end

  def survey_create_model_changes(survey)
    {
      config: [nil, survey.config],
      account_id: [nil, Account.current.id],
      send_while: [nil, survey.send_while],
      user_id: [nil, survey.user_id],
      active: [nil, survey.active],
      link_text: [nil, survey.link_text],
      created_at: [nil, survey.created_at],
      updated_at: [nil, survey.updated_at],
      id: [nil, survey.id]
    }
  end

  def survey_question_model_properties(question)
    {
      id: question.id,
      position: question.position,
      deleted: question.deleted,
      question: question.question,
      created_at: question.created_at,
      updated_at: question.updated_at,
      survey_id: question.survey_id,
      question_type: SurveyConstants::QUESTION_TYPE[question.question_type]
    }
  end

  def survey_question_model_changes(question)
    {
      id: [nil, question.id],
      account_id: [nil, Account.current.id],
      survey_id: [nil, question.survey_id],
      question: [nil, question.question],
      question_type: [nil, question.question_type],
      position: [nil, question.position],
      question_properties: [nil, question.question_properties],
      created_at: [nil, question.created_at],
      updated_at: [nil, question.updated_at]
    }
  end

  def survey_question_choice_model_changes(choice)
    {
      id: [nil, choice.id],
      account_id: [nil, Account.current.id],
      survey_question_id: [nil, choice.survey_question_id],
      option: [nil, choice.option],
      position: [nil, choice.position],
      emoticon: [nil, choice.emoticon],
      rating: [nil, choice.rating],
      created_at: [nil, choice.created_at],
      updated_at: [nil, choice.updated_at]
    }
  end

  def survey_question_choice_model_properties(choice)
    {
      id: choice.id,
      option: choice.option,
      position: choice.position,
      deleted: choice.deleted,
      emoticon: choice.emoticon,
      rating: choice.rating,
      created_at: choice.created_at,
      updated_at: choice.updated_at,
      survey_question_id: choice.survey_question_id
    }
  end

  def survey_result_model_changes(sresult)
    {
      customer_feedback: 1,
      account_id: [nil, Account.current.id],
      survey_id: [nil, sresult.survey_id],
      surveyable_id: [nil, sresult.surveyable_id],
      surveyable_type: [nil, sresult.surveyable_type],
      customer_id: [nil, sresult.customer_id],
      agent_id: [nil, sresult.agent_id],
      rating: [nil, sresult.rating],
      created_at: [nil, sresult.created_at],
      updated_at: [nil, sresult.updated_at],
      id: [nil, sresult.id]
    }
  end

  def survey_result_model_properties(sresult)
    {
      id: sresult.id,
      created_at: sresult.created_at,
      updated_at: sresult.updated_at,
      survey_id: sresult.survey_id,
      rating: sresult.rating,
      remark_note_id: nil,
      question_data: []
    }
  end
end
