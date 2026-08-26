class Ticket::MergeTickets < BaseWorker
  include Ticket::ItamCommonMethods

  sidekiq_options queue: :merge_tickets

  STATES_TO_BE_MOVED = ["first_response_time", "requester_responded_at", "agent_responded_at"]

  def perform(args)
    current_account = Account.current
    # to mimick an import like bulk action scenario but not actually disabling any email notifications
    EmailNotification.invalid_disable!(current_account)
    user = current_account.users.find(args[:current_user_id])
    user.make_current
    source_tickets = current_account.tickets.where(display_id: args[:source_ticket_ids])
    target_ticket = current_account.tickets.find(args[:target_ticket_id])
    
    activities_to_be_discarded = ["activities.tickets.new_ticket.long", "activities.tickets.status_change.long"]
    @source_description_note_ids = {}
    @ticket_state_collection = {}
    src_pvt_note = args[:source_note_private]
    updated_at_val = args[:updated_at] || Time.zone.now
    target_ticket.tt_handle_merge_time_sheets(args[:source_ticket_ids], updated_at_val) if Account.current.advanced_time_tracking?
    source_tickets.each do |source_ticket|
      source_ticket.notes.update_all( "notable_id = #{args[:target_ticket_id]}")
      source_ticket.activities.where("description NOT IN (?)", activities_to_be_discarded)
        .update_all("notable_id = #{args[:target_ticket_id]}")
      source_ticket.time_sheets.update_all_in_batches({ workable_id: args[:target_ticket_id], updated_at: updated_at_val }, nil, { exec_method_name: { push_to_central_v2: nil }, select: 'id,user_id' }) unless Account.current.advanced_time_tracking?
      move_source_description_to_target(source_ticket,target_ticket,src_pvt_note)
      if Account.current.itam_powered_from_device42?
        handle_ci_associations(source_ticket, target_ticket, current_account)
      else
        handle_asset_associations(source_ticket, target_ticket, current_account)
      end
      STATES_TO_BE_MOVED.each do |state|
        @ticket_state_collection[state] = (@ticket_state_collection[state] || []).push(source_ticket.send(state))
      end
      add_note_to_source_ticket(source_ticket, src_pvt_note, args[:source_note])
      update_merge_activity(source_ticket,target_ticket)
      source_description_note_id = @source_description_note_ids[source_ticket.id]
      SidekiqWorker.enqueue(Ticket::MergeTickets::Attachment,{
        source_ticket_id: source_ticket.id , 
        source_description_note_id: source_description_note_id,
        account_id: current_account.id
      })
    end
    update_target_ticket_states(target_ticket)
  ensure
    EmailNotification.enable!(current_account)
  end

  def handle_asset_associations(source_ticket, target_ticket, current_account)
    target_ticket_asset_ids = target_ticket.cmdb_requests.pluck(:item_id)
    source_ticket_asset_ids = []
    source_ticket.cmdb_requests.each do |req|
      unless target_ticket_asset_ids.include?(req.item_id)
        source_ticket_asset_ids << req.item_id
        target_ticket.cmdb_requests.create(req.slice(:item_id, :from_date, :to_date))
      end
    end
    return if source_ticket_asset_ids.empty? || target_ticket.service_request? || !current_account.features_included?(:priority_matrix) && target_ticket.workspace.auto_ticket_impact_switch_enabled? # set highest asset impact to target ticket
    max_impact = current_account.config_items.where(id: source_ticket_asset_ids).maximum(:impact)
    target_ticket.update(impact: max_impact) if target_ticket.impact < max_impact
  end

  def handle_ci_associations(source_ticket, target_ticket, current_account)
    target_ticket_cis = target_ticket.cmdb_requests.pluck(:item_type, :item_id)
    source_ticket_cis = source_ticket.cmdb_requests.pluck(:item_type, :item_id)
    cis_to_be_created = source_ticket_cis - target_ticket_cis
    return if cis_to_be_created.empty?
    # transform array of [[item_type, item_id],..] to { item_type1: [id1,id2], item_type2: [id3,id4]}
    source_ticket_cis = cis_to_be_created.group_by { |i| i[0] }.transform_values { |v| v.map(&:last) }
    max_impact = ci_max_impact(source_ticket_cis)
    source_ticket.cmdb_requests.find_each do |req|
      target_ticket.cmdb_requests.create(req.slice(:item_id, :item_type, :from_date, :to_date)) unless target_ticket_cis.include?([req.item_type, req.item_id])
    end
    return if target_ticket.service_request? || !current_account.features_included?(:priority_matrix) && target_ticket.workspace.auto_ticket_impact_switch_enabled? # set highest ci impact to target ticket
    reassign_impact(target_ticket, max_impact)
  end

  def reassign_impact(target_ticket, max_impact)
    target_ticket.update(impact: max_impact) if target_ticket.impact < max_impact
  end

  def add_note_to_source_ticket(source_ticket, source_note_private, source_info_note)
    pvt_note = source_ticket.requester_has_email? ? source_note_private : true
    source_note = source_ticket.notes.build(
      :note_body_attributes => {:body_html => source_info_note},
      :private => pvt_note || false,
      :source => pvt_note ? Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'] : 
      										Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'],
      :account_id => Account.current.id,
      :user_id => User.current && User.current.id,
      :from_email => source_ticket.friendly_reply_email,
      :to_emails => pvt_note ? [] : Array(source_ticket.requester.email),
      :cc_emails => pvt_note ? [] : source_ticket.cc_email_hash && source_ticket.cc_email_hash[:cc_emails]
    )
    source_note.save_note
  end

  def move_source_description_to_target(source_ticket,target_ticket,src_pvt_note)
      source_description_note = target_ticket.notes.build(
        :note_body_attributes => {:body_html => build_source_description_body_html(source_ticket)},
        :private => src_pvt_note || false,
        :source => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
        :account_id => Account.current.id,
        :user_id => User.current && User.current.id
      )
      source_description_note.save_note
      @source_description_note_ids.merge!({source_ticket.id => source_description_note.id})
    end

    def build_source_description_body_html source_ticket
      portal_host = ( Portal.current && !Portal.current.main_portal ) ? Portal.current.portal_url : source_ticket.portal.host
      %{#{I18n.t('helpdesk.merge.bulk_merge.target_merge_description1', :ticket_id => source_ticket.display_id, 
                                                    :full_domain => portal_host)}<br/><br/>
      <b>#{I18n.t('Subject')}:</b> #{h(source_ticket.subject)}<br/><br/>
      <b>#{I18n.t('description')}:</b><br/>#{source_ticket.description_html}}
    end

  
  def update_target_ticket_states(target_ticket)
    STATES_TO_BE_MOVED.each do |state| 
      current_state_collection = @ticket_state_collection[state].push(target_ticket.send(state))
      if state == 'first_response_time'
        operator = 'min'
        current_state_collection.compact!
        current_state_collection.reject! { 
          |source_first_response| target_ticket.created_at > source_first_response 
        }
      else
        operator = 'max'
      end
      target_ticket.ticket_states.send("#{state}=",current_state_collection.compact.send(operator))
    end
    target_ticket.ticket_states.set_avg_response_time
    target_ticket.ticket_states.set_avg_agent_response_time_by_bhrs
    if target_ticket.ticket_states.first_response_time_changed?
      BusinessCalendar.execute(target_ticket.group, target_ticket) do
        target_ticket.ticket_states.first_resp_time_by_bhrs = Time.zone.parse(target_ticket.created_at.to_s).
          business_time_until(Time.zone.parse(target_ticket.ticket_states.first_response_time.to_s), target_ticket.business_hour)
      end
    end
    target_ticket.ticket_states.save
    target_ticket.push_to_central_v2
  end

  def update_merge_activity(source_ticket,target_ticket)
      source_ticket.create_activity(User.current, 'activities.tickets.ticket_merge.long',
            {'eval_args' => {'merge_ticket_path' => ['merge_ticket_path', 
            {'ticket_id' => target_ticket.display_id, 'subject' => target_ticket.subject}]}}, 
                                  'activities.tickets.ticket_merge.short') 
    end

  class Attachment < BaseWorker

    sidekiq_options queue: :merge_tickets

    def perform(args)
      current_account = Account.current
      source_ticket = current_account.tickets.find(args[:source_ticket_id])
      source_description_note = current_account.notes.find(args[:source_description_note_id])
      ## handling attachemnt..need to check this
      source_ticket.attachments.each do |attachment|     
        io = attachment.resource
        source_description_note.attachments.create(:content => io, :description => "", :account_id => source_description_note.account_id)
      end
      source_ticket.cloud_files.each do |cloud_file|
        source_description_note.cloud_files.create({:url => cloud_file.url, :application_id => cloud_file.application_id, :filename => cloud_file.filename })
      end
    end
  end

end
