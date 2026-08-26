# frozen_string_literal: true

class Helpdesk::Filters::CustomArchivedTicketFilter < Helpdesk::Filters::CustomTicketFilter

  MODEL_NAME = "Helpdesk::ArchivedDB::Ticket"

  def deserialize_from_params(params)
    super(params)

    # whitelisting the assciations for archival list view
    @preload_associations &= [:responder_fetch_selected_only, {requester_only_fetch_name: :avatar}, :group, :department, :itil_ticket]
    if @preload_associations.include?(:itil_ticket)
      @preload_associations.delete(:itil_ticket)
      @preload_associations << {itil_ticket: [:ticket]}
    end

    return self
  end

  def results
    Sharding.run_on_replica do
      @results ||= begin
        all_conditions = sql_conditions

        suggested_index = get_optimized_index(all_conditions)
        select_str = 'ticket_archived_data.*'

        @preload_associations = [:ticket_states, :ticket_status, :responder, :requester_only_fetch_name] if @preload_associations.blank?
        if suggested_index
          recs = model_class.select(select_str).use_index(suggested_index).where(all_conditions).preload(@preload_associations)
        else
          recs = model_class.select(select_str).where(all_conditions).preload(@preload_associations)
        end

        recs = order_and_paginate_records(recs)
        recs.wf_filter = self
        recs
      end
    end
  end

  private

  def get_optimized_index(all_conditions)
    if Account.current.force_archived_index? # select optimized index for flag enabled accounts
      # Current scope holds privilege conditions for the group and agent scoped agents as a string.
      # For normal agent current scope holds, Account id bind param details
      priv_cond = model_class.current_scope.where_clause.safe_send(:predicates).select { |x| x.is_a?(String) }.join(" ")
      where_columns = get_columns_of_where("#{all_conditions[0]} #{priv_cond}", model_class.table_name)
      index = find_optimized_index(model_class.table_name, account_id, where_columns, order) if where_columns.present?
    end
    index
  end

  def order_and_paginate_records(recs)
    recs = recs.order(order_clause)
    recs = recs.paginate(page: ((page.to_i < 1) ? 1 : page), per_page: per_page, total_entries: count_without_query) unless @using_pagy
    recs
  end
end
