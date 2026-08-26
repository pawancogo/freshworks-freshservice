# frozen_string_literal: true
module TpcrExportMethods
  CONDITIONS = {
    release: {
      completed_at: Itil::ReleaseConstants::COMPLETED
    },
    change: {
      closed_at: Itil::ChangeConstants::CLOSED
    },
    ticket: {
      resolved_at: Ticket::ApiTicketConstants::RESOLVED,
      closed_at: Ticket::ApiTicketConstants::CLOSED
    }
  }

  private

  # conditions util methods
  def add_state_filter_conditions(state_filter)
    conditions = send("#{state_filter}_conditions")
    add_conditions(conditions)
    export_params[:wf_order] = export_sort_by
    export_params[:wf_order_type] = ApiSearchConstants::EXPORT_SORT_DIRECTION
  end

  def export_sort_by
    ApiSearchConstants::EXPORT_SORT_BY
  end

  def add_batch_conditions(batch_itr)
    prev_last_item = item_data(100, 100).last
    remove_batch_condition if batch_itr > 2
    conditions = [{ 'condition' => 'display_id', 'operator' => 'is_greater_than_or_equal', 'value' => prev_last_item.display_id + 1, 'batch_condition' => true }]
    add_conditions(conditions)
  end

  def remove_batch_condition
    if advanced_batch_condition?
      export_params[:advanced_data_hash]['all'].pop
    elsif basic_batch_condition?
      export_params[:data_hash].pop
    end
  end

  def advanced_batch_condition?
    export_params[:advanced_data_hash].present? && export_params[:advanced_data_hash]['all'].present? && export_params[:advanced_data_hash]['all'].last['batch_condition']
  end

  def basic_batch_condition?
    export_params[:data_hash].last['batch_condition']
  end

  def add_conditions(conditions)
    if export_params[:advanced_data_hash].present?
      add_advanced_conditions(conditions)
    elsif export_params[:data_hash].present? && !export_params[:data_hash].eql?('[]')
      export_params[:data_hash] = export_params[:data_hash] + conditions
    else
      export_params[:data_hash] = conditions
    end
  end

  def add_advanced_conditions(conditions)
    export_params[:advanced_data_hash]['all'] = (export_params[:advanced_data_hash]['all'] || []) + conditions
  end

  def created_at_conditions
    [get_date_range_condition('created_at')]
  end

  # Release specific conditions
  def completed_at_conditions
    status_condition = { 'condition' => 'status', 'operator' => 'is_in', 'value' => [CONDITIONS[@export_type.to_sym][:completed_at]], 'ff_name' => 'default' }
    [get_date_range_condition('completed_date'), status_condition]
  end

  def closed_at_conditions
    status_condition = { "condition" => "status", "operator" => "is_in", "value" => [CONDITIONS[@export_type.to_sym][:closed_at]], "ff_name" => "default" }
    [get_date_range_condition('closed_date'), status_condition]
  end

  # Ticket specific conditions
  def resolved_at_conditions
    status_condition = { "condition" => "status", "operator" => "is_in", "value" => [CONDITIONS[@export_type.to_sym][:resolved_at], CONDITIONS[@export_type.to_sym][:closed_at]], "ff_name" => "default" }
    [get_date_range_condition('resolved_date'), status_condition]
  end

  def get_date_range_condition(condition_name)
    date_value = "#{Time.zone.parse(export_params[:start_date]).strftime('%d %b %Y')} - #{Time.zone.parse(export_params[:end_date]).strftime('%d %b %Y')}"
    { 'condition' => condition_name, 'operator' => 'is_in_the_range', 'value' => date_value, 'ff_name' => 'default' }
  end

  # batch util methods
  def last_batch_pages(total_items_count)
    ((total_items_count % batch_size_limit) / export_params[:per_page]).to_i + (find_iteration((total_items_count % batch_size_limit), export_params[:per_page]) ? 0 : 1)
  end

  def find_iteration(items_count, size_limit)
    ((items_count % size_limit) == 0 ) ? true : false
  end

  def batch_size_limit
    DataExport::TPCR_EXPORT_DATA_SPLIT_LIMIT
  end
end
