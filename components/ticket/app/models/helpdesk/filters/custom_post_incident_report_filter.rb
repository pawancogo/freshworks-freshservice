# frozen_string_literal: true
module Helpdesk
  module Filters
    class CustomPostIncidentReportFilter < Wf::Filter
      include Helpdesk::Filters::CustomPostIncidentReportFilterMethods

      attr_accessor :query_hash

      def self.workspace_condition
        { 'condition' => 'workspace_id', 'operator' => 'is_in', 'value' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s], 'ff_name' => 'default', 'type' => 'default' }
      end

      def self.created_at_condition(time_value)
        { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'value' => time_value, 'ff_name' => 'default', 'type' => 'default' }
      end

      PIR_DEFAULT_FILTERS = {
        'all_reports' => [created_at_condition('six_months')]
      }.deep_freeze

      PIR_DEFAULT_FILTERS_ESM = {
        'all_reports' => [workspace_condition, created_at_condition('six_months')]
      }.deep_freeze

      def self.get_query_hash(filter_name)
        default_filter = Workspace.multi_workspace_mode? ? PIR_DEFAULT_FILTERS_ESM : PIR_DEFAULT_FILTERS
        default_filter[filter_name]
      end

      def self.default_views
        DEFAULT_VISIBLE_PIR_FILTERS.map do |i| {
            id: i,
            name: I18n.t("post_incident_reports.filter_views.#{i}"),
            default: true
          }
        end
      end

      def self.deserialize_from_params(params)
        filter = new(params[:wf_model] || MODEL_NAME)
        filter.deserialize_from_params(params)
      end

      def definition
        @definition ||= begin
          ::Ticket::PostIncidentReport::FilterConstants.default_column_name_by_container.each_with_object({}) do |(default_fld_name, container), defs|
            defs[default_fld_name] = { operator: get_op_list(container), get_op_list(container).to_sym => container, name: default_fld_name, container: container }
          end
        end
      end

      def results
        all_conditions = sql_conditions
        select_str = if all_conditions.first&.include?('cmdb_requests.item_id')
          "DISTINCT #{MODEL_NAME.constantize.table_name}.*"
        else
          "#{MODEL_NAME.constantize.table_name}.*"
        end
        all_joins = impacted_services_join if all_conditions[0].include?('cmdb_requests.item_id')
        @preload_associations = [:ticket]
        @preload_associations += [:requester_only_fetch_name] if @personalised_columns.include?(:updated_by)
        recs = model_class.select(select_str).where(all_conditions).joins(all_joins).preload(@preload_associations)
        recs.order(sort_order_query)
      end

      def impacted_services_join
        [ticket: :cmdb_impacted_services]
      end

      def deserialize_from_params(params)
        initialize_filter_params(params)
        assign_filter_params(params)
        action_hash = fetch_pir_filter_conditions(params)
        self.query_hash = action_hash
        action_hash.each do |filter|
          add_condition(filter['condition'], filter['operator'].to_sym, filter['value'])
        end
        return self
      end

      def assign_filter_params(params)
        self.model_class_name = params[:wf_model] if params[:wf_model]
        self.id = params[:wf_id].to_i  if params[:wf_id].present?
        self.name = params[:filter_name].to_s.strip if params[:filter_name].present?
      end

      def initialize_filter_params(params)
        @conditions = []
        @match = :and
        @key                  = params[:wf_key] || id.to_s
        @per_page             = params[:wf_per_page] || default_per_page
        @page                 = params[:page] || 1
        @order_type           = params[:wf_order_type] || default_order_type
        @order                = params[:wf_order] || default_order
        @count_only           = params[:count_only] || false
        @personalised_columns = params[:personalised_columns] if params[:personalised_columns]
      end

      def fetch_pir_filter_conditions(params)
        if params[:data_hash].blank?
          default_filter_hash(params[:filter])
        else
          params[:data_hash].kind_of?(Array) ? params[:data_hash] : ActiveSupport::JSON.decode(params[:data_hash])
        end
      end

      def sql_conditions(params = {})
        @sql_conditions  ||= begin
          all_sql_conditions = []
          all_sql_conditions << all_sql_conditions.first.to_s.dup
          conditions.each do |condition|
            handle_special_values(condition, params)
            sql_condition = condition.container.sql_condition
            raise Wf::FilterException.new(ErrorConstants::ERROR_MESSAGES[:unsupported_filter_operator] % { container_name: "#{condition.container.class.name}" }) if sql_condition.nil?
            all_sql_conditions[0] << ' AND ' if all_sql_conditions[0].size > 0
            all_sql_conditions[0] << sql_condition[0]
            append_condition_values(all_sql_conditions, sql_condition)
          end
          all_sql_conditions
        end
      end

      def append_condition_values(all_sql_conditions, sql_condition)
        sql_condition[1..-1].each do |c|
          all_sql_conditions << c
        end
      end

      def default_filter_hash(filter_name)
        filter_name = filter_name.presence || 'all_reports'
        default_filter = Workspace.multi_workspace_mode? ? PIR_DEFAULT_FILTERS_ESM : PIR_DEFAULT_FILTERS
        default_filter[filter_name]
      end

      def get_op_list(name)
        containers = Wf::Config.data_types[:post_incident_reports][name]
        container_klass = Wf::Config.containers[containers.first].constantize
        container_klass.operators.first
      end

      def default_order
        'created_at'
      end

      def sort_order_query
        "post_incident_reports.#{@order} #{@order_type}"
      end
    end
  end
end
