module Ticket::TicketsFilter
  include TicketConstants
  include ::Ticket::TicketField::TicketStatus

  REQUESTED_BY_ALL = -1
  
  REQUESTED_BY_ME = 0
  
  DEFAULT_FILTER = "new_and_my_open"

  CUSTOMER_FILTERS = %w( all open_or_pending resolved_or_closed  ticket_shared_with_me )

  SHARED_WITH_ME_FILTER = 'ticket_shared_with_me'

  CUSTOMER_ORDER_BY = [:created_at, :updated_at]

  SELECTORS = [
    [:new_and_my_open,  'new_and_my_open', [:visible]  ],
    [:my_open,          'my_open', [:visible, :responded_by, :open]  ],
    [:my_resolved,      'my_resolved', [:visible, :responded_by, :resolved] ],
    [:my_closed,        'my_closed', [:visible, :responded_by, :closed]  ],
    [:my_due_today,     'my_due_today', [:visible, :responded_by, :due_today]  ],
    [:my_overdue,       'my_overdue', [:visible, :responded_by, :overdue]  ],
    [:my_on_hold,       'my_on_hold', [:visible, :responded_by, :on_hold]  ],
    [:monitored_by,     'monitored_by', [:visible]  ],
    [:my_all,           'my_all', [:visible, :responded_by]  ],
    
    [:my_groups_open,    'my_groups_open', [:visible, :my_groups, :open] ],
    [:my_groups_new,     'my_groups_new', [:visible, :my_groups, :new] ],
    [:my_groups_pending, 'my_groups_pending', [:visible, :my_groups, :on_hold] ],
    [:my_groups_all,     'my_groups_all', [:visible, :my_groups] ],
    
    [:untitled_view,    'unsaved_view', [:visible] ],
    [:new,              'new', [:visible]  ],
    [:open,             'open', [:visible]  ],
    #[:new_and_open,     "New & Open Tickets", [:visible]  ],
    [:resolved,         'resolved', [:visible]  ],
    [:closed,           'closed', [:visible]  ],
    [:due_today,        'due_today', [:visible]  ],
    [:overdue,          'overdue', [:visible]  ],
    [:fr_overdue,       'fr_overdue', [:visible]  ],
    [:on_hold,          'on_hold', [:visible]  ],
    [:all,              'all_tickets', [:visible]  ],
    
    [:unresolved,       'All Unresolved Tickets', [:visible]  ],
    [:spam,             'spam'],
    [:deleted,          'trash'],
    [:tags  ,           'tags'],
    [:twitter  ,        'tickets_twitter'],
    [:mobihelp  ,       'mobihelp'],
  ]

  JOINS = {
    :overdue => "INNER JOIN helpdesk_ticket_statuses ON 
          helpdesk_tickets.account_id = helpdesk_ticket_statuses.account_id AND 
          helpdesk_tickets.status = helpdesk_ticket_statuses.status_id",
    :due_today => "INNER JOIN helpdesk_ticket_statuses ON 
          helpdesk_tickets.account_id = helpdesk_ticket_statuses.account_id AND 
          helpdesk_tickets.status = helpdesk_ticket_statuses.status_id",
    fr_overdue: "INNER JOIN helpdesk_ticket_states ON
          helpdesk_tickets.account_id = helpdesk_ticket_states.account_id
          AND helpdesk_tickets.id = helpdesk_ticket_states.ticket_id
          INNER JOIN helpdesk_ticket_statuses ON
          helpdesk_tickets.account_id = helpdesk_ticket_statuses.account_id AND
          helpdesk_tickets.status = helpdesk_ticket_statuses.status_id"
  }
  
  ADDITIONAL_FILTERS = Hash[SELECTORS.map{ |v| [v[0], v[2]] }]

  SELECTOR_NAMES = Hash[SELECTORS.map{ |v| [v[0], v[1]] }]
  def self.selector_names
    SELECTORS.map { |i| [i[0], I18n.t("helpdesk.tickets.views.#{i[1]}")] }
  end

  def translate_selector_name(selector)
    I18n.t("helpdesk.tickets.views.#{SELECTOR_NAMES[selector]}")
  end
  
  SEARCH_FIELDS = [
    [ :display_id,    'Ticket ID'           ],
    [ :subject,       'Subject'             ],
    [ :description,   'Ticket Description'  ],
    [ :source,        'Source of Ticket'    ]
  ]

  SEARCH_FIELD_OPTIONS = SEARCH_FIELDS.map { |i| [i[1], i[0]] }

  DEFAULT_SORT        = :created_at
  DEFAULT_SORT_ORDER  = :desc
  DEFAULT_PORTAL_SORT = :created_at
  DEFAULT_PORTAL_SORT_ORDER = :desc

  SORT_FIELDS = [
    [ :due_by     , "due_by"        ],
    [ :created_at , "date_created"  ],
    [ :updated_at , "last_modified" ],
    [ :priority   , "priority"      ],
    [ :status     , "status"        ]
  ]

   SORT_FIELDS_V2 = [
      [ :subject                 , 'subject'                 ],
      [ :requester_name          , 'requester_name'          ],
      [ :due_by                  , 'due_by'                  ],
      [ :status                  , 'status'                  ],
      [ :priority                , 'priority'                ],
      [ :department_name         , 'department_name'         ],
      [ :source_name             , 'source'                  ],
      [ :impact                  , 'impact'                  ],
      [ :urgency                 , 'urgency'                 ],
      [ :category                , 'category'                ],
      [ :sub_category            , 'sub_category'            ],
      [ :item_category           , 'item_category'           ],
      [ :requester_location_name , 'requester_location_name' ],
      [ :created_at              , 'created_at'              ],
      [ :updated_at              , 'updated_at'              ],
      [ :closed_date             , 'closed_date'             ],
      [ :requester_vip           , 'requester_vip'           ],
      [ :resolved_date           , 'resolved_date'           ],
      [ :created_by_user_name    , 'created_by_user_name'    ],
      [ :ticket_category         , 'ticket_category'         ],
      [ :xla_score               , 'xla_score'               ]
    ]

  def self.fetch_sort_options(context = Account.current)
    options = sort_fields_options_v2(context).map(&:last).map(&:to_s) + custom_field_sort_options(context)
    return options unless Account.current.workload_management_enabled?
    options | %w(planned_start_date planned_end_date)
  end

  def self.sort_fields_options(context = Account.current)
    sort_fields = SORT_FIELDS.clone
    if Account.current && Account.current.features_included?(:sort_by_customer_response)
      sort_fields << [ :requester_responded_at, "requester_responded_at"]
    end      
    field_custom_label = Helpdesk::TicketField.customised_labels_for_default_fields(context)
    sort_fields.map { |i| [field_custom_label[i[0]] || I18n.t("tickets_filter.sort_fields.#{i[1]}") , i[0]] }
  end

  # Used for ticket_filters
  def self.sort_fields_options_v2(context = Account.current)
    sort_fields = SORT_FIELDS_V2.clone
    field_custom_label = Helpdesk::TicketField.customised_labels_for_default_fields(context)
    sort_fields.map { |i| [field_custom_label[i[0]] || I18n.t("tickets_filter.sort_fields.#{i[1]}") , i[0]] }
  end

  # Used for ticket_filters
  def self.custom_field_sort_options(context = Account.current)
    custom_fields = []
    context.safe_send('all_ticket_custom_fields_grouped_by_state')[Helpdesk::TicketField::FIELD_STATES[:active]].select { |field| !field.is_default_field? && ::Ticket::ApiTicketConstants::SORTABLE_CUSTOM_FIELDS_TYPES.include?(field.field_type.to_sym) }.each do |field|
      option = (field.field_type.eql?('custom_lookup') ? field.prefered_ff_col.sub("bigint", "string") : (field.column_name || field.prefered_ff_col))
      option = option.sub('gf_int_', 'gf_int').sub('gf_decimal_', 'gf_decimal') if %w(custom_number custom_decimal).include?(field.field_type) && option.starts_with?('gf_')
      custom_fields << option
    end
    custom_fields
  end

  # SORT_FIELD_OPTIONS = SORT_FIELDS.map { |i| [i[1], i[0]] }
  SORT_SQL_BY_KEY    = Hash[SORT_FIELDS.map { |i| [i[0], i[0]] }]

  SORT_ORDER_FIELDS = [
    [ :asc     , "asc"   ],
    [ :desc    , "desc"  ]
  ]

  SORT_ORDER_FIELDS_BY_KEY  = Hash[SORT_ORDER_FIELDS.map { |i| [i[0], i[0]] }]
  # SORT_ORDER_FIELDS_OPTIONS = SORT_ORDER_FIELDS.map { |i| [i[1], i[0]] }
  def self.sort_order_fields_options
    SORT_ORDER_FIELDS.map { |i| [I18n.t("tickets_filter.sort_fields.#{i[1]}"), i[0]] }
  end

  DEFAULT_VISIBLE_FILTERS = %w( new_and_my_open unresolved all_tickets monitored_by spam deleted requested_by_me ticket_shared_with_me archived_tickets)

  # My Dashboard adds these filters in the seed dashboard though it is not visible in widget configuration.
  MY_DASHBOARD_HIDDEN_FILTERS = %w(overdue due_today open on_hold new fr_overdue)

  TICKET_FILTERS_VALIDATE = [DEFAULT_VISIBLE_FILTERS.map(&:to_sym), ADDITIONAL_FILTERS.keys, :alerts].flatten

  def self.default_views
    default_visible_filters.map do |i| {
      id: i,
      name: I18n.t("helpdesk.tickets.views.#{i}"),
      default: true
    } unless i.eql?('archived_tickets') && !Account.current.ticket_archival? end.compact
  end

  def self.default_dashboard_hidden_views
    MY_DASHBOARD_HIDDEN_FILTERS.map { |i| { id: i, name: I18n.t("helpdesk.tickets.views.#{i}"), default: true, hidden: true } }
  end

  def self.default_and_featured_views
    filter_views = default_views
    filter_views.insert(1, { id: "ml_predicted".freeze, name: I18n.t("helpdesk.tickets.views.ml_predicted".freeze), default: true }) if Account.current.tfs_enabled?
    filter_views.insert(3, { id: "alerts".freeze, name: I18n.t("ticket_filters.alert".freeze), default: true }) if Account.current.has_alert_ticket_type?
    # for non-esm we want major incident view to be present just after the incidents view
    ticket_filter_index = filter_views.find_index { |view| view[:id] == "incidents" }
    filter_views.push({ id: "can_respond_to".freeze, name: I18n.t("ticket_filters.can_respond_to".freeze), default: true }) if Account.current.oncall_scheduling_enabled? # OCS responder_groups
    filter_views
  end

  def self.default_views_without_spam_delete
    default_visible_filters.map do |i| {
      id: i,
      name: I18n.t("helpdesk.tickets.views.#{i}"),
      default: true
    } unless i.eql?('deleted') || i.eql?('spam') || i.eql?('archived_tickets') end.compact
  end

  def self.customer_filters_view
    filter_arr = CUSTOMER_FILTERS.map do |i|
      { id: i, name: I18n.t("helpdesk.tickets.views.#{i}"), default: true }
    end
    filter_arr.compact
  end

  def self.customer_order_by
    order_by = CUSTOMER_ORDER_BY.each_with_object([]) do |field, arr|
      arr << { id: field, name:  I18n.t("tickets_filter.sort_fields.#{field}") }
    end
    # can be moved to blueprint on need basis
    Helpdesk::TicketField.portal_sort_fields.each do |field|
      order_by << { id: field.name, name: field.translated_label_in_portal }
    end
    order_by
  end

  def self.filter_records(filter, user = nil, scope = nil)
    to_ret = (scope ||= default_scope)
    
    conditions = load_conditions(user,filter)
    if user && filter == :monitored_by
      to_ret = user.subscribed_tickets.where( { spam: false, deleted: false } )
    elsif user && filter == :ticket_shared_with_me
      to_ret = user.shared_tickets.where( { spam: false, deleted: false } )
    else
      to_ret = to_ret.where(conditions[filter]) unless conditions[filter].nil?
    end
    
    ADDITIONAL_FILTERS[filter].each do |af|
      to_ret = to_ret.where(conditions[af])
    end unless ADDITIONAL_FILTERS[filter].nil?
    join = JOINS[filter]
    to_ret = to_ret.joins(join) if join
    to_ret
  end

  def self.default_scope
    eval "Helpdesk::Ticket"
  end

  def self.search(scope, field, value)
    return scope unless (field && value)

    loose_match = ["#{field} like ?", "%#{value}%"]
    exact_match = {field => value}

    conditions = case field.to_sym
      when :subject
        loose_match
      when :display_id
        exact_match
      when :description
        loose_match
      when :status
        exact_match
      when :urgent
        exact_match
      when :source
        exact_match
    end

    # Protect us from SQL injection in the 'field' param
    return scope unless conditions

    scope.where(conditions)
  end

  def self.default_visible_filters
    DEFAULT_VISIBLE_FILTERS
  end
  
  protected
    def self.load_conditions(user,filter)
      group_ids = user.agent_groups.pluck(:group_id) if filter.nil? || filter.eql?(:my_groups)
      group_ids = [-1] if group_ids.nil? || group_ids.empty? #The whole group thing is a hack till new views come..
      onhold_statuses = (Account.current || user.account).onhold_and_closed_statuses_from_cache.delete_if {|i| i == RESOLVED || i == CLOSED}
      
      {
        :spam         =>    { :spam => true, :deleted => false },
        :deleted      =>    { :deleted => true },
        :visible      =>    { :deleted => false, :spam => false },
        :responded_by =>    { :responder_id => (user && user.id) || -1 },
        :my_groups    =>    { :group_id => group_ids },
        
        :new_and_my_open  => ["status = ? and (responder_id is NULL or responder_id = ?)", OPEN, user.id],
        
        :new              => ["status = ? and responder_id is NULL", OPEN],
        :open             => ["status = ?", OPEN],
        :resolved         => ["status = ?", RESOLVED],
        :closed           => ["status = ?", CLOSED],
        :due_today        => ["due_by >= ? and due_by <= ? 
                                AND helpdesk_ticket_statuses.stop_sla_timer IS FALSE 
                                AND helpdesk_ticket_statuses.deleted IS FALSE", 
                                Time.zone.now.beginning_of_day.to_fs(:db), Time.zone.now.end_of_day.to_fs(:db)],
        :overdue          => ["due_by <= ? AND helpdesk_ticket_statuses.stop_sla_timer IS FALSE 
                                AND helpdesk_ticket_statuses.deleted IS FALSE", Time.zone.now.to_fs(:db)],
        :pending          => ["status = ?", PENDING],
        :on_hold          => ["status in (?)", onhold_statuses],
        :twitter          => ["source = ?", SOURCE_KEYS_BY_TOKEN[:twitter]],
        :mobihelp          => ["source = ?", TicketConstants::SOURCE_KEYS_BY_TOKEN[:mobihelp]],
        :open_or_pending  => ["status not in (?, ?) and helpdesk_tickets.deleted=? and spam=?" , RESOLVED, CLOSED , false, false],
        :resolved_or_closed  => ["status in (?, ?) and helpdesk_tickets.deleted=?" , RESOLVED, CLOSED,false],
        fr_overdue: ["(helpdesk_ticket_statuses.stop_sla_timer IS FALSE AND
                          helpdesk_ticket_statuses.deleted IS FALSE) AND frDueBy < ? AND
                          (helpdesk_ticket_states.first_response_time IS NULL OR
                          helpdesk_ticket_states.first_response_time > frDueBy)", Time.zone.now.to_fs(:db)]
      }
    end
end
