# frozen_string_literal: true

class EmailConfigFilter < Wf::Filter
  include EmailConfigFilterConstants

  attr_accessor :query_hash

  def deserialize_from_params(params)
    initialize_filter_params(params)
    action_hash = filter_conditions(params)
    self.query_hash = action_hash
    action_hash.each do |filter|
      add_condition(filter['condition'], filter['operator'].to_sym, filter['value'])
    end
    return self
  end

  def initialize_filter_params(params)
    @conditions = []
  end

  def definition
    @definition ||= begin
      DEFAULT_COLUMN_NAME_BY_CONTAINER.each_with_object({}) do |(default_fld_name, container), defs|
        defs[default_fld_name] = { operator: get_op_list(container), get_op_list(container).to_sym => container, name: default_fld_name, container: container }
      end
    end
  end

  def results
    preloaded_associations = [:imap_mailbox, :smtp_mailbox]
    records = model_class.where(sql_conditions).preload(preloaded_associations)
    records.reorder(DEFAULT_ORDER).limit(PER_PAGE_LIMIT)
  end

  # @example
  # [" email_configs.active = ?  AND  (email_configs.primary_role is NULL or email_configs.primary_role = ?) ", true, false]
  def sql_conditions
    @sql_conditions ||= begin
      condition_query = String.new
      condition_values = []
      conditions.each do |condition|
        sql_condition = condition.container.sql_condition
        condition_query << ' AND ' if condition_query.size > 0
        query = sql_condition.shift
        condition_query << query
        condition_values.concat(sql_condition)
      end
      condition_values.unshift(condition_query)
    end
  end

  def filter_conditions(params)
    params[:data_hash].presence || DEFAULT_FILTER
  end

  def get_op_list(name)
    containers = Wf::Config.data_types[:itil_modules][name]
    container_klass = Wf::Config.containers[containers.first].constantize
    container_klass.operators.first
  end
end
