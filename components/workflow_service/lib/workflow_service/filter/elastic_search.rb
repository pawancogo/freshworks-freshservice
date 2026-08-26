# frozen_string_literal: true

module WorkflowService
  module Filter
    class ElasticSearch < WorkflowService::Filter::DbSearch
      attr_accessor :search_term, :per_page, :page, :is_es_search_failed

      def initialize(args)
        super
        self.per_page = args[:per_page]
        self.page = args[:page]
      end

=begin
  returns the filtered results of workflows if search is available or else it will fetch from database
  @return [Hash] result
  @option result [Array] :data
  @option result [String] :search_from
  @option result [Integer] :count
  Example: {
    data: [Workflow::WfBase, Workflow::WfBase],
    search_from: :elastic_search,
    count: 2
  }
=end
      def fetch_workflows
        begin
          fresh_query = [construct_query, transform_conditions(:workspace_id, :in, Workspace.current.display_id)].join(' AND ')
          if search_term.present?
            search_string = search_term.gsub(/\\|'/) { |match| (match == "\\") ? "\\\\" : "\\'" }
            fresh_query.prepend("~name,description: '#{search_string}' AND ")
          end
          search_from_esv2(fresh_query)
        rescue
          self.is_es_search_failed = true
          super
        end
      end

=begin
  sends search request, fetches the results and construct final response
  @parameter [String] freshquery
  Example: 'workflow_type: null, module_id: 1, status: 1,2, -status: 4, workspace_id: 2'
  @return [Hash] result
  @option result [Array] :data
  @option result [String] :search_from
  @option result [Integer] :count
  Example: {
    data: [Workflow::WfBase, Workflow::WfBase],
    search_from: :elastic_search,
    count: 2
  }
=end
      def search_from_esv2(freshquery)
        es_models = { 'workflowmeta' => { model: 'Workflow::WfBase', associations: association } }
        es_params = {
          search_term: '',
          account_id: Account.current.id,
          size: per_page,
          from: per_page * (page.to_i - 1),
          freshquery: "#{freshquery}",
          sort_by: 'status',
          sort_direction: 'asc'
        }
        query_handler = Search::V2::QueryHandler.new({
          account_id:   Account.current.id,
          context:      :fullTextSearch,
          exact_match:  false,
          es_models:    es_models,
          current_page: page,
          offset:       per_page * (page.to_i - 1),
          types:        ['workflowmeta'],
          es_params:    es_params,
          fallback:     true
        })
        items = query_handler.query_results.select { |workflow| (workflow.parent_id.nil? && workflow.draft?) || !(workflow.draft? || workflow.archive?) } # todo: we can move this condition to search itself once we add the parent_id column to search platform
        sorted_items = items.flatten.sort_by { |workflow| [workflow.status, (workflow.position || -Float::INFINITY), -workflow.updated_at.to_i] } # todo: need to revist since, position is not available in search platform
        construct_response(sorted_items, query_handler.total_entries, :elastic_search)
      end

      private

=begin
  transforms the condition based on operators
  @parameter [String] key ; ex: 'workspace_id'
  @parameter [Symbol] operator; ex: :in
  @parameter [String] value, ex: '1,2,3'
  @return [String]
  Example: 'workspace_id: 1,2,3'
=end
      def transform_conditions(key, operator, value)
        return super if is_es_search_failed
        case operator
        when :is
          "#{key}: #{value} "
        when :is_not
          " -#{key}: #{value} "
        when :between
          "(#{key}:> #{value.begin} AND #{key}:< #{value.end})"
        when :in
          "#{key}: #{value} "
        when :not_in
          " -#{key}: #{value} "
        when :is_greater_than
          "#{key}:> '#{value}'"
        when :is_lesser_than
          "#{key}:< '#{value}'"
        end
      end
    end
  end
end
