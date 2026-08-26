# frozen_string_literal: true

module WorkflowService
  module Filter
    class DbSearch
      attr_accessor :search_term, :filter, :query_params

=begin
  @parameter [Hash] args
  @option args [Array] :search_term; ex: 'test workflow'
  @option args [filter] :filter
    @option filter [hash]
    example: {'workspace_id' => 2, 'workflow_type' => 0, last_updated_user_id: '12'}
=end
      def initialize(args)
        args.deep_symbolize_keys!
        self.search_term = args[:search_term]
        self.filter = args[:filter]
        filter[:deleted] = false if filter[:deleted].blank?
        self.query_params = {}
      end

=begin
  returns the filtered results of workflows from database
  count will be returned as nil here, since pagination will be handled in controller
  @return [Hash] result
  @option result [Array] :data
  @option result [String] :search_from
  @option result [Integer] :count
  Example: {
    data: [Workflow::WfBase, Workflow::WfBase],
    search_from: :db_search,
    count: nil
  }
=end
      def fetch_workflows
        db_query = construct_query
        db_query.prepend("(#{transform_conditions(:name, :like, "%#{search_term}%")} OR #{transform_conditions(:description, :like, "%#{search_term}%")}) AND ") if search_term.present?
        items = Workspace.current.ws_all_workflows.exclude_child_workflows.where(db_query, query_params).includes(association).order_by_position
        construct_response(items)
      end

      private

      def association
        (filter[:workflow_type].present? && filter[:workflow_type].zero?) ? %i(child_workflow) : [:child_workflow, :main_event]
      end

      def construct_response(results, count = nil, search_from = :db_search)
        {
          data: results,
          search_from: search_from,
          count: count
        }
      end

      def construct_query
        construct_query = []
        query_params.clear
        filter.each do |_key, _val|
          construct_query << build_query_action(_key, _val)
        end
        construct_query << transform_conditions(:status, :not_in, Workflow::STATES[:archive])
        construct_query.compact.join(' AND ')
      end

=begin
  routing method for calling transformed_conditions
  @parameter [String] key ; ex: 'workspace_id'
  @parameter [String] value, ex: '1,2,3'
  @return [String]
  Example: 'workspace_id IN (1,2,3)'
=end
      def build_query_action(key, val)
        case key
        when :status, :module_id, :last_updated_user_id, :activated_by, :deactivated_by
          transform_conditions(key, :in, val)
        when :workflow_type
          operator, value = get_workflow_type_operator(val)
          transform_conditions(:workflow_type, operator, value)
        when :updated_at, :created_at, :activated_at, :deactivated_at
          val.deep_symbolize_keys!
          filter_name = val.keys.first
          safe_send("transform_#{filter_name}", key, val.fetch(filter_name))
        when :deleted
          _val = val.to_s.to_bool ? true : false
          transform_conditions(key, :in, _val)
        end
      end

      def get_workflow_type_operator(val)
        case val
        when 0
          [:is, 'NULL']
        when 1
          [:between, Workflow::TYPES[:scheduled]]
        when Workflow::TYPES[:subflow]
          [:in, Workflow::TYPES[:subflow]]
        else
          [:is_not, 'NULL']
        end
      end

=begin
  transforms the condition into parameterized queries based on operators
  @parameter [String] key ; ex: 'workspace_id'
  @parameter [Symbol] operator; ex: :in
  @parameter [String] value, ex: '1,2,3'
  @parameter [String] query_param_alias, ex: 'search,last_updated_at'
  @return [String]
  Example: 'workspace_id IN (:workspace1, :workspace2, :workspace3)'
=end
      def transform_conditions(key, operator, value)
        case operator
        when :is
          "#{key} IS #{value} "
        when :is_not
          "#{key} IS NOT #{value} "
        when :in
          "#{key} IN (#{get_in_clause(key, value)}) "
        when :not_in
          "#{key} NOT IN (#{get_in_clause(key, value)}) "
        when :between
          raise ArgumentError, "BETWEEN operator requires a Range value, got #{value.class}: #{value.inspect}" unless value.is_a?(Range)
          "#{key} BETWEEN :#{get_query_param_alias(key, value.begin)} AND :#{get_query_param_alias(key, value.end)}"
        when :is_greater_than
          "#{key} > :#{get_query_param_alias(key, value)}"
        when :is_lesser_than
          "#{key} < :#{get_query_param_alias(key, value)}"
        when :like
          "#{key} LIKE :#{get_query_param_alias(key, value)}"
        else
          ""
        end
      end

      def transform_time_range(key, date)
        cond_vals = { start: date.split(' - ')[0],  end: date.split(' - ')[1]}
        time_range_condition = []
        time_range_condition << transform_conditions(key, :is_greater_than, parse_date(cond_vals[:start], :start))
        time_range_condition << transform_conditions(key, :is_lesser_than, parse_date(cond_vals[:end], :end))
        time_range_condition.join(' AND ')
      end

      def transform_months_ago(key, month)
        month_condition = []
        month_condition << transform_conditions(key, :is_greater_than, Time.zone.now.ago(month.to_i.month).beginning_of_day.utc.iso8601)
        month_condition << transform_conditions(key, :is_lesser_than, Time.zone.now.utc.iso8601)
        month_condition.join(' AND ')
      end

      def parse_date(date, time)
        datetime_object = DateTime.parse(date)
        case time
        when :start
          datetime_object.beginning_of_day.strftime("%Y-%m-%dT%H:%M:%SZ")
        when :end
          datetime_object.at_end_of_day.strftime("%Y-%m-%dT%H:%M:%SZ")
        end
      end

      def get_in_clause(key, value)
        in_clause = []
        value.to_s.split(',').each do |v|
          in_clause << ":#{get_query_param_alias(key, v)}"
        end
        in_clause.join(",")
      end

      # contructs the query param alias for the given key
      # Ex: status => status_0, status_1, status_2 etc
      # Ex: modified_by => modified_by_0, modified_by_1 etc
      def get_query_param_alias(key, value, index = 0)
        key_to_lookup = "#{key}_#{index}"
        if !query_params.key?(key_to_lookup.to_sym)
          query_params[key_to_lookup.to_sym] = value
          return key_to_lookup
        end
        get_query_param_alias(key, value, index + 1)
      end
    end
  end
end
