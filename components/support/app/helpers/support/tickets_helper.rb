module Support::TicketsHelper

  include Support::EmployeeOnboardingHelper
  include Itil::TicketsHelper
  include SupportSortFilterUtil

  def current_wf_order 
    @current_wf_order ||= set_cookie :wf_order, ::Ticket::TicketsFilter::DEFAULT_PORTAL_SORT
  end

  def visible_fields
    @_visible_fields ||= begin
      visible_fields_by_name = Support::TicketsHelper.default_visible_fields.deep_dup
      current_portal.ticket_fields_only(scope: :customer_visible).each { |field| visible_fields_by_name[field.name] = field }
      visible_fields_by_name
    end
  end

  def visible_fields_details
    current_portal.ticket_fields(additional_scope: :customer_visible)
  end

  def filter_list    
    ticket_views = [:all, :open_or_pending, :resolved_or_closed, :ticket_shared_with_me]
    f_list = ticket_views.map do |f|
                [ t("helpdesk.tickets.views.#{f}"),
                  filter_support_tickets_path( :wf_filter => f, :requested_by => @requested_by.to_s),
                  (current_ticket_filter == f)]
             end
    # Constructing the dropdown
    dropdown_menu f_list, get_toolbar_link_options('ticket'.freeze)
  end

  def current_ticket_filter
    @current_filter ||= cookies[:wf_filter]
  end

  def fetch_csat_survey_data(survey_trigger_info)
    return unless @ticket.requester_id == User.current.id
    survey_trigger_id = survey_trigger_info.dig(:survey_trigger_id)
    return unless survey_trigger_id
    survey_trigger = current_account.survey_triggers.find_by(id: survey_trigger_id)
    return unless survey_trigger && survey_trigger.active? && survey_trigger.survey_id.eql?(survey_trigger_info.dig(:survey_id)) && survey_trigger.survey_info['state'].eql?(::Csat::Constants::ACTIVE)
    portal_collector = survey_trigger.portal_collector
    return unless portal_collector && portal_collector['id'].eql?(survey_trigger_info.dig(:portal_collector_id))
    {
      survey_id: survey_trigger.survey_id,
      survey_collector_id: portal_collector['id'],
      portal_content: portal_collector['portal_content'],
      button_placeholder_content: portal_collector['button_placeholder_content'],
      survey_iframe_url: Csat::SURVEY_SERV_CONFIG[:iframe_origin_url],
      region: CommonConstants::POD_REGION_MAPPINGS[PodConfig['CURRENT_REGION']]
    }
  end

  def user_list
    dropdown_menu([
      [t("ticket.myself"),filter_support_tickets_path(:requested_by => ::Ticket::TicketsFilter::REQUESTED_BY_ME), 
       ((@requested_by == ::Ticket::TicketsFilter::REQUESTED_BY_ME) ||
        (@requested_by != ::Ticket::TicketsFilter::REQUESTED_BY_ME && @requested_by != ::Ticket::TicketsFilter::REQUESTED_BY_ALL && @department_name_id_map[@requested_by].nil?))],
      [:divider],
      [:header,msp_content_change('tickets_filter.departments')],
      [t('all'), filter_support_tickets_path(:requested_by => ::Ticket::TicketsFilter::REQUESTED_BY_ALL), (@requested_by == ::Ticket::TicketsFilter::REQUESTED_BY_ALL)]
    ].concat(@department_name_id_map.map{ |key,val| [ val,
      filter_support_tickets_path(:requested_by => key),
      (@requested_by == key) || (@requested_by == ::Ticket::TicketsFilter::REQUESTED_BY_ALL) ] 
    }), get_toolbar_link_options('ticket'.freeze))
  end

  def raised_by
    if @requested_by == ::Ticket::TicketsFilter::REQUESTED_BY_ME
      (t("ticket.myself"))
    elsif @requested_by == ::Ticket::TicketsFilter::REQUESTED_BY_ALL
      (t("all"))
    else
      @department_name_id_map[@requested_by] || (t("ticket.myself"))
    end
  end

  def ticket_sorting
    # Filtering out the visible sorting fields for portal and 
    # preping them for bootstrap dropdown as and array
    vfs = visible_fields
    sort_fields = ::Ticket::TicketsFilter.sort_fields_options.map { |field|
                      [ field[0], 
                        filter_support_tickets_path(:wf_order => field[1]),
                        (field[1] == @current_wf_order) ] if vfs.include?(field[1].to_s)
                  }.push([:divider]) # Adding a divider that will show up under the sort list

    # Preping the ascending & decending orders for bootstrap dropdown as and array
    sort_order = ::Ticket::TicketsFilter.sort_order_fields_options.map{ |so| 
                      [ so[0], 
                        filter_support_tickets_path(:wf_order_type => so[1]), 
                        (so[1] == @current_wf_order_type)] 
                  } 

    # Constructing the dropdown
    dropdown_menu sort_fields.concat(sort_order), get_toolbar_link_options('ticket'.freeze)
  end

  def init_new_ticket
    @item = @ticket ||= current_account.tickets.new
    @ticket.build_ticket_body
    if current_user
      @ticket.email = current_user.email
      @ticket.requester = current_user
    end
    @ticket.workspace_id = Helpdesk::TicketField.new_ticket_workspace
    @ticket.workspace_id = params['helpdesk_ticket']['workspace_id'] if params[:action].eql?('apply_workspace')
  end

  def requested_item_details
    requested_item_ids_from_redis = get_others_redis_hash((Itil::RedisKeys::REQUEST_ITEM_SUMMARY % {:account_id => @ticket.account_id, :ticket_id => @ticket.id}))
    unless requested_item_ids_from_redis.blank?
      ids = requested_item_ids_from_redis.keys
      order_clause = Arel.sql(ActiveRecord::Base.send(:sanitize_sql_array, "field(catalog_items.id,#{ids.join(',')})"))
      current_account.catalog_items.exclude_archived_ws.active.visible.select("catalog_items.id,catalog_items.name,catalog_items.quantity_visibility,catalog_items.cost,catalog_items.cost_visibility")
        .where(id: ids).order(order_clause).each_with_object([]) do |item, arr|
        arr << {
          :name => item.name, 
          :quantity => (item.is_quantity_visible? ? requested_item_ids_from_redis[item.id.to_s] : nil),
          :requested_item_cost => (item.is_cost_visible? ? (item.cost.to_f * requested_item_ids_from_redis[item.id.to_s].to_f) : nil),
          :fields => {}
        }
      end
    else
      current_account.requested_catalog_items.exclude_archived_ws({ join_table: :item, association_name: 'catalog_items' }).includes([{item: :portal_visible_fields}, :requested_item_value])
        .where(service_request_id: @ticket.related_ticket_ids).each_with_object([]) do |req_item, arr|
          item = req_item.item
          arr << {
            :name => item.name,
            :quantity => (item.is_quantity_visible? ? req_item.quantity : nil),
            :stage => req_item.stage,
            :requested_item_cost => (item.is_cost_visible? ? (item.cost.to_f * req_item.quantity.to_f) : nil),
            :requested_item => req_item,
            :fields => item.requester_fields
          }
      end
    end
  end

  def support_ticket_tabs
    tabs =[]
    tabs << ['requested_items'.freeze, t("itil.ticket.approvals.requested_items"), @requested_items, "", "#"] if @requested_items.present?
    requested_approvals = @ticket.approvals.requested_approvals.all_approvals(current_user.id).count
    tabs << ['approval'.freeze, t("itil.ticket.approvals.approval"), 0, "icon-thumbs-up", "#", requested_approvals ] if requested_approvals > 0

    ul tabs.map{ |t|
      next if !t[4].nil? && !t[4]
      link_to( t[1].html_safe + (content_tag :span, " (#{t[2]})", :class => "#{ t[2] == 0 ? 'hide' : ''}", :id => "#{t[0]}Count").html_safe + 
        ((t[0] == "approval".freeze && t[5].present? && !@item.spam)  ? content_tag( :span, t[5], :class =>'approval_notification_count' ).html_safe : ""),
        "##{t[0]}", :id => "#{t[0]}Tab", :class => "#{t[3]}")
    }, { :class => "tabs", "data-tabs" => "tabs" }
  end

  def namespace
    :support
  end

  def self.default_visible_fields
    @_default_visible_fields ||= %w[display_id status created_at updated_at requester_name].index_with(nil)
  end
end
