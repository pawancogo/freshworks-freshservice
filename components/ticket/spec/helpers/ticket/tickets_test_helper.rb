# frozen_string_literal: true
require(Rails.root.join('components/ticket/spec/helpers/ticket/ticket_fields_test_helper.rb'))
require(Rails.root.join('spec/support/ticket_fields_spec_helper.rb'))
['ticket_helper.rb', 'group_helper.rb', 'note_helper.rb', 'email_configs_helper.rb', 'conversations_test_helper.rb'].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module Ticket::TicketsTestHelper
  include GroupHelper
  include ConversationsTestHelper
  include Ticket::TicketFieldsTestHelper
  include EmailConfigsHelper
  include TicketHelper
  include NoteHelper
  include BusinessRules::Constants
  include Ticket::TicketFieldsSpecHelper
  # Patterns
  def deleted_ticket_pattern(expected_output = {}, ticket)
    ticket_show_pattern(expected_output, ticket)#.merge(deleted: (expected_output[:deleted] || ticket.deleted).to_s.to_bool)
  end

  def index_ticket_pattern(ticket)
    ticket_pattern(ticket).except(:attachments, :conversations, :tags)
  end

  def index_ticket_pattern_with_associations(ticket, requester = true, ticket_states = true)
    ticket_pattern_with_association(
      ticket, false, false, requester
    ).except(:created_attachments, :conversations, :tags)
  end

  def index_deleted_ticket_pattern(ticket)
    #index_ticket_pattern(ticket).merge(deleted: ticket.deleted.to_s.to_bool)
    ticket_index_pattern(ticket) #.merge(deleted: ticket.deleted.to_s.to_bool)
  end

  def ticket_pattern_with_notes(ticket, limit = false)
    notes_pattern = []
    ticket.notes.visible.exclude_source('meta').order(:created_at).each do |n|
      notes_pattern << index_note_pattern(n)
    end
    notes_pattern = notes_pattern.take(limit) if limit
    pattern = ticket_show_pattern(ticket,"").merge(conversations: notes_pattern.ordered!)
    " { ticket: #{pattern} } "
  end

  def ticket_pattern_with_association(ticket, limit = false, notes = true, requester = true, stats = true)
    result_pattern = ticket_pattern(ticket)
    if notes
      notes_pattern = []
      ticket.notes.visible.exclude_source('meta').order(:created_at).each do |n|
        notes_pattern << index_note_pattern(n)
      end
      notes_pattern = notes_pattern.take(10) if limit
      result_pattern.merge!(conversations: notes_pattern.ordered!)
    end
    if requester
      ticket.requester ? result_pattern.merge!(requester: requester_pattern(ticket.requester)) : result_pattern.merge!(requester: {})
    end
    if stats
      ticket.ticket_states ? result_pattern.merge!(stats: ticket_states_pattern(ticket.ticket_states)) : result_pattern.merge!(stats: {})
    end
    result_pattern
  end

  def requester_pattern(requester)
    {
      id: requester.id,
      name: requester.name,
      email: requester.email,
      mobile: requester.mobile,
      phone: requester.phone
    }
  end

  def requester_info_pattern(requester)
    {
      id: requester.id,
      first_name: requester.first_name,
      last_name: requester.last_name,
      name: requester.name,
      email: requester.email,
      forgotten: requester.forgot?,
      job_title: requester.job_title,
      phone: requester.phone,
      deleted: requester.deleted,
      reporting_manager_id: requester.reporting_manager_id,
      avatar_url: requester.avatar_url,
      location_id: requester.location_id,
      vip_user: requester.vip_user,
      is_system: requester.user_role,
      location: {
        id: requester.location.id,
        name: requester.location.name,
        location_path: requester.location.get_path
      }
    }
  end

  def private_ticket_states_pattern(ticket_states)
    {
      ticket_id: ticket_states.ticket_id,
      closed_at: ticket_states.closed_at.try(:utc).try(:iso8601),
      first_assigned_at: ticket_states.first_assigned_at.try(:utc).try(:iso8601),
      assigned_at: ticket_states.assigned_at.try(:utc).try(:iso8601),
      first_responded_at: ticket_states.first_response_time.try(:utc).try(:iso8601),
      agent_responded_at: ticket_states.agent_responded_at.try(:utc).try(:iso8601),
      status_updated_at: ticket_states.status_updated_at.try(:utc).try(:iso8601).to_time,
      first_resp_time_in_secs: ticket_states.first_resp_time_by_bhrs,
      resolution_time_in_secs: ticket_states.resolution_time_by_bhrs,
      requester_responded_at: ticket_states.requester_responded_at.try(:utc).try(:iso8601),
      created_at: ticket_states.created_at.try(:utc).try(:iso8601).to_time,
      updated_at: ticket_states.updated_at.try(:utc).try(:iso8601).to_time,
      resolved_at: ticket_states.resolved_at.try(:utc).try(:iso8601)
    }
  end

  def ticket_states_pattern(ticket_states)
    {
      ticket_id: ticket_states.ticket_id,
      opened_at: ticket_states.opened_at,
      pending_since: ticket_states.pending_since.try(:utc).try(:iso8601),
      resolved_at: ticket_states.resolved_at.try(:utc).try(:iso8601),
      closed_at: ticket_states.closed_at.try(:utc).try(:iso8601),
      first_assigned_at: ticket_states.first_assigned_at.try(:utc).try(:iso8601),
      assigned_at: ticket_states.assigned_at.try(:utc).try(:iso8601),
      first_responded_at: ticket_states.first_response_time.try(:utc).try(:iso8601),
      agent_responded_at: ticket_states.agent_responded_at.try(:utc).try(:iso8601),
      created_at: ticket_states.created_at.try(:utc).try(:iso8601),
      updated_at: ticket_states.updated_at.try(:utc).try(:iso8601),
      group_escalated: ticket_states.group_escalated,
      inbound_count: ticket_states.inbound_count,
      status_updated_at: ticket_states.status_updated_at,
      outbound_count: ticket_states.outbound_count,
      first_resp_time_by_bhrs: ticket_states.first_resp_time_by_bhrs,
      resolution_time_by_bhrs: ticket_states.resolution_time_by_bhrs,
      requester_responded_at: ticket_states.requester_responded_at.try(:utc).try(:iso8601)
    }
  end

  def ticket_change_pattern(ticket_change)
    {
        display_id: ticket_change.display_id,
        requester_id: ticket_change.requester_id,
        owner_id: ticket_change.owner_id,
        group_id: ticket_change.group_id,
        release_id: ticket_change.release_id,
        priority: ticket_change.priority,
        impact: ticket_change.impact,
        status: ticket_change.status,
        risk: ticket_change.risk,
        change_type: ticket_change.change_type,
        approval_status: ticket_change.approval_status,
        deleted: ticket_change.deleted,
        subject: ticket_change.subject,
        created_at: ticket_change.created_at.try(:utc),
        updated_at: ticket_change.updated_at.try(:utc),
        cc_email: ticket_change.cc_email,
        planned_start_date: ticket_change.planned_start_date.try(:utc),
        planned_end_date: ticket_change.planned_end_date.try(:utc),
        department_id: ticket_change.department_id,
        email_config_id: ticket_change.email_config_id,
        category: ticket_change.category,
        sub_category: ticket_change.sub_category,
        item_category: ticket_change.item_category
    }
  end

  def ticket_assets_pattern(ticket_assets)
        ticket_assets.each_with_object([]) do |ticket_asset, result_arr|
          ticket_hash = {
            name: ticket_asset.name,
            description: ticket_asset.description,
            ci_type_id: ticket_asset.ci_type_id,
            impact: ticket_asset.impact,
            created: ticket_asset.created_at.try(:utc),
            updated: ticket_asset.updated_at.try(:utc),
            user_id: ticket_asset.user_id,
            department_id: ticket_asset.department_id,
            assigned_on: ticket_asset.assigned_on.try(:utc),
            agent_id: ticket_asset.agent_id,
            author_id: ticket_asset.author_id,
            author_type: ticket_asset.author_type,
            deleted: ticket_asset.deleted,
            display_id: ticket_asset.display_id,
            salvage: ticket_asset.salvage
        }
          result_arr << ticket_hash
       end
  end

  def ticket_problem_pattern(ticket_problem)
    {
          subject: ticket_problem.subject, 
          priority: ticket_problem.priority,
          status: ticket_problem.status,
          impact: ticket_problem.impact,
          due_by: ticket_problem.due_by.try(:utc),
          display_id: ticket_problem.display_id,
          requester_id: ticket_problem.requester_id,
          owner_id: ticket_problem.owner_id,
          group_id: ticket_problem.group_id,
          change_id: ticket_problem.changes_attribute_for_getter,
          deleted: ticket_problem.deleted,
          known_error: ticket_problem.known_error,
          created_at: ticket_problem.created_at.try(:utc),
          updated_at: ticket_problem.updated_at.try(:utc),
          department_id: ticket_problem.department_id,
          email_config_id: ticket_problem.email_config_id,
          category: ticket_problem.category,
          sub_category: ticket_problem.sub_category,
          item_category: ticket_problem.item_category      
    }
  end
      

  # def custom_fields_ticket_hash(ticket)
  #   custom_fields_hash = {}
  #   ticket.custom_field_via_mapping.each { |k, v| custom_fields_hash[@name_mapping[k]] = utc_format(v) }
  #   custom_fields_hash
  # end

  def ticket_index_pattern(expected_output = {}, ignore_extra_keys = true, tickets)
    pattern = "["
    tickets.map do |ticket|  
                    custom_fields_hash = {}
                    ticket.custom_field_via_cache.each { |k, v| custom_fields_hash[::Ticket::ApiTicketHelper.display_name(k)] = v.respond_to?(:utc) ? v.utc : ( (v.class == BigDecimal) ? v.to_s('F') : v ) }
                    description_html = format_ticket_html(ticket, expected_output[:description]) if expected_output[:description]
                    description_text = ActionView::Base.full_sanitizer.sanitize(expected_output[:description]) if expected_output[:description]

                    fwd_emails = expected_output[:fwd_emails] || ticket.cc_email[:fwd_emails]
                    reply_cc_emails =  expected_output[:reply_cc_emails] || ticket.cc_email[:reply_cc]
                    fr_escalated  =  (expected_output[:fr_escalated] || ticket.fr_escalated).to_s.to_bool
                    spam  =  (expected_output[:spam] || ticket.spam).to_s.to_bool
                    email_config_id =  expected_output[:email_config_id] || ticket.email_config_id
                    group_id =  expected_output[:group_id] || ticket.group_id
                    priority =  expected_output[:priority] || ticket.priority
                    requester_id =  expected_output[:requester_id] || ticket.requester_id
                    responder_id =  expected_output[:responder_id] || ticket.responder_id
                    source = expected_output[:source] || ticket.source
                    status = expected_output[:status] || ticket.status
                    subject =  expected_output[:subject] || ticket.subject
                    to_emails = expected_output[:to_emails] || ticket.to_emails
                    department_id = expected_output[:department_id] || ticket.department_id
                    id = expected_output[:display_id] || ticket.display_id#     type: item.ticket_type,
                    due_by = expected_output[:due_by].try(:to_time).try(:utc).try(:iso8601) || ticket.due_by.try(:utc).try(:iso8601)
                    fr_due_by = expected_output[:fr_due_by].try(:to_time).try(:utc).try(:iso8601) || ticket.frDueBy.try(:utc).try(:iso8601)
                    is_escalated =  (expected_output[:is_escalated] || ticket.isescalated).to_s.to_bool
                    description =  description_html || ticket.description_html
                    description_text = description_text || ticket.description
                    category = expected_output[:category] || ticket.category
                    sub_category = expected_output[:sub_category] || ticket.sub_category
                    item_category = expected_output[:item_category] || ticket.item_category
                    custom_fields = custom_fields_hash #|| expected_custom_field, #ticket_custom_field,
                    created_at = ticket.created_at.try(:to_time).try(:utc).try(:iso8601)#%r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
                    updated_at = ticket.updated_at.try(:to_time).try(:utc).try(:iso8601) #%r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
                    deleted = ticket.deleted
      pattern << "{ fwd_emails: #{fwd_emails},  reply_cc_emails: #{reply_cc_emails}, fr_escalated: #{fr_escalated}, spam: #{spam}, email_config_id: #{email_config_id}, 
        group_id: #{group_id}, priority: #{priority}, requester_id: #{requester_id}, responder_id: #{responder_id}, source: #{source}, subject:#{subject}, to_emails: #{to_emails},
        department_id: #{department_id}, id: #{id}, due_by: #{due_by}, fr_due_by: #{fr_due_by}, is_escalated: #{is_escalated}, description: #{description}, 
        description_text: #{description_text}, category: #{category}, sub_category: #{sub_category}, item_category: #{item_category}, custom_fields: #{custom_fields}, 
        created_at: #{created_at}, updated_at: #{updated_at}, deleted:#{deleted} }" 
    end
    "{ tickets: #{pattern} ]}"
  end

  def ticket_pattern(expected_output = {}, ignore_extra_keys = true, ticket)
    custom_fields_hash = {}
    #expected_custom_field = (expected_output[:custom_fields] && ignore_extra_keys) ? expected_output[:custom_fields].ignore_extra_keys! : expected_output[:custom_fields]
    # custom_field = ticket.custom_field.map { |k, v| [::Ticket::ApiTicketHelper.display_name(k), v.respond_to?(:utc) ? v.utc.iso8601 : v] }.to_h
    #ticket_custom_field = (custom_field && ignore_extra_keys) ? custom_field.as_json.ignore_extra_keys! : custom_field.as_json
    ticket.custom_field_via_cache.each { |k, v| custom_fields_hash[::Ticket::ApiTicketHelper.display_name(k)] = v.respond_to?(:utc) ? v.utc : ( (v.class == BigDecimal) ? v.to_s('F') : v ) }
    description_html = format_ticket_html(ticket, expected_output[:description]) if expected_output[:description]
    description_text = ActionView::Base.full_sanitizer.sanitize(expected_output[:description]) if expected_output[:description]
    puts response.body
    if request[:action]=="update" || request[:action]=="create"
      # Also update cached Active record ticket object after create/update
      ticket.reload
      ticket.ticket_body.reload if ticket.id
      ticket.schema_less_ticket.reload if ticket.id
    end
    {
      ticket: {
                cc_emails: expected_output[:cc_emails] || ticket.cc_email[:cc_emails],
                fwd_emails: expected_output[:fwd_emails] || ticket.cc_email[:fwd_emails],
                reply_cc_emails:  expected_output[:reply_cc_emails] || ticket.cc_email[:reply_cc],
                description:  expected_output[:description_html] || description_html || ticket.description_html,
                description_text: description_text || ticket.description,
                id: expected_output[:display_id] || ticket.display_id,
                fr_escalated:  (expected_output[:fr_escalated] || ticket.fr_escalated).to_s.to_bool,
                is_escalated:  (expected_output[:is_escalated] || ticket.isescalated).to_s.to_bool,
                spam:  (expected_output[:spam] || ticket.spam).to_s.to_bool,
                email_config_id:  expected_output[:email_config_id] || ticket.email_config_id,
                group_id:  expected_output[:group_id] || ticket.group_id,
                priority:  expected_output[:priority] || ticket.priority,
                requester_id:  expected_output[:requester_id] || ticket.requester_id,
                responder_id:  expected_output[:responder_id] || ticket.responder_id,
                requested_for_id: expected_output[:requested_for] || ticket.requested_for,
                source: expected_output[:source] || ticket.source,
                status: expected_output[:status] || ticket.status,
                subject:  expected_output[:subject] || ticket.subject,
                department_id: expected_output[:department_id] || ticket.department_id,
                type:  expected_output[:ticket_type] || ticket.ticket_type,
                to_emails: expected_output[:to_emails] || ticket.to_emails,
                attachments: Array,
                tags:  expected_output[:tags] || ticket.tag_names,
                custom_fields: custom_fields_hash, #|| expected_custom_field, #ticket_custom_field,
                created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
                updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
                due_by: expected_output[:due_by].try(:to_time).try(:utc).try(:iso8601) || ticket.due_by.try(:utc).try(:iso8601),
                fr_due_by: expected_output[:fr_due_by].try(:to_time).try(:utc).try(:iso8601) || ticket.frDueBy.try(:utc).try(:iso8601),
                category: expected_output[:category] || ticket.category,
                sub_category: expected_output[:sub_category] || ticket.sub_category,
                item_category: expected_output[:item_category] || ticket.item_category
              }
    }
  end

  # rubocop:disable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity
  def private_ticket_show_pattern(expected_output = {}, ticket, include)
    include_list = include.split(",")
    custom_fields_hash = {}
    ticket.custom_field_via_cache.each { |k, v| custom_fields_hash[::Ticket::ApiTicketHelper.display_name(k)] = v.respond_to?(:utc) ? v.utc : (v.class == BigDecimal) ? v.to_s('F') : v  }
    response_hash = {
      subject: ticket.subject,
      group_id: ticket.group_id,
      group_name: ticket.group&.name,
      department_id: expected_output[:department_id] || ticket.department_id,
      category: ticket.category,
      sub_category: ticket.sub_category,
      item_category: expected_output[:item_category] || ticket.item_category,
      requester_id: expected_output[:requester_id] || ticket.requester_id,
      responder_id: expected_output[:responder_id] || ticket.responder_id,
      responder_name: ticket.responder&.name,
      total_time_spent: ticket.time_tracked_hours,
      timer_running: ticket.timer_running,
      is_editable: ticket.edit_privilege,
      due_by: expected_output[:due_by].try(:to_time).try(:utc).try(:iso8601) || ticket.due_by.try(:utc).try(:iso8601).to_time,
      fr_due_by: expected_output[:fr_due_by].try(:to_time).try(:utc).try(:iso8601) || ticket.frDueBy.try(:utc).try(:iso8601).to_time,
      fr_escalated: ticket.fr_escalated.to_s.to_bool,
      deleted: ticket.deleted,
      spam: ticket.spam.to_s.to_bool,
      email_config_id: ticket.email_config_id,
      fwd_emails: ticket.cc_email[:fwd_emails],
      reply_cc_emails: ticket.cc_email[:reply_cc],
      ticket_cc_emails: ticket.ticket_cc,
      cc_emails: ticket.cc_email[:cc_emails],
      is_escalated: ticket.isescalated.to_s.to_bool,
      id: ticket.display_id,
      display_id: ticket.display_id,
      stats: ticket.status,
      human_display_id: ticket.human_display_id,
      type: ticket.ticket_type,
      to_emails: ticket.to_email,
      created_at: ticket.created_at.try(:utc).try(:iso8601).to_time,
      updated_at: ticket.updated_at.try(:utc).try(:iso8601).to_time,
      sla_policy_id: ticket.schema_less_ticket.try(:long_tc01),
      description: ticket.description_html,
      description_text: ticket.description,
      custom_fields: custom_fields_hash,
      department_name: ticket.department_name,
      hierarchy: ticket.hierarchy,
      approval_status_name: nil,
      approval_status_id: expected_output[:approval_status_id],
      is_loaner_service_request: ticket.loaner_service_request?,
      attachments: ticket.attachments.map do |a|
        {
          content_type: a.content_content_type,
          size: a.content_file_size,
          name: a.content_file_name,
          attachment_url: a.attachment_url_for_api,
          created_at: a.created_at.try(:iso8601),
          updated_at: a.updated_at.try(:iso8601)
        }
      end,
      cloud_files: ticket.cloud_files.map do |a|
        {
          application_id: a.application_id,
          attachment_url: a.attachment_url,
          name: a.name,
          provider: a.provider,
          created_at: a.created_at.try(:iso8601),
          updated_at: a.updated_at.try(:iso8601)
        }
      end,
      status: ticket.status,
      priority: ticket.priority,
      source: ticket.source,
      urgency: ticket.urgency,
      impact: ticket.impact,
      fd_ticket_id: ticket.fd_tkt_id,
      tags: ticket.tags_list
    }
    ticket.requester ? response_hash.merge!(requester: requester_info_pattern(ticket.requester)) : response_hash.merge!(requester: {}) if include_list.include? 'requester'
    # removing check (if include_list.include? 'stats') for now, when ticket_blueprint private_api_show view is updated this can be fixed.
    ticket.ticket_states ? response_hash.merge!(stats: private_ticket_states_pattern(ticket.ticket_states)) : response_hash.merge!(stats: {})
    requested_for = ticket.service_request? ? { id: ticket.requested_for_user.id, name: ticket.requested_for_user.name } : {}
    response_hash[:requested_for] = requested_for
    { ticket: response_hash }
  end

  def private_recent_tickets_pattern(ticket)
    response_hash = {
      id: ticket.display_id,
      responder_id: ticket.responder_id,
      source: ticket.source,
      subject: ticket.subject,
      created_at: ticket.created_at.try(:utc).try(:iso8601),
      due_by: ticket.due_by,
      human_display_id: ticket.human_display_id,
      description_text: ticket.description,
      requester: ticket.requester_summary,
      group_name: ticket.group,
      responder_name: ticket.agent_name,
      status: ticket.status_hash,
      priority: ticket.priority_hash,
      state: ticket.ticket_subject_style
    }
    response_hash
  end

    # rubocop:enable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity

    def ticket_show_pattern(expected_output = {}, ignore_extra_keys = true, ticket, include)
      custom_fields_hash = {}
      #expected_custom_field = (expected_output[:custom_fields] && ignore_extra_keys) ? expected_output[:custom_fields].ignore_extra_keys! : expected_output[:custom_fields]
      # custom_field = ticket.custom_field.map { |k, v| [::Ticket::ApiTicketHelper.display_name(k), v.respond_to?(:utc) ? v.utc.iso8601 : v] }.to_h
      #ticket_custom_field = (custom_field && ignore_extra_keys) ? custom_field.as_json.ignore_extra_keys! : custom_field.as_json
      ticket.custom_field_via_cache.each { |k, v| custom_fields_hash[::Ticket::ApiTicketHelper.display_name(k)] = v.respond_to?(:utc) ? v.utc : ( (v.class == BigDecimal) ? v.to_s('F') : v ) }
      # description_html = format_ticket_html(ticket, expected_output[:description]) if expected_output[:description]
      # description_text = ActionView::Base.full_sanitizer.sanitize(expected_output[:description]) if expected_output[:description]
      
      #Sideload based display
      include_list = include.split(",")

      if include_list.include? 'conversations'
        notes_pattern = []
        ticket.notes.visible.exclude_source('meta').order(:created_at).each do |n|
          notes_pattern << index_note_pattern(n)
        end
        notes_pattern = notes_pattern.take(10) #if limit --> no limit based tests for now
      end

        response_hash = {
          cc_emails: ticket.cc_email[:cc_emails],
          fwd_emails: ticket.cc_email[:fwd_emails],
          reply_cc_emails: ticket.cc_email[:reply_cc],
          bcc_emails: ticket.cc_email[:tkt_bcc],
          fr_escalated: ticket.fr_escalated.to_s.to_bool,
          spam: ticket.spam.to_s.to_bool,
          email_config_id: ticket.email_config_id,
          group_id: ticket.group_id,
          priority: ticket.priority,
          requester_id: ticket.requester_id,
          requested_for_id: ticket.requested_for,
          responder_id: ticket.responder_id,
          source: ticket.source,
          status: ticket.status,
          subject: ticket.subject,
          to_emails: ticket.to_emails,
          sla_policy_id: ticket.schema_less_ticket.try(:long_tc01),
          department_id: expected_output[:department_id] || ticket.department_id,
          id: ticket.display_id,
          type: ticket.ticket_type,
          due_by: ticket.due_by.try(:utc).try(:iso8601),
          fr_due_by: ticket.frDueBy.try(:utc).try(:iso8601),
          is_escalated: ticket.isescalated.to_s.to_bool,
          description: ticket.description_html,
          description_text: ticket.description,
          custom_fields: custom_fields_hash, 
          created_at: ticket.created_at.try(:utc).try(:iso8601), 
          updated_at: ticket.updated_at.try(:utc).try(:iso8601),
          urgency: ticket.urgency,
          impact: ticket.impact,
          category: ticket.category,
          sub_category: ticket.sub_category,
          item_category: ticket.item_category,
          deleted: ticket.deleted,
          attachments: ticket.attachments.map do |a|
            {
              content_type: a.content_content_type,
              size: a.content_file_size,
              name: a.content_file_name,
              attachment_url: a.attachment_url_for_api,
              created_at: a.created_at.try(:utc),
              updated_at: a.updated_at.try(:utc)
            }
          end
        }
    
    response_hash.merge!(conversations: notes_pattern) if include_list.include? 'conversations'
    ticket.requester ? response_hash.merge!(requester: requester_pattern(ticket.requester)) : response_hash.merge!(requester: {}) if include_list.include? 'requester'
    ticket.requested_for_user ? response_hash.merge!(requested_for: requester_pattern(ticket.requested_for_user)) : response_hash.merge!(requested_for: {}) if include_list.include? 'requested_for'
    ticket.ticket_states ? response_hash.merge!(stats: ticket_states_pattern(ticket.ticket_states)) : response_hash.merge!(stats: {}) if include_list.include? 'stats'
    ticket.change ? response_hash.merge!(change: ticket_change_pattern(ticket.change)) : response_hash.merge!(change: {}) if include_list.include? 'change'
    ticket.config_items ? response_hash.merge!(assets: ticket_assets_pattern(ticket.config_items)) : response_hash.merge!(assets: []) if include_list.include? 'assets'
    ticket.problem ? response_hash.merge!(problem: ticket_problem_pattern(ticket.problem)) : response_hash.merge!(problem: {}) if include_list.include? 'problem'
    ticket.change_cause ? response_hash.merge!(change_initiating_ticket: ticket_change_pattern(ticket.change_cause)) : response_hash.merge!(change_initiating_ticket: {}) if include_list.include? 'change'
    ticket.change ? response_hash.merge!(change_initiated_by_ticket: ticket_change_pattern(ticket.change)) : response_hash.merge!(change_initiated_by_ticket: {}) if include_list.include? 'change'
    response_hash.merge!({ acknowledged_by_id: ticket.acknowledged_by_id, acknowledged_at: ticket.acknowledged_at&.utc&.iso8601 }) if ticket.oncall_ticket?
    { ticket: response_hash }
  end

  def update_ticket_pattern(expected_output = {}, ignore_extra_keys = true, ticket)
    description = expected_output[:description] || ticket.description_html
    expected_output[:description_html]
    ticket_pattern(expected_output, ignore_extra_keys, ticket)#.merge(description: description)
  end

  def latest_note_pattern(ticket)
    note = ticket.notes.visible.exclude_source('meta').newest_first.first
    response_hash = {
      id: note.id,
      ticket_id: ticket.display_id,
      body_text: note.body,
      incoming: note.incoming,
      private: note.private,
      created_at: note.created_at,
      updated_at: note.updated_at,
      source: note.source,
      user_id: note.user_id,
      note_type: note.kind,
      user: {
        id: note.user_id,
        name: note.user.name,
        active: note.user.active,
        avatar_url: note.user.avatar_url
      }
    }
    { conversation: response_hash }
  end

  # Helpers
  def v2_outbound_payload
    product = (Product.first || create_product)
    email_config = product.primary_email_config
    v2_ticket_params.except(:source, :fr_due_by, :due_by, :status, :responder_id).merge(email_config_id: email_config.id).to_json
  end

  def v1_outbound_payload
    product = (Product.first || create_product)
    email_config = product.primary_email_config
    {
      helpdesk_ticket: v1_ticket_params.except(:fr_due_by, :due_by, :status, :source).merge(source: 10, status: 5, email_config_id: email_config.id, product_id: product.id),
      helpdesk: { tags: "#{Faker::Name.name}, #{Faker::Name.name}" },
      cc_emails: "#{Faker::Internet.email}, #{Faker::Internet.email}"
    }.to_json
  end

  def v1_ticket_payload
    { helpdesk_ticket: v1_ticket_params, helpdesk: { tags: "#{Faker::Name.name}, #{Faker::Name.name}" },
      cc_emails: "#{Faker::Internet.email}, #{Faker::Internet.email}" }.to_json
  end

  def v1_update_ticket_payload
    { helpdesk_ticket: v1_ticket_params.merge(cc_email: { cc_emails: [Faker::Internet.email, Faker::Internet.email], reply_cc: [Faker::Internet.email, Faker::Internet.email], fwd_emails: [] }),
      helpdesk: { tags: "#{Faker::Name.name}, #{Faker::Name.name}" } }.to_json
  end

  def v2_ticket_payload
    v2_ticket_params.to_json
  end

  def v2_ticket_update_payload
    v2_ticket_params.except(:due_by, :fr_due_by, :cc_emails, :email).to_json
  end

  # private
  def v2_ticket_params
    @integrate_group ||= create_group_with_agents(@account, agent_list: [@agent.id])
    { email: Faker::Internet.email, cc_emails: [Faker::Internet.email, Faker::Internet.email], description:  Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '),
      priority: 2, status: 7, type: 'Problem', responder_id: @agent.id, source: 1, tags: [Faker::Name.name, Faker::Name.name],
      due_by: 14.days.since.iso8601, fr_due_by: 1.days.since.iso8601, group_id: @integrate_group.id
    }
  end

  def v1_ticket_params
    { email: Faker::Internet.email, description:  Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '),
      priority: 2, status: 7, ticket_type: 'Problem', responder_id: @agent.id, source: 1,
      due_by: 14.days.since.iso8601, frDueBy: 1.days.since.iso8601, group_id: Group.find(1).id
    }
  end

  def create_ticket_closure_rules_config(params = {})
    closure_rules = FactoryBot.build(
      :config, 
      account_id: @account.id,
      config: params[:config] || {ticket: {incident: {closed: [], resolved: []}, service_request: {closed: [], resolved: []}}},
      config_type: ::Config::TYPES[:closure_rules_ticket]
    )
    closure_rules.save
    closure_rules
  end

  def create_business_rule(params={})
    business_rule = Account.current.business_rules.new(
      name: Faker::Lorem.words(number: 10).join(' '),
      description: Faker::Lorem.paragraph,
      module_type: MODULE_TYPE[:ticket],
      user_type: USER_TYPE[:agent],
      form_type: FORM_TYPE[:edit_form],
      rule_data: params[:rule_data],
      state: STATE[:active],
      flags: 1,
      rule_type: RULE_TYPE[:both]
    )
    business_rule.position = Account.current.business_rules.maximum(:position).to_i + 1
    business_rule.save
    business_rule
  end

  def ticket_params_hash
    cc_emails = [Faker::Internet.email, Faker::Internet.email]
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    type = 'Incident'
    tags = [Faker::Name.name, Faker::Name.name]
    @create_group ||= create_group_with_agents(@account, agent_list: [@agent.id])
    params_hash = { email: email, cc_emails: cc_emails, description: description, subject: subject,
                    priority: 2, status: 2, type: 'Incident', responder_id: @agent.id, source: 1, tags: tags,
                    due_by: 14.days.since.iso8601, fr_due_by: 1.days.since.iso8601, group_id: @create_group.id }
    params_hash
  end

  def create_custom_fields_and_personalized_view
    create_custom_field('test_custom_number', 'checkbox')
    create_multi_lookup_field
    create_lookup_field
    ms_field = @account.ticket_fields.all_custom_fields.select { |field| field.field_type.eql?('custom_multi_select_dropdown') }.first
    ms_field = create_multiselect_dropdown_field unless ms_field
    @ms_lkp_field = @account.ticket_fields.all_custom_fields.select { |field| field.field_type.eql?('custom_multi_lookup') }.sample
    @single_lkp_field = @account.ticket_fields.all_custom_fields.select { |field| field.field_type.eql?('custom_lookup') }.sample

    filter_id = (Wf::Filter.third || Wf::Filter.first).id
    unless @agent.ticket_personalised_columns_view.first
      @agent.ticket_personalised_columns_view.new(data_set: {columns: {requester: 1 , ticket_subject: 2 , display_id: 2, state: 3, sla_status: 4,
      department_name: 5, source: 6, status: 7, test_custom_number1: 8, ms_field.name => 9, @ms_lkp_field.name => 10, @single_lkp_field.name => 11 }}, filter_id: filter_id)
    else
      @agent.ticket_personalised_columns_view.first.data_set = {columns: {requester: 1 , ticket_subject: 2 , display_id: 2, state: 3, sla_status: 4,
      department_name: 5, source: 6, status: 7, test_custom_number1: 8, ms_field.name => 9, @ms_lkp_field.name => 10, @single_lkp_field.name => 11}}
    end
    @agent.ticket_personalised_columns_view.first.save
  end

  def clear_custom_dropdown_fields_from_cache
    key = MemcacheKeys.key(:ticket_custom_dropdown_fields, @account.id)
    MemcacheKeys.delete_from_cache(key)
    @custom_dropdown_fields_from_cache = nil
  end

  def clear_ticket_fields_from_cache
    @account.clear_ticket_fields_from_cache
  end

  def clear_ticket_multi_select_fields_from_cache
    @account.clear_ticket_multi_select_fields_from_cache
  end

  def delete_nested_fields_from_cache
    key = MemcacheKeys.key(:ticket_nested_fields, @account.id)
    MemcacheKeys.delete_from_cache(key)
  end

  def create_approval(id, member_id, status, type)
    parameters = {
      approvable_id: id,
      member_id: member_id,
      delegatee_id: User.first.id,
      deleted: false,
      # executed_at: DateTime.now,
      approval_status: status,
      approvable_type: 'Helpdesk::Ticket',
      approval_type: type
    }
    FactoryBot.create(:itil_approvals, parameters)
  end

  def create_incident_ticket_with_custom_fields
    custom_ticket_field1 = create_custom_field('paragraph', 'paragraph')
    custom_ticket_field2 = create_custom_field('date', 'date')
    create_content_field
    ticket = create_ticket({subject: 'Test ticket for collab Incident', status: Ticket::TicketField::TicketStatus::OPEN})
    ticket.send("#{custom_ticket_field1.name}=", 'Text column value')
    ticket.send("#{custom_ticket_field2.name}=", Time.zone.now.utc.iso8601(3))
    ticket.save
    ticket
  end
end
