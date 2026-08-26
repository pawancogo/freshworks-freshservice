# frozen_string_literal: true
class Itil::Filters::DomainFilter < Wf::Filter
  xss_sanitize only: [:name, :type, :model_class_name], plain_sanitizer: [:name, :type, :model_class_name]
  MODEL_NAME = 'Itil::Domain'
  DEFAULT_FILTER_COLUMNS = {domain_source: {container: :dropdown}}.freeze

  def deserialize_from_params(params)
    @conditions = []
    @base_table = MODEL_NAME.constantize

    self.model_class_name = MODEL_NAME
    @order_type = params[:order_type]
    @order_by = params[:order_by]
    self.name = params[:filter].to_s.strip unless params[:filter].blank?
    action_hash = params[:filter]
    action_hash.each do |filter|
      add_condition(filter['condition'], filter['operator'].to_sym, filter['value'])
    end
    self
  end

  def results
    @order_clause = { ActiveRecord::Base.send(:sanitize_sql_array, "#{table_name}.#{@order_by}") => @order_type }
    @results ||= begin
                   handle_empty_filter!
                   Itil::Domain.where(ActiveRecord::Base.send(:sanitize_sql_array, sql_conditions)).order(@order_clause)
                 end
  end

  def definition
    @definition ||= begin
                      defs = {}
                      DEFAULT_FILTER_COLUMNS.each do |field, field_info|
                        defs[field] = Hash[*get_all_operators_for(field_info[:container]).map { |op| [op, field_info[:container]] }.flatten]
                      end
                      defs
                    end
  end

  def get_all_operators_for(container)
    containers = Wf::Config.data_types[:domain_filters][container]
    container_klass = Wf::Config.containers[containers.first].constantize
    container_klass.operators
  end
end
