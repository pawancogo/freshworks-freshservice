module Itil::CommonTicketMethods
      def approval_status(ticket)
    status = ticket.approval_status ? Itil::Approval.translate_status_by_key(ticket.approval_status) : Itil::Approval.translate_status_by_token(:not_requested)
    content_tag :span, :title=>"Approval status", :id=>"item_approval_status" do
      content_tag :span, :class => "itil-status-#{status.gsub(' ', '-').downcase}" do 
        status
      end
    end
  end

  def nested_ticket_field_value item, field
    field_value = {}
    field.nested_levels.each do |ff|
      field_value[(ff[:level] == 2) ? :subcategory_val : :item_val] = 
          field.field_type == "default_category" ? item.send(ff[:name]) : item.get_ff_value(ff[:name])
    end
    field_value.merge!({:category_val => field.field_type == "default_category" ? item.send(field.name) : item.get_ff_value(field.name)})
  end

  def requested_for
    return unless (user = @ticket.requested_for_user)
    content_tag(:div, 
      "#{t('catalog.service_request.form.requested_for')} : #{user.eql?(@ticket.requester) ? 'Self' : link_to_user(user)}".html_safe) if @ticket.service_request?
  end

  def ticket_tabs_for_itil
   
    tabs = ticket_tab_entries

    ul tabs.map{ |t|
      next if !t[4].nil? && !t[4]
      link_to( t[1].html_safe + (content_tag :span, " (#{t[2]})", class: "#{ (t[2] == 0) ? 'hide' : ''}", id: "#{t[0]}Count").html_safe +
        ((t[0] == "approval" && t[5].present? && !@item.spam) ? content_tag( :span, t[5].size, class: 'approval_notification_count').html_safe : ""),
               "##{t[0]}", "data-remote-load" => t[4], :id => "#{t[0]}Tab", :class => "#{t[3]} btn", "data-#{t[0]}-container" => (t[0] == 'approval' || t[0] == 'ci') ? "#{t[0]}_request" : '')
    }, { :class => "tabs", "data-tabs" => "tabs" }
  end
  
  def ticket_tab_entries
    tabs =[
      ['tasks' , t("admin.placeholders.tasks") ,@item.itil_tasks.size, "icon-signup", view_tab_itil_ticket_path(:tab_type => 'tasks', :id => @item.display_id)],
      ['approval', t("itil.ticket.approvals.approval"),(@item.service_request? ? @item.approvals.size : 0), "icon-thumbs-up", view_tab_itil_ticket_path(:tab_type => 'approval', :id => @item.display_id), (@item.service_request? ? @item.approvals.requested_approvals.where(["(member_id = ? or delegatee_id= ?)", current_user.id, current_user.id ]) : [])],
      ['activity' , t("itil.problem.activities") , 0, "icon-busy", view_tab_itil_ticket_path(:tab_type => 'activity', :id => @item.display_id)]
    ]
    tabs.insert(1, ['ci' , t(ci_type_to_asset_type("itil.cmdb.ci")) , (@item.loaner_service_request? ? @item.loaned_assets.count : (@item.config_items.size + @item.applications.size)), "icon-cube", view_tab_itil_ticket_path(tab_type: 'ci', id: @item.display_id)]) if current_account.features_included?(:cmdb)
    
    if (current_account.features_included?(:purchase_order) && @item.service_request?) || current_account.features_included?(:itil_modules) || (current_account.features_included?(:project) && !@item.service_request?) || is_freshrelease_enabled
      tabs.insert(2, ['associations' , t('freshrelease.associations'), get_ticket_association_count, "", view_tab_itil_ticket_path(:tab_type => 'associations', :id => @item.display_id)]) 
    end

    tabs.insert(3, ['oncall' , t("admin.placeholders.oncall_details") , 0 , "icon-oncall", view_tab_itil_ticket_path(tab_type: 'oncall', id: @item.display_id)]) if oncall_responders_check?

    additional_items = get_others_redis_hash((Itil::RedisKeys::REQUEST_ITEM_SUMMARY % {:account_id => @item.account_id, :ticket_id => @item.id})) if @item.service_request?
    related_tickets_feature = current_account.features_included?(:related_tickets)
    minor_ticket_string = (@item.minor_ticket? ? ' parent-ticket' : '')
    tabs.insert(0, ['related_tickets', t("js_translations.ticket_details_page.related_tickets"), related_tickets_count(additional_items, @item), 'icon-link seq-tickets' + minor_ticket_string, view_tab_itil_ticket_path(tab_type: 'related_tickets', id: @item.display_id)]) if related_tickets_needed?(related_tickets_feature, additional_items.present?, @item)
    if  current_account.features_included?(:service_catalog)
      tabs.insert(0, ['requested_items', t("itil.ticket.approvals.requested_items"), (@item.service_request? ? @item.requested_catalog_items.size : 0), "", view_tab_itil_ticket_path(:tab_type => 'requested_items', :id => @item.display_id)]) 
    end
    
    if Ams.enabled_in_current_account? && @item.source == TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts]
      tabs.insert(0, ['alerts', t("alert_info.alerts"), 0, "", view_tab_itil_ticket_path(:tab_type => 'alerts', :id => @item.display_id)]) 
      if @item.incident? && current_account.features_included?(:service_awareness)
        tabs.insert(tabs.length() - 1, ['impacted_services', t("itil.shared.associated_bi"), @item.cmdb_impacted_services.size, "", view_tab_itil_ticket_path(:tab_type => 'impacted_services', :id => @item.display_id)])
      end
    end
    return tabs
  end

  def show_tkt_associtaions_tab?(item)
    # list_changes, list_change_causes, list_problems
    problems_exists = item.list_problems.present?
    changes_exists = item.list_changes.present?
    change_causes_exists = item.list_change_causes.present?
    itil_module_check = current_account.features_included?(:itil_modules) && ((!item.service_request? && problems_exists) || (changes_exists || change_causes_exists))
    project_module_check = (current_account.features_included?(:project) && !item.service_request? && item.itil_ticket && !item.itil_ticket.project_id.nil?)
    freshrelease_check = is_freshrelease_enabled && associated_freshrelease_item_count(item.display_id, "Helpdesk::Ticket")
    !item.deleted? && (itil_module_check ||  project_module_check || freshrelease_check)
  end

  #Used by mobile as well
  def related_tickets_needed? related_tickets_feature, additional_items_exists, item
    if related_tickets_feature
      #verify if entire condition need to be removed except deleted /spammed.
      if ((!(item.deleted || item.spam)) || (item.service_request? &&
        ( additional_items_exists || !item.orphan_ticket?))) #&& !(item.deleted? or item.spam?)
        return true
      end
    end
    return false
  end

  def related_tickets_count(additional_items, item)
    return (additional_items.keys.size - 1) if additional_items.is_a?(Hash) && (additional_items.keys.size > 0) #minus 1 because the actual parent will also be there in the key
    unless item.major_ticket?
      related_tickets = item.minor_ticket? ? 1 : 0
      related_tickets = related_tickets + item.successor_tickets_mappings.count + item.predecessor_tickets_mappings.count if item.onboarding? || item.offboarding?
      return related_tickets
    end
    Helpdesk::MajorMinorTicket.where({ major_ticket_id: item.id, account_id: item.account_id }).count(:id)
  end

  module_function :related_tickets_needed?, :related_tickets_count

  private

  def oncall_responders_check?
    current_account.oncall_scheduling_enabled? && current_user.privilege?(:notify_oncall_responders) && @ticket.incident?
  end
end