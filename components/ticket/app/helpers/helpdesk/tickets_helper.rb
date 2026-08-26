# encoding: utf-8
module Helpdesk::TicketsHelper
  
  include Wf::HelperMethods# TODO-RAILS3 uninitialized constant Wf::HelperMethods:
  include ::Ticket::TicketsFilter
  include ::Ticket::TicketField::TicketStatus
  include Helpdesk::NoteActions
  include Integrations::AppsUtil
  include ::Ticket::TicketsHelperMethods
  include MetaHelperMethods
  include Ticket::TicketFilterMethods
  include Marketplace::ApiHelper
  include Faye::Token
  include ConversationHelperMethods
  include Itil::ApprovalHelperMethods
  include ParserUtil
  include ProjectsHelper
  include Redis::OthersRedis
  include Itil::CommonTicketMethods
  include Support::EmployeeOnboardingHelper
  
  include Helpdesk::AccessibleElements
  include Cache::Memcache::Itil::FormTemplate
  include Admin::BusinessRulesHelper
  include Itil::ConstructLookupField

  TICKETS_TAB_WHITELIST = ["#related_tickets", "#tasks", "#ci", "#activity", "#requested_items", "#approval", "#add_task", "#associations", "#alerts", "#oncall", "#impacted_services"]
  
  # :nocov:
  # After ember, this code was not used in any place, so we put it here to avoid any coverage.
  def ticket_sidebar
    tabs = [["TicketProperties", t('ticket.properties').html_safe,         "ticket"],
            ["RelatedSolutions", t('ticket.suggest_solutions').html_safe,  "related_solutions", privilege?(:view_solutions)],
            ["Scenario",         t('ticket.execute_scenario').html_safe,   "scenarios",       feature?(:scenario_automations)],
            ["RequesterInfo",    t('ticket.requestor_info').html_safe,     "requesterinfo"],
            ["Reminder",         t('to_do').html_safe,                     "todo"],
            ["Tags",             t('tag.title').html_safe,                 "tags"],
            ["Activity",         t('ticket.activities').html_safe,         "activity"]]
        
    icons = ul tabs.map{ |t| 
                next if !t[3].nil? && !t[3]
                  link_to content_tag(:span, "", :class => t[2]) + 
                          content_tag(:em, t[1]), "#"+t[0], 
                                "data-remote-load" => ( url_for({ :action => "component", 
                                                                :component => t[2], 
                                                                :id => @ticket.id }) unless (tabs.first == t) )
               }, { :class => "rtPanel", "data-tabs" => "tabs" }
               
    panels = content_tag :div, tabs.collect{ |t| 
      if(tabs.first == t)
        content_tag :div, content_tag(:div, "") ,{:class => "rtDetails tab-pane active #{t[2]}", :id => t[0], :rel => "remote", :"data-remote-url" => "/helpdesk/tickets/#{@ticket.id}/component?component=ticket"}
      else
        content_tag :div, content_tag(:div, "", :class => "loading-block sloading loading-small "), :class => "rtDetails tab-pane #{t[2]}", :id => t[0]
      end
    }.to_s.html_safe, :class => "tab-content"
               
    (icons + panels).html_safe
  end
    
  def ticket_tabs
    tabs = [
            ['Pages',     t(".conversation").html_safe, @ticket_notes.total_entries, 'btn'],
            ['Timesheet', t(".timesheet").html_safe,    timesheets_size, 'btn',
                helpdesk_ticket_time_sheets_path(@ticket), 
                feature?(:timesheets) && privilege?(:view_time_entries)
            ]
           ]
    
    ul tabs.map{ |t| 
                  next if !t[4].nil? && !t[4]
                  link_to t[1] + (content_tag :span, t[2], :class => "pill #{ t[2] == 0 ? 'hide' : ''}", :id => "#{t[0]}Count"), "##{t[0]}", "data-remote-load" => t[3], :id => "#{t[0]}Tab"
                }, { :class => "tabs ticket_tabs", "data-tabs" => "tabs" }
                
  end
  # :nocov:

  def timesheets_size
    @ticket.time_sheets.size
  end

 def nested_ticket_field_value_with_id field_value,item,field
    category_val = html_escape_nested_field_value((is_category = field.field_type.eql?"default_category") ? item.send(field[:name]) : item.field_value(field[:name]))
    picklist_obj_l1 = (is_category ? current_account.category_picklist_values.includes(:sub_picklist_values) :
      field.picklist_values).detect { |picklist| html_escape_nested_field_value(picklist.value).eql? category_val } if category_val.present?
    field.nested_levels.each do |ff|
      value = html_escape_nested_field_value(is_category ? item.send(ff[:name]) : item.field_value(ff[:name]))
      if ff[:level] == 2
        picklist_obj_l2 = picklist_obj_l1.sub_picklist_values.detect { |picklist| html_escape_nested_field_value(picklist.value).eql?(value) } if picklist_obj_l1 && value.present?
        field_value[:subcategory_val] = {picklist_id: picklist_obj_l2&.id, val: value,
            child_exist: picklist_obj_l2&.item_picklist_values.present? }
      else
        field_value[:item_val] = {val: value, picklist_id: value}
      end
    end
    field_value.merge!({category_val: {picklist_id: picklist_obj_l1&.id, val: category_val, child_exist: picklist_obj_l1&.sub_picklist_values.present?}})
  end

  def nested_ticket_field_value item,field
    field_value = {}
    return nested_ticket_field_value_with_id(field_value,item,field) if Account.current.component_pagination?
    field.nested_levels.each do |ff|
      field_value[(ff[:level] == 2) ? :subcategory_val : :item_val] = 
      (field.field_type == "default_category") ? item.send(ff[:name]) : item.field_value(ff[:name])
    end
    field_value.merge!({category_val: (field.field_type == "default_category") ? item.send(field.name) : item.field_value(field.name)})
  end

  def ml_predicted_nested_field_values item, field
    category_value = CGI.unescapeHTML(item.ml_tfs_attributes[:fields][field.name]) if item.ml_tfs_attributes.dig(:fields).dig(field.name)
    return unless category_value
    ml_tfs_fields = item.ml_tfs_attributes[:fields]
    field_value = {}
    field.nested_levels.each do |ff|
      if (ff[:level] == 2) 
        field_value[:subcategory_val] = CGI.unescapeHTML(ml_tfs_fields[ff[:name]]) if ml_tfs_fields[ff[:name]]
      elsif !field_value[:subcategory_val].nil?
        field_value[:item_val] = CGI.unescapeHTML(ml_tfs_fields[ff[:name]]) if ml_tfs_fields[ff[:name]]
      end
    end
    field_value.merge!({category_val: category_value})
  end

  def ticket_field_element(field, dom_type, attributes, pl_value_id=nil)
    if field.visible_in_view_form? && ((dom_type == "dropdown") || 
                                       (dom_type == "dropdown_blank") || 
                                       (dom_type == "nested_field"))
      object_name = "#{:helpdesk_ticket.to_s}#{ ( !field.is_default_field? ) ? '[custom_field]' : '' }"
      checkbox = check_box_tag "#{object_name}_#{field.field_name}_label", "", false, class: 'update-check-for-fields'
      #made temp - has to be overrided
      field_label = field.get_label_name(field)
      label = label_tag(object_name+"_"+field.field_name+"_label", 
                        (checkbox + field_label),
                        :rel => "inputcheckbox")
      section_class = " dynamic_sections" if field.has_sections? && field.section_dropdown?
      if dom_type.eql?("nested_field".freeze)     
        element = label + nested_field_tag(object_name, 
                                 field.field_name, 
                                 field, 
                                 {:include_blank => t('select'), 
                                  :selected => {},
                                  :pl_value_id => pl_value_id},
                                 {:class => "#{dom_type} select2", 
                                  :rel => "inputselectbox"}, 
                                 {}, 
                                 false)
      elsif field.field_type.eql?("default_department".freeze) && department_search_enabled?
        element = label + render(:partial => "/itil/departments/department_scripts", :locals => { :department => nil, :id => "#{object_name}_#{field.field_name}" })
        element += text_field(object_name, field.field_name, :class => "#{dom_type}", :value => "", :rel => "inputselectbox")
      else
        html_opts = { class: "#{dom_type} #{section_class} select2" , rel: 'inputselectbox' }
        if field.multi_select_field?
          html_opts[:multiple] = true
          options = { include_hidden: false }
          element = label + select(object_name, field.field_name, field.html_unescaped_choices, options, html_opts)
        elsif field.all_lookup_field?
          element = label + construct_lookup_field(field, object_name, field.field_name, '', nil, field.multi_lookup_field?)
        else
          element = label + select(object_name, field.field_name, field.html_unescaped_choices,
                                   { include_blank: t('select'), selected: t('select')}, html_opts)
        end
      end
      content_tag :div, element.html_safe, attributes
    else
      ""
    end
  end
  
  def sort_by_text(sort_key, order)
    help_text = [
      [ :due_by     ,   'Showing Latest Due by time'  ],
      [ :created_at ,   'Showing Tickets Date Created' ],
      [ :updated_at ,   'Showing Tickets Last Modified'],
      [ :priority   ,   'Priority',    ],
      [ :status,        'Status',      ],
    ]
  end
   
  def current_sort
    cookies[:sort] = (params[:sort] ? params[:sort] : ( (!cookies[:sort].blank?) ? cookies[:sort] : DEFAULT_SORT )).to_sym 
  end
 
  def current_sort_order 
    cookies[:sort_order] = (params[:sort_order] ? params[:sort_order] : ( (!cookies[:sort_order].blank?) ? cookies[:sort_order] : DEFAULT_SORT_ORDER )).to_sym
  end

  def cookie_sort 
     "#{current_sort} #{current_sort_order}"
  end

  def current_selector_name
    translate_selector_name(current_selector)
  end

  def context_check_box(text, checked_context, unchecked_context, selector = nil)

    checked_url = url_for(:filters => [checked_context] + (selector || current_selector))
    unchecked_url = url_for(:filters => [unchecked_context] + (selector || current_selector))

    check_box_tag(
      "#{checked_context.to_s}_#{unchecked_context.to_s}",
      1, 
      current_context == [checked_context],
      :onclick => "window.location = this.checked ? '#{checked_url}' : '#{unchecked_url}'"
    ) + content_tag(:label, text)
  end

  def search_fields
    select_tag(
      :f, 
      options_for_select(Helpdesk::Ticket::SEARCH_FIELD_OPTIONS, (params[:f] && params[:f].to_sym)), 
      :id => 'ticket-search-field')
  end

  def search_value
    o = []

    html = {:style => "display:none", :disabled => true, :class => 'search-field'} 

    o << text_field_tag(
      :v, 
      params[:v], 
      :id => 'search-default', 
      :class => 'search-field')

    o << select_tag(
      'search-source', 
      options_for_select(Helpdesk::Ticket::SOURCE_OPTIONS, params[:v].to_i), 
      html)

    o << select_tag(
      'search-urgent', 
      options_for_select({"High" => 1, "Normal" => 0}, params[:v].to_i), 
      html)

    o.join
  end

  def user_details_template(item)
    user = (item.is_a? Helpdesk::Ticket) ? item.requester :
            ((item.user.customer?) ? item.user :
              { "name" => item.reply_email_config.name, "email" => item.reply_email_config.reply_email })

    %( #{h(user['name'])} &lt;#{h(user['email'])}&gt; )
  end

  def extract_quote_from_note(note)
    unless note.full_text_html.blank?
      doc = Nokogiri::HTML(note.full_text_html)
      doc_fd_css = doc.css('div.freshdesk_quote')
      unless doc_fd_css.blank?
        # will show last 4/6 conversations
        remove_prev_quote = doc_fd_css.xpath('//div/child::*[1][name()="blockquote"]')[Helpdesk::Note.quoted_text_conv_count]
        remove_prev_quote.remove unless remove_prev_quote.blank?
      end
      doc.at_css("body").inner_html
    end
  end

  def multiple_emails_container(emails, label = "To: ")
    html = ""
    unless emails.blank?
      if emails.length < 3
        html << content_tag(:span, (label + html_escape(emails.join(", "))).html_safe)
      else
        html << content_tag(:span, (label + html_escape(emails[0,2].join(", ")) + 
                                    content_tag(:span, html_escape(', ' + emails[2,emails.length].join(", ")), :class => 'toEmailMoreContainer hide') +
                                    link_to(" #{emails.length-2} #{t('ticket_cc_email_more')}", 'javascript:showHideToEmailContainer();', :class => 'toEmailMoreLink')).html_safe)
      end
    end
    html.html_safe
  end
  
  def multiple_cc_emails_container cc_emails_hash
    html  = ""
    label = I18n.t('itil.ticket.cc')
    cc_emails_hash[:cc_emails] = cc_emails_hash.blank? ? [] : (cc_emails_hash[:tkt_cc] || cc_emails_hash[:cc_emails])
    if cc_emails_hash[:cc_emails].present? || cc_emails_hash[:dropped_cc_emails].present?
      html << (label + ccview_helper_obj(cc_emails_hash, :cc_emails).cc_agent_inline_content.html_safe ).html_safe
    end
    html
  end

  def ticket_popover_details ticket
    return "" if ticket.cc_email_hash.blank?
     if ticket.cc_email_hash[:tkt_cc].present? || ticket.cc_email_hash[:dropped_cc_emails].present?
      cc_emails_string =  ccview_helper_obj(ticket.cc_email_hash).cc_agent_hover_content
    end
    cc_array = []
    cc_array << [t('to'), form_email_strings(ticket.to_email)] if ticket.to_email.present?
    cc_array << [t('helpdesk.shared.cc'), "#{cc_emails_string}"] if cc_emails_string.present?
    cc_array.map{|c| "<dt>#{c.first} : </dt><dd>#{c.last}</dd>"}.join("")
  end

  def form_email_strings arr
    parse_to_comma_sep_emails(arr).split(",").join(",<br />")
  end

  def visible_page_numbers(options,current_page,total_pages)
    inner_window, outer_window = options[:inner_window].to_i, options[:outer_window].to_i
    window_from = current_page - inner_window
    window_to = current_page + inner_window
    
    # adjust lower or upper limit if other is out of bounds
    if window_to > total_pages
      window_from -= window_to - total_pages
      window_to = total_pages
    end
    if window_from < 1
      window_to += 1 - window_from
      window_from = 1
      window_to = total_pages if window_to > total_pages
    end
    
    visible   = (1..total_pages).to_a
    left_gap  = (2 + outer_window)...window_from
    right_gap = (window_to + 1)...(total_pages - outer_window)
    visible  -= left_gap.to_a  if left_gap.last - left_gap.first > 1
    visible  -= right_gap.to_a if right_gap.last - right_gap.first > 1

    visible
  end

  def shortcut_options(key)
    key = 'pagination.'+key
    options = "data-keybinding='#{shortcut(key)}' data-highlight='true'"
    options
  end

  def ticket_pagination_html(options,full_pagination=false)
    prev = 0
    current_page = options[:current_page]
    per_page = params[:per_page]
    no_of_pages = options[:total_pages]
    visible_pages = full_pagination ? visible_page_numbers(options,current_page,no_of_pages) : []
    tooltip = 'tooltip' if !full_pagination

    content = ""
    content << "<div class='toolbar_pagination_full'>" if full_pagination
    if current_page == 1
      content << "<span class='disabled prev_page'><i class='ficon-chevron-previous'></i>#{options[:previous_label]}</span>"
    else
      content << "<a class='prev_page #{tooltip}' href='/helpdesk/tickets?page=#{(current_page-1)}'
                      title='#{I18n.t("previous")}'
                      #{shortcut_options('previous') unless full_pagination} ><i class='ficon-chevron-previous'></i>#{options[:previous_label]}</a>"
    end
    visible_pages.each do |index|
      # detect gaps:
      content << '<span class="gap">&hellip;</span>' if prev and index > prev + 1
      prev = index
      if( index == current_page )
        content << "<span class='current'>#{index}</span>"
      else
        content << "<a href='/helpdesk/tickets?page=#{index}' rel='next'>#{index}</a>"
      end
    end
    if current_page == no_of_pages
      content << "<span class='disabled next_page'>#{options[:next_label]}<i class='ficon-chevron-next'></i></span>"
    else
      content << "<a class='next_page #{tooltip}' href='/helpdesk/tickets?page=#{(current_page+1)}'
                      rel='next' title='#{I18n.t("next")}'
                      #{shortcut_options('next') unless full_pagination} >#{options[:next_label]}<i class='ficon-chevron-next'></i></a>"
    end
    content << "</div>" if full_pagination
    content
  end

  def faye_auth_params
    @data = @data || {
      :userId      => current_user.id,
      :name       => current_user.name,
      :accountId   => current_account.id,
      :domainName  => current_account.full_domain,
      :auth        => generate_hmac_token(current_user),
      :secure      => current_account.ssl_enabled? 
    }.to_json.html_safe
  end

  def socket_auth_params(connection)
    aes = OpenSSL::Cipher.new('aes-256-cbc')
    aes.encrypt
    aes.key = Digest::SHA256.digest(NodeConfig[connection]["key"]) 
    aes.iv  = NodeConfig[connection]["iv"]

    account_data = {
      :account_id => current_user.account_id, 
      :user_id    => current_user.id
    }.to_json
    encoded_data = Base64.encode64(aes.update(account_data)+ aes.final)
    return {:data => encoded_data}.to_json.html_safe
  end

  def agentcollision_socket_host
    "#{request.protocol}#{NodeConfig["socket_host"]}"
  end

  def autorefresh_alb_socket_host
    "#{request.protocol}#{NodeConfig["socket_autorefresh_host_new"]}"
  end

  def auto_refresh_channel
    Faye::AutoRefresh.channel(current_account)
  end

  def agent_collision_index_channel
    Faye::AgentCollision.channel(current_account);
  end

  def agent_collision_ticket_view_channel(ticket_id)
    Faye::AgentCollision.ticket_view_channel(current_account,ticket_id)
  end

  def agent_collision_ticket_reply_channel(ticket_id)
    Faye::AgentCollision.ticket_replying_channel(current_account,ticket_id)
  end

  def agent_collision_ticket_channel(ticket_id)
    Faye::AgentCollision.ticket_channel(current_account,ticket_id)
  end


  def agentcollision_host
    "#{request.protocol}#{NodeConfig["agentcollision_host"]}"
  end

  def agentcollision_server
    "#{request.protocol}#{NodeConfig["agentcollision_server"]}"
  end

  def autorefresh_host
    "#{request.protocol}#{NodeConfig["autorefresh_host"]}"
  end

  def autorefresh_server
    "#{request.protocol}#{NodeConfig["autorefresh_server"]}"
  end

  def load_sticky
    render("helpdesk/tickets/show/itil_sticky")
  end

  def itil_ticket_tabs
    render("ticket_tab_list")
  end

  def ci_fields(ticket_form)
    if current_account.ham_enabled? && privilege?(:view_ci)
      fields = "<li class='add_ci' data-field-section='config_item_ids'>"
      fields << eval("ticket_form.fields_for :cmdb_requests_attributes do |ticket_request|
                  ticket_request.hidden_field :item_ids, 'data-domhelper-name' => 'associate-asset'
                end")
      fields << render(:partial => "itil/shared/list_cmdb_items")
      fields << "</li>"
      fields.html_safe
    end
  end

  def itil_ticket_filters
    ticket_filters = content_tag(:li, link_to( t("ticket_filters.all"), "/helpdesk/tickets/filter/all_tickets" ) )
    ticket_filters.concat( content_tag(:li, link_to( t("ticket_filters.incident"), "/helpdesk/tickets/filter/incidents" ) ) )
    ticket_filters.concat( content_tag(:li, link_to( t("ticket_filters.service_request"), "/helpdesk/tickets/filter/service_requests" ) ) )

    content_tag(:ul, ticket_filters, :class => "itil_filter" )
  end

  def default_hidden_fields
    ["default_source", "default_ticket_type"]
  end
  
  def show_resolution_hrs(ticket)
    # show resolutions hours for resolved & closed tickets created after SLA calc fix - #7359
    if !ticket.active? && ticket.created_at > "2015-10-10".to_date && ticket.import_id.nil?
      content_tag(:div, content_tag(:span, content_tag(:span, "#{t('ticket.resolution_hours')} : #{resolution_hours_in_words(ticket)}"), 
        :id => "res-time-in-words", :title => "#{t('ticket.resolution_hours_tooltip')}", :class=>"icon-clock tooltip"), :class => "item-summery")
    end
  end

  def request_item_button
    link_to(t('catalog.service_request.request_item'), catalog_request_items_path, :title => "#{t("catalog.service_request.request_item")}", 
      "data-target" => "#new_service_request", :rel => "freshdialog", :id => "request_item_btn", 
      "data-template-body" => "<div class='modal-body' id='new_service_request-content'><div class='sloading loading-small loading-block'></div></div>",
      "data-template-footer" => "<div class='modal-footer' id='service_catalog-dialog-footer'></div>",
      "data-submit-loading" => I18n.t("portalcss.please_wait"), :class => "btn btn-primary"
    ) if current_account.features_included?(:service_catalog)
  end

  def alert_notifications_status
    $redis_alerts.get(Itil::RedisKeys::SNOOZE_ALERT_NOTIFICATIONS%{:account_id => current_account.id, :ticket_id => @ticket.id}) ? 0 : 1 if (@ticket.alert? && @ticket.created_at > 24.hours.ago && !@ticket.resolved? && !@ticket.closed?)
  end

  

  def to_event_data_scenario(va_rule)
    rule_info = {
      name: va_rule.name,
      description: va_rule.description,
      id: va_rule.id,
      activities: RuleEngine::Action.activities
    }.to_json
  end

  def ticket_new_path
    new_helpdesk_ticket_path
  end

  def render_office365_app
    output = ""
    app_name = Integrations::Constants::APP_NAMES[:office365]
    installed_app = current_account.installed_app_data(:office365)
    if installed_app && installed_app.configs_allow_schedule_meeting
      output << %(<div id="#{app_name}" class='requester_tab'>)
      integrated_resource = @ticket.integrated_resources.find_by(installed_application_id: installed_app.id)
      @liquid_objects = {"ticket" => @ticket, "requester" => @ticket.requester, "integrated_resource" => integrated_resource}
      widget_code = get_app_widget_script(app_name, "#{app_name}_widget", @liquid_objects)
      output << Liquid::Template.parse(widget_code).render
      output << %(</div>)
    end
    output.html_safe
  end

  def get_field_label(c_hash)
    if c_hash[:f_type] == :default
      t("filter_options.#{(msp_enabled? && c_hash[:name].eql?('department')) ? 'company' : c_hash[:label]}", default: c_hash[:label])
    else
      c_hash[:ff_name].eql?('category') ? t("filter_options.#{c_hash[:ff_name].downcase}") : c_hash[:name]
    end
  end

  # ITIL Related Methods ends here
  
  def ticket_overlay_data(ticket, latest_note)
    if latest_note
      action_msg = latest_note.fwd_email? ? 'helpdesk.tickets.overlay_fwd_time' : (latest_note.note? ? 'helpdesk.tickets.overlay_note_time' : 'helpdesk.tickets.overlay_reply_time')
      message = h(truncate(latest_note.body, { :length => 150, :omission => "..." }))
    else
      action_msg = 'helpdesk.tickets.overlay_reported_time'
      message = ticket.description.blank? ? content_tag(:div, t('helpdesk.tickets.no_description'), class: "nodesc") : h(truncate(ticket.description, { :length => 350, :omission => "..." }))
    end
    [action_msg, message]
  end

  def collab_i18n_text # team huddle related texts to be used in collaboration_ui.js
    text = {
        :'collaboration.invited_notification' => t('collaboration.invited_notification'),
        :'collaboration.added_to' => t('collaboration.added_to'),
        :'collaboration.reply' => t('collaboration.reply'),
        :'collaboration.first_mention' => t('collaboration.first_mention'),
        :'collaboration.nth_mention' => t('collaboration.nth_mention'),
        :'collaboration.nth_mention_multi_users' => t('collaboration.nth_mention_multi_users'),
        :'collaboration.error.network_err' => t('collaboration.error.network_err'),
        :'collaboration.error.size_exceeded' => t('collaboration.error.size_exceeded'),
        :'collaboration.error.wrong_file_format' => t('collaboration.error.wrong_file_format'),
        :'collaboration.error.unexpected' => t('collaboration.error.unexpected'),
        :'collaboration.error.highlight_missing' => t('collaboration.error.highlight_missing'),
        :'collaboration.error.send_failed' => t('collaboration.error.send_failed'),
        :'collaboration.disable_collab_info.huddle_max_out' => t("collaboration.disable_collab_info.huddle_max_out"),
        :'collaboration.disable_collab_info.huddle_closed' => t('collaboration.disable_collab_info.huddle_closed'),
        :'collaboration.disable_collab_info.no_internet' => t('collaboration.disable_collab_info.no_internet'),
        :'collaboration.new_message' => t('collaboration.new_message'),
        :'collaboration.new_messages' => t('collaboration.new_messages'),
        :'collaboration.all_huddle_members' => t('collaboration.all_huddle_members'),
        :'collaboration.uploading' => t('collaboration.uploading'),
        :'collaboration.send' => t('collaboration.send'),
        :'collaboration.highlight_mode_on' => t('collaboration.highlight_mode_on'),
        :'collaboration.highlight_mode_off' => t('collaboration.highlight_mode_off'),
        :'collaboration.download' => t('collaboration.download'),
        :'collaboration.collab_max_out_info' => t('collaboration.collab_max_out_info'),
        :'collaboration.collab_deleted_user' => t('collaboration.collab_deleted_user'),
        :'collaboration.me' => t('collaboration.me')
    }
    text.to_json.html_safe
  end
  
  def get_ticket_template_source(template)
    active_src = Helpdesk::TicketSource.active_sources_key_by_name.keys
    template_src = template.template_data.dig("source").to_i
    active_src.include?(template_src) ? template_src : active_src.first
  end

  def bot_credentials
    log_detail if bot.nil? && rts_supported_plan?
    {
      rts_token: bot ? rts_token : '',
      rts_account_id: bot ? bot.rts_account_id : 0,
      ext_client_id: current_account.id,
      user_token: (current_user ? current_user.user_token : nil),
      rts_url: ConvUiConfig['rts_url']
    }
  end

  private 

  # For single and double quotes, escape is not required
  # Ember flows causing issue when comparing nested field value
  def html_escape_nested_field_value(value)
    value = html_escape_once(value)
    value.gsub!(TEXT_HTML_MAPPING["\'"], "'")
    value.gsub!(TEXT_HTML_MAPPING["\""], '"')
    value
  end

    def bot
      @bot ||= current_account.chatbot_setting
    end

    def rts_supported_plan?
      !(current_account.subscription.free? || current_account.subscription.suspended?)
    end

    def rts_token
      JWT.encode(rts_auth_detail, bot.rts_key)
    end

    def rts_auth_detail
      {
        accId: bot.rts_account_id,
        userId: current_user.id.to_s,
        exp: (Time.now + 7.days).to_i.to_s,  # must be in sec
        credentials: auth_credential
      }
    end

    def auth_credential
      [{
        resource: "*",
        perms: %w(subscribe channel_who),
        expire: ((Time.now + 7.days).to_f * 1000).to_i.to_s # must be in milli_sec
      }]
    end

    def log_detail
      Rails.logger.error "RTS account is not enabled for this account: #{current_account.id}"
    end

    def ccview_helper_obj cc_emails_hash, cc_key = :tkt_cc
      @cc_view_helper ||= CcViewHelper.new(nil, cc_emails_hash[cc_key], cc_emails_hash[:dropped_cc_emails])
    end

    def resolution_hours_in_words(ticket)
      hh,mm,ss = ticket.resolution_time_bhrs.split(":").map(&:to_i)
      return t('ticket.resolution_hours_immediately') if hh < 1 && mm < 1
      time_string = hh > 0 ? "#{hh}hr#{hh>1 ? 's':''} " : ""
      time_string += "#{mm}min#{mm>1 ? 's':''}" if mm > 0
      time_string
    end
end