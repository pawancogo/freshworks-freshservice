# frozen_string_literal: true

module Workflow
  module WorkflowFilters

    SEARCH_KEY = { from_search: 'search', from_db: 'db' }
    private

    def add_child_wf(workflow, workflow_ids, parent_list, child_hash)
      if workflow_ids.include?(workflow.parent_id)
        child_hash[workflow.parent_id] = workflow
      else
        workflow.parent_id = nil # to handle UI rendering
        parent_list.push(workflow)
      end
    end

    def construct_wf_filter(query)
      begin
        search_from_esv2(query)
      rescue
        search_from_db(query)
      end
    end

    def construct_query(query, construct_from)
      construct_query = []
      parameters = {}
      query.each do |key, val|
        construct_query << (construct_from.eql?(SEARCH_KEY[:from_search]) ? build_search_query_action(key, val) : build_db_query_action(key, val, parameters))
      end
      construct_query << "(-status: #{Workflow::STATES[:archive]})" if construct_from.eql?(SEARCH_KEY[:from_search])
      { query: construct_query.compact.join(' AND '), params: parameters }
    end

    def search_from_db(query)
      query_string = construct_query(query, SEARCH_KEY[:from_db])
      return Workspace.current.workflows.where(query_string[:query], query_string[:params]) unless params['search_term']

      sanitized_search_term = ActiveRecord::Base.sanitize_sql_like(params['search_term'])
      search_term = JSON.parse(sanitized_search_term)
      query_string[:query].prepend("(name LIKE :like1 OR description LIKE :like1) AND ")
      query_string[:params][:like1] = "%#{search_term}%"
      Workspace.current.workflows.where(query_string[:query], query_string[:params]).includes(:last_updated_user).order_by_position
    end

    def search_from_esv2(query)
      query_string = construct_query(query, SEARCH_KEY[:from_search])[:query]
      query_string = query_string + " AND (#{workspace_display_ids.map { |ws_id| "workspace_id: #{ ws_id }" }.join(' OR ')})"
      return workflow_list_from_es(query_string) unless params['search_term']
      search_term = JSON.parse(params['search_term'])
      search_term = search_term.gsub(/\\|'/) { |match| (match == "\\") ? "\\\\" : "\\'" }
      query_string.prepend("~name,description: '#{search_term}' AND ")
      workflow_list_from_es(query_string)
    end

    def build_db_query_action(key, val, parameters)
      query_actions = {
        status: lambda do |val|
          in_clause = build_in_query("status", val, parameters)
          parameters[:status_archive] = Workflow::STATES[:archive]
          "status IN (#{in_clause}) AND status <> :status_archive"
        end,
        created_at: lambda do |val|
          filter_time_range('created_at', val, SEARCH_KEY[:from_db], parameters)
        end,
        last_updated_user_id: lambda do |val|
          in_clause = build_in_query("updated_user", val, parameters)
          "last_updated_user_id IN (#{in_clause})"
        end,
        updated_at: lambda do |val|
          filter_time_range('updated_at', val, SEARCH_KEY[:from_db], parameters)
        end,
        workflow_type: lambda do |val|
          filter_workflow_type(val, SEARCH_KEY[:from_db])
        end,
        module: lambda do |val|
          in_clause = build_in_query("module_id", val, parameters)
          "module_id IN (#{in_clause})"
        end
      }
      action = query_actions[key.to_sym]
      action.call(val) if action
    end

    def build_in_query(field_alias, val, parameters)
      in_clause = []
      val.to_s.split(',').each do |v|
        parameters["#{field_alias}_#{v}".to_sym] = v.to_i
        in_clause << ":#{field_alias}_#{v}"
      end
      in_clause.join(",")
    end

    def build_search_query_action(key, val)
      query_actions = {
        status: lambda { |val| val.split(",").map(&:to_i).map { |status| "status: #{ status }" }.join(' OR ') },
        created_at: lambda { |val| filter_time_range('created_at', val, SEARCH_KEY[:from_search]) },
        last_updated_user_id: lambda { |val| val.split(",").map(&:to_i).map { |last_updated_user_id| "last_updated_user_id: #{ last_updated_user_id }" }.join(' OR ') },
        updated_at: lambda { |val| filter_time_range('updated_at', val, SEARCH_KEY[:from_search]) },
        workflow_type: lambda { |val| filter_workflow_type(val, SEARCH_KEY[:from_search]) },
        module: lambda { |val| "module_id: #{ val }" }
      }
      action = query_actions[key.to_sym]
      return unless action
      result = action.call(val)
      "(#{result})"
    end

    def workflow_list_from_es(freshquery)
      size_per_page = 100
      page = 1
      results = []
      no_of_records = size_per_page
      while no_of_records > 0
        search_results = search_from_es(freshquery, page, size_per_page)
        results.push(search_results)
        no_of_records = search_results.total - (page * size_per_page)
        page = page + 1
      end
      params["search_term"].blank? ? results.flatten.sort_by { |rec| [rec.status, rec.position || -Float::INFINITY, -rec.updated_at.to_i] } : results.flatten
    end

    def search_from_es(freshquery, page, per_page)
      es_models = { 'workflowmeta' => { model: "Workflow::WfBase", associations: [:last_updated_user] } }
      es_params = {
        search_term: '',
        account_id: Account.current.id,
        size: per_page,
        from: per_page * (page.to_i - 1),
        freshquery: "#{freshquery}"
      }
      Search::V2::QueryHandler.new({
        account_id:   Account.current.id,
        context:      :fullTextSearch,
        exact_match:  false,
        es_models:    es_models,
        current_page: page,
        offset:       per_page * (page.to_i - 1),
        types:        ['workflowmeta'],
        es_params:    es_params,
        fallback:     true
      }).query_results
    end

    def filter_time_range(field, val, construct_from, parameters = {})
      case val.keys.first.to_sym
      when :months_ago
        filter_months_ago(field, val.values.first.to_i, construct_from, parameters)
      when :time_range
        filter_range(field, val.values.first.split(' - '), construct_from, parameters)
      end
    end

    def filter_months_ago(field, months, construct_from, parameters)
      case construct_from
      when SEARCH_KEY[:from_search]
        " #{field} :> '#{Time.zone.now.ago(months.month).beginning_of_day.utc.iso8601}' AND #{field} :< '#{Time.zone.now.utc.iso8601}'"
      when SEARCH_KEY[:from_db]
        parameters[:months_ago1] = Time.zone.now.ago(months.month).beginning_of_day.utc.iso8601
        parameters[:months_ago2] = Time.zone.now.utc.iso8601
        " #{field} > :months_ago1 AND #{field} < :months_ago2"
      end
    end

    def filter_range(field, range, construct_from, parameters)
      case construct_from
      when SEARCH_KEY[:from_search]
        " #{field} :> '#{parse_date_filter(range[0], 'start')}' AND #{field} :< '#{parse_date_filter(range[1], 'end')}'"
      when SEARCH_KEY[:from_db]
        parameters[:range1] = parse_date_filter(range[0], 'start')
        parameters[:range2] = parse_date_filter(range[1], 'end')
        " #{field} > :range1 AND #{field} < :range2"
      end
    end

    def filter_workflow_type(val, construct_from)
      case val
      when 0
        construct_from.eql?(SEARCH_KEY[:from_search]) ? "workflow_type:null" : "workflow_type IS NULL"
      when 1
        construct_from.eql?(SEARCH_KEY[:from_search]) ? "-workflow_type:null" : "workflow_type IS NOT NULL"
      end
    end

    def parse_date_filter(date, time)
      datetime_object = DateTime.parse(date)
      case time
      when 'start'
        datetime_object.beginning_of_day.strftime("%Y-%m-%dT%H:%M:%SZ")
      when 'end'
        datetime_object.at_end_of_day.strftime("%Y-%m-%dT%H:%M:%SZ")
      end
    end

    def workspace_display_ids
      id = Array.wrap(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      return id if Workspace.current.global?
      id.append(Workspace.current.display_id)
    end
  end
end
