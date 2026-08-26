# frozen_string_literal: true
module Change::ChangeFiltersTestHelper
  include TicketFiltersTestHelper

  def get_change_filter
    @account.change_filters.my_filters(@agent, :change).last
  end

  def create_itil_filter module_type, args
    visibility = {visibility: (args[:visibility] || Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])}
    params = {:filter_name => Faker::Name.name}.merge(args.symbolize_keys!)
    wf_filter = "Itil::Filters::Custom#{module_type.capitalize}Filter".constantize.deserialize_from_params(params)
    wf_filter.visibility = visibility
    wf_filter.save
    wf_filter
  end

  def change_filter_pattern(filter, wrap_params = true)
    result_hash = get_presentable_query_hash(filter)
     filter_data = {
      id: filter.id,
      name: filter.name,
      default: false,
      visibility: filter.accessible.visibility,
      user_id: filter.accessible.user_id,
      group_id: filter.accessible.group_id,
      query_hash: result_hash[:query_hash],
      order_by: filter.data[:wf_order],
      order_type: filter.data[:wf_order_type],
      per_page: filter.data[:wf_per_page],
      created_at: filter.created_at,
      updated_at: filter.updated_at
    }
    filter_data[:meta] = result_hash[:meta] unless result_hash[:meta].blank?
    wrap_params ? { change_filter: filter_data } : filter_data
  end

  def query_hash_class
    Change::ChangeFilterQueryHash
  end

  def get_change_filter_params
    {
      name: "Sample Filter #{Time.now}",
      query_hash: [
        {condition: "created_at", operator: "is_greater_than", type: "default", value: "six_months"}
      ],
      order_by: ::Ticket::ApiTicketConstants::ORDER_BY.last,
      order_type: ::Ticket::ApiTicketConstants::ORDER_TYPE.first,
      visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
    }
  end

end