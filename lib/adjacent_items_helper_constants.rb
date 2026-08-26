# frozen_string_literal: true
module AdjacentItemsHelperConstants
  SWITCHES = {
    prev: {
      sql_operator: ">",
      list_push: "left",
      which_end: "last",
      list_index_operator: '-'
    },
    next: {
      sql_operator: "<",
      list_push: "right",
      which_end: "first",
      list_index_operator: '+'
    }
  }.freeze

  FILTER_STRATEGY = {
    ticket: {
      class: Filter::TicketEsFilter,
      default_search_filter: ::Helpdesk::Filters::CustomTicketFilter,
      get_search_filter_params: 'default_filter',
      filter_method: :ticket_filters,
      filter_cookie_key_name: 'filter_name',
      default_filter_name: 'new_and_my_open',
      model_association_name: 'tickets'
    },
    change: {
      class: Itil::ItilEsFilter,
      default_search_filter: ::Itil::Filters::CustomChangeFilter,
      get_search_filter_params: 'default_filter',
      filter_method: :change_filters,
      filter_cookie_key_name: 'changes_filter_name',
      default_filter_name: 'my_open',
      model_association_name: 'itil_changes'
    }
  }.freeze

  NO_ADJACENT_ITEMS_FLAG = -1
end
