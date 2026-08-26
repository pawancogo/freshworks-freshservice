# frozen_string_literal: true

module Ticket
  module TicketsHelper
  def ticket_params_hash(params = {})
    description = params[:description] || Faker::Lorem.paragraph
    description_html = params[:description_html] || "<div>#{description}</div>"
    cc_emails = [Faker::Internet.email, Faker::Internet.email]
    params_hash = { :helpdesk_ticket => {
                      :email => params[:email] || Faker::Internet.email,
                      :subject => params[:subject] || Faker::Lorem.words(number: 10).join(' '),
                      :ticket_type => params[:ticket_type] || "Question",
                      :source => params[:source] || 1,
                      :status => params[:status] || 3,
                      :priority => params[:priority] || 2,
                      :group_id => params[:group_id] || "",
                      :responder_id => params[:responder_id] || "",
                      :description => description,
                      :description_html => description_html,
                    },
                    :helpdesk => {
                      :tags => params[:tags] || ""
                    },
                    :display_ids => params[:display_ids] || "",
                    :assoc_parent_id => params[:assoc_parent_id] || "",
                    :cc_emails => params[:cc_emails] || cc_emails
                  }
  end

  def enable_adv_ticketing(feature, &block)
    # Account.current.launch feature
    if block_given?
      yield
      Account.current.rollback feature
    end
  end

  def disable_adv_ticketing feature
    Account.current.rollback feature
  end

  def create_ticket(params = {}, group = nil, internal_group = nil)
    requester_id = params[:requester_id] #|| User.find_by(email: "rachel@freshdesk.com").id
    unless requester_id
      user = add_new_user(@account)
      requester_id = user.id
    end
    cc_emails = params[:cc_emails] || []
    fwd_emails = params[:fwd_emails] || []
    subject = params[:subject] || Faker::Lorem.words(number: 10).join(" ")
    account_id =  group ? group.account_id : @account.id
    test_ticket = FactoryBot.build(:ticket, :status => params[:status] || 2,
                                         :display_id => params[:display_id],
                                         :requester_id =>  requester_id,
                                         :subject => subject,
                                         :responder_id => params[:responder_id],
                                         :source => params[:source] || 2,
                                         :priority => params[:priority] || 2,
                                         :cc_email => Helpdesk::Ticket.default_cc_hash.merge(cc_emails: cc_emails, fwd_emails: fwd_emails),
                                         :created_at => params[:created_at],
                                         :account_id => account_id,
                                         ticket_type: params[:ticket_type] || "Incident",
                                         category: params[:category],
                                         department_id: params[:department_id],
                                         custom_field: params[:custom_field],
                                         spam: params[:spam] || false,
                                         deleted: params[:deleted] || false)
    test_ticket.build_ticket_body(:description => Faker::Lorem.paragraph)
    test_ticket.status_page_ref_id = params[:status_page_ref_id].to_i if @account.features_included?(:status_page) && params[:status_page_ref_id]
    resolution_note = params[:resolution_notes] || Faker::Lorem.words(number: 10).join
    agent_id = params[:responder_id] || @account.agents.first.user.id
    resolution = params.fetch(:resolution, true)
    test_ticket.build_resolution_notes(notes: resolution_note, notes_html: resolution_note, user_id: agent_id) if resolution
    if params[:attachments]
      params[:attachments].each do |attach|
        test_ticket.attachments.build(:content => attach[:resource],
                                      :description => attach[:description],
                                      :account_id => test_ticket.account_id)
      end
    end
    if defined?(@account.link_tkts_enabled?) and @account.link_tkts_enabled? && params[:display_ids].present?
      test_ticket.association_type = TicketConstants::TICKET_ASSOCIATION_KEYS_BY_TOKEN[:tracker]
      test_ticket.related_ticket_ids = params[:display_ids]
    elsif defined?(@account.parent_child_tkts_enabled?) and @account.parent_child_tkts_enabled? and params[:assoc_parent_id].present?
      test_ticket.association_type = TicketConstants::TICKET_ASSOCIATION_KEYS_BY_TOKEN[:child]
      test_ticket.assoc_parent_tkt_id = params[:assoc_parent_id]
    end
    test_ticket.internal_agent_id = params[:internal_agent_id] if params[:internal_agent_id]
    test_ticket.group_id = group ? group.id : nil
    test_ticket.workspace_id = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    test_ticket.internal_group_id = internal_group.id if internal_group
    test_ticket.save_ticket
    test_ticket
  end

  def create_link_tickets(related_tickets_count=5, tracker_subject = nil, subjects=[])
    related_ticket_ids = related_tickets_count.times.collect  {|i| create_ticket(:subject => subjects[i]).display_id }
    Sidekiq::Testing.inline! do
      tracker = create_ticket({:subject => tracker_subject, :display_ids => related_ticket_ids})
    end
    related_ticket_ids
  end

  def create_tracker(tracker_params, params = {})
    ticket = create_ticket({:subject => params[:subject]})
    @agent.make_current
    options = {:requester_id => @agent.id, :display_ids => [ticket.display_id]}
    create_ticket(tracker_params.merge(options))
  end

  def link_to_tracker(tracker, display_ids)
    linked = []
    tickets = @account.tickets.where(:display_id => display_ids)
    tickets.each do |t|
      if t.can_be_associated?
        t.associates = [tracker.display_id]
        t.update(
          :association_type => TicketConstants::TICKET_ASSOCIATION_KEYS_BY_TOKEN[:related],
          :associates_rdb => tracker.display_id)
        linked << t.display_id
      end
    end
    tracker.add_associates(linked)
  end

  def create_ticket_with_attachments(params={})
    file = File.new(Rails.root.join("spec/fixtures/files/attachment.txt"))
    attachments = [{:resource => file}]
    create_ticket(params.merge({:attachments => attachments}))
  end

  def create_parent_ticket(params={})
    parent_child_tickets(params, true)
  end

  def create_child_ticket(params={})
    parent_child_tickets(params)
  end

  def parent_child_tickets params={}, is_parent = false
    prt_ticket = create_ticket(params)
    @agent.make_current
    options = {:requester_id => @agent.id, :assoc_parent_id => prt_ticket.display_id, :subject => "#{params[:subject]}_child_tkt"}
    tkt = (is_parent ? prt_ticket : child_tkt) if (child_tkt = create_ticket(params.merge(options))).present?
  end

  def create_multiple_pc_tickets (child_tickets_count=5, parent_subject = nil, subjects=[])
    @agent.make_current
    prt_ticket = create_ticket({:subject => parent_subject})
    Sidekiq::Testing.inline! do
      @child_ticket_ids = child_tickets_count.times.collect  {|i|
        create_ticket({:subject => subjects[i], :assoc_parent_id => prt_ticket.display_id}).display_id }
    end
    @child_ticket_ids
  end

  def update_bulk_tickets(tickets_display_id = [], params = {})
    put :update_multiple, {:helpdesk_note => {:note_body_attributes => {:body_html => ""},
                                              :private => "0",
                                              :user_id => @agent.id,
                                              :source => "0"
    },
                           :helpdesk_ticket => {
                             :internal_group_id => params[:internal_group_id],
                             :internal_agent_id => params[:internal_agent_id],
                             :status => params[:status_id]
                           },
                           :ids => tickets_display_id
    }
  end

  def custom_search_on_ticket_list_filters(conditions = [], agent_mode = 0, group_mode = 0)
    post :custom_search, { :data_hash => conditions, :agent_mode => agent_mode, :group_mode => group_mode,
                           :filter_name => "all_tickets" }
  end

    # when new property will be added in ticket.json or ticket_analytics.json in search side, please make sure the below hash will be updated along with corresponding data type
    def get_search_hash
      { properties:{account_id:'keyword', attachments:'text', category:'text', created_at:'date', deleted:'boolean', department_id:'long', description:'text', display_id:'long', due_by:'date', es_cc_emails:'text', es_from:'text', es_fwd_emails:'text', group_id:'long', human_display_id:'text', impact:'long', item_category:'text', itil_ticket_change_cause_id:'long', itil_ticket_change_id:'long', itil_ticket_hierarchy:'long', itil_ticket_problem_id:'long', itil_ticket_project_id:'long', priority:'long', requester_id:'long', responder_id:'long', source:'long', spam:'boolean', status:'long', sub_category:'text', subject:'text', to_emails:'text', post_incident_report_display_id: { type: 'long' }, post_incident_report_state: { type: 'long' }, ticket_states_agent_responded_at:'date', ticket_states_closed_at:'date', ticket_states_requester_responded_at:'date', ticket_states_resolved_at:'date', ticket_states_status_updated_at:'date', updated_at:'date', urgency:'long', ticket_join_fields:'join', body:'text', private:'boolean', catalog_item:'text', service_request_id:'long', ticket_type_id:'long', status_stop_sla_timer:'boolean', status_deleted:'boolean', tag_names:'text', tag_ids:'long', approval_status_id:'long', requested_for_id:'long', frDueBy:'date', custom_multi_select_dropdown_tags:'keyword', custom_multi_select_dropdowns:'text', custom_boolean_tags:'keyword', custom_boolean_tags_ri:'keyword', custom_dropdown_tags:'keyword', custom_dropdown_tags_ri:'keyword', ff_single_line_tf:'text', custom_paragraphs:'text', custom_paragraphs_ri:'text', custom_dropdown_values:'keyword', watcher_ids:'long', workspace_id:'long', created_by:'long', resolution_notes:'text'}}
    end

    def get_search_count_hash
      { properties: { account_id: { type: 'long' }, category: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, created_at: { type: 'date' }, deleted: { type: 'boolean', null_value: false }, department_id: { type: 'long', null_value: 0 }, due_by: { type: 'date' }, group_id: { type: 'long', null_value: 0 }, impact: { type: 'long', null_value: 1 }, priority: { type: 'long' }, ticket_type_id: { type: 'long' }, requester_id: { type: 'long' }, responder_id: { type: 'long', null_value: 0 }, source: { type: 'long' }, spam: { type: 'boolean', null_value: false }, status: { type: 'long' }, sub_category: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, item_category: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, updated_at: { type: 'date' }, urgency: { type: 'long', null_value: 1 }, status_stop_sla_timer: { type: 'boolean' }, status_deleted: { type: 'boolean' }, ticket_states_agent_responded_at: { type: 'date' }, tag_names: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, watcher_ids: { type: 'long' }, tag_ids: { type: 'long' }, frDueBy: { type: 'date' }, st_survey_rating: { type: 'long' }, custom_multi_select_dropdown_tags: { type: 'long' }, custom_multi_select_dropdown_with_tags: { type: 'keyword' }, custom_multi_select_dropdowns: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, approval_status_id: { type: 'long' }, requested_for_id: { type: 'long', null_value: 0 }, workspace_id: { type: 'long' }, created_by: { type: 'long' }, department_name: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, group_name: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, ticket_type_name: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, created_by_user_name: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, priority_name: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, urgency_name: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, impact_name: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, status_name: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, requester_name: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, requester_location_name: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, resolved_date: { type: 'date' }, closed_date: { type: 'date' }, requester_vip: { type: 'boolean', null_value: false }, catalog_item_ids: { type: 'long' }, catalog_category_ids: { type: 'long' }, requester_location_id: { type: 'long' }, requester_department_ids: { type: 'long' }, requester_requester_group_ids: { type: 'long' }, subject: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, ticket_category: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, associated_assets: { type: 'long' }, associated_asset_types: { type: 'long' }, associated_asset_managed_bys: { type: 'long' }, impacted_services: { type: 'long' }, impacted_services_managed_bys: { type: 'long' }, approval_status_name: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, status_page_ref_id: { type: 'long' }, workspace_state: { type: 'integer' }, workspace_name: { 'type': 'keyword', 'normalizer': 'downcaser', 'ignore_above': 256 }, post_incident_report_display_id: { type: 'long' }, post_incident_report_state: { type: 'long' }, planned_start_date: { type: 'date' }, planned_end_date: { type: 'date' }, planned_effort: { type: 'long' }, associated_softwares: { type: 'long' }, associated_software_types: { type: 'long' }, associated_software_managed_bys: { type: 'long' }, associated_asset_managed_by_groups: { type: 'long' }, impacted_services_types: { type: 'long' }, impacted_services_managed_by_groups: { type: 'long' }, custom_multi_select_dropdown_fieldids: { type: 'long' }, sharer_ids: { type: 'long' }, show_ml_tfs: { type: 'boolean', null_value: false }, responder_group_ids: { type: 'long' }, source_name: { type: 'text', index: false, fields: { not_analyzed: { type: 'keyword', normalizer: 'downcaser', ignore_above: 256 } } }, acknowledged_by: { type: 'long' } } }
    end
  end
end
