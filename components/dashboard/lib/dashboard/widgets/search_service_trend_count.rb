# frozen_string_literal: true

module Dashboard::Widgets
  class SearchServiceTrendCount < Base
    include Dashboard::Search::QueryHelper
    include Dashboard::Widgets::TrendCountMethods

    AGGREGATION_ERROR_RESPONSE = {'total' => -1, 'results' => []}
    MULTI_AGGREGATION_ERROR_RESPONSE = {'total' => 0, 'results' => []}

    def initialize(options = {})
      @trends = options[:trends]
      @agg_options = options[:agg_options]
      @limit = options[:limit]
    end

    def fetch_count
      Time.use_zone(User.current.time_zone) do
        return {} unless @trends.present?
        queries = construct_trends_query
        # Single lookup widgets must use multi_aggregation to piggyback supplementary unassigned count context
        if queries.is_a?(Array) && queries.size == 1 && !any_lookup_aggregation?
          aggregation(queries[0])
        else
          multi_aggregation(queries)
        end
      end
    end

    # For scorecard/barchart multiqueries  similar to msearch in elasticsearch
    def multi_aggregation(queries)
      query_contexts = []
      queries.each_with_index do |query, index|
        query_contexts << get_query_contexts(query, index)
      end
      append_lookup_unassigned_contexts(queries, query_contexts) if any_lookup_aggregation?
      result = SearchService::Client.new(Account.current.id).multi_aggregate({'query_contexts' => query_contexts}.to_json, nil, timeout: 10).records
      merge_lookup_unassigned_results(result) if any_lookup_aggregation?
      result
    end

    # For unresolved widget and ticket list page single queries similar to search in elasticsearch
    def aggregation(query)
      context = get_query_contexts(query)
      context.delete 'tag'
      SearchService::Client.new(Account.current.id).aggregate(context.to_json, nil, { documents: context&.dig('documents'), timeout: 10 }).records
    end

    private

    def construct_trends_query
      @trends.map do |trend|
        filter_type = trend[:view]
        module_type = trend[:module_type].to_i
        data_hash = trend[:data_hash]
        module_name = MODULE_TYPE_VS_STR_NAME[module_type]
        sub_module_type = trend[:sub_module_type]
        if MODULE_NAME_VS_TYPE[:ticket].eql?(module_type)
          query = fetch_query_for_ticket_module(filter_type, module_name, data_hash)
        elsif MODULE_NAME_VS_TYPE[:archived_ticket].eql?(module_type)
          query = "-status:null AND #{fetch_query_for_ticket_module(filter_type, module_name, data_hash)}"
        elsif MODULE_NAME_VS_TYPE[:task].eql?(module_type)
          # For existing mytasks scorecard (with sub_filter_id), use the original approach
          # For barchart/piechart (with category), use fetch_query_for_task_module
          if Account.current.itsm_task_search?
            query = fetch_query_for_task_module(filter_type, module_name, trend[:sub_filter_id], trend[:category])
          else
            query = transform_fields(Itil::ItTask.task_filter_data(filter_type, trend[:sub_filter_id].to_i), module_name)
          end
        elsif MODULE_NAME_VS_TYPE[:onboarding].eql?(module_type)
          query = fetch_query_for_onb_module(filter_type, module_name, data_hash)
        elsif MODULE_NAME_VS_TYPE[:offboarding].eql?(module_type)
          query = fetch_query_for_ofb_module(filter_type, module_name, data_hash)
        elsif MODULE_NAME_VS_TYPE[:journey].eql?(module_type)
          query = fetch_query_for_journey_module(filter_type, module_name, data_hash, sub_module_type)
        else
          itil_scoper = MODULE_TYPE_VS_STR_NAME[module_type]
          query = itil_module_query(filter_type, itil_scoper, module_name, data_hash)
        end
        if module_name.eql?('onboarding')
          query = "created_at:>'#{Time.now.utc.iso8601}'" if ( !User.current&.privilege?(:admin_tasks) && !any_workspace_privilege?(:view_all_onboarding_requests) ) && ( filter_type.eql?('all') || filter_type.eql?('all_open') )
        elsif module_name.eql?('offboarding')
          query = "created_at:>'#{Time.now.utc.iso8601}'" if ( !User.current&.privilege?(:admin_tasks) && !any_workspace_privilege?(:view_all_offboarding_requests) ) && ( filter_type.eql?('all') || filter_type.eql?('all_open') )
        else
          query << " AND #{workspace_permission(module_name, sub_module_type)}" if module_name.to_sym != :task && filter_type != 'ticket_shared_with_me'
        end
        context = Dashboard::Constants::COUNT_SEARCH_DOCUMENTS_CONTEXT_BY_MODULE[module_type]
        context = Dashboard::Constants::SUB_MODULE_CONTEXT.dig(module_type, sub_module_type) if sub_module_type.present?
        [context, query]
      end
    end

    def itil_module_query(filter_type, itil_scoper, module_name, data_hash)
      return transform_fields(data_hash, module_name) if data_hash
      return Itil::Filters.const_get("Custom#{itil_scoper.capitalize}Filter").new.default_filter_for_es_search(filter_type) if default_filter?(filter_type)
      wf_conditions = custom_itil_filter_data(filter_type, itil_scoper)
      wf_conditions.is_a?(Hash) ? transform_advanced_fields(wf_conditions, module_name) : transform_fields(wf_conditions, module_name)
    end

    def any_workspace_privilege?(privilege)
      User.current&.user_workspaces(privilege).present?
    end

    def append_to_trends_query?(filter_type, module_type, module_name)
      default_filter?(filter_type) and !MODULE_NAME_VS_TYPE[:task].eql?(module_type) and (!User.current.agent.safe_send("all_#{module_name}s_permission") or (Account.current.secret_groups_enabled? and module_name.inquiry.ticket? and User.current.unaccessible_group_ids_to_user.size > 0))
    end

    def fetch_query_for_ticket_module(filter_type, module_name, data_hash)
      return transform_fields(data_hash, module_name) if data_hash
      return Helpdesk::Filters::CustomTicketFilter.new.default_filter_for_es_search(filter_type.to_s) if default_filter?(filter_type)
      wf_conditions = custom_filter_data(filter_type)
      wf_conditions.is_a?(Hash) ? transform_advanced_fields(wf_conditions, module_name) : transform_fields(wf_conditions, module_name)
    end

    def fetch_query_for_onb_module(filter_type, module_name, data_hash)
      default_filter?(filter_type) ? Onboarding::Filters::CustomRequestFilter.new.default_filter_for_es_search(filter_type.to_s) : transform_fields(custom_onb_filter_data(filter_type), module_name)
    end

    def fetch_query_for_ofb_module(filter_type, module_name, data_hash)
      default_filter?(filter_type) ? Offboarding::Filters::CustomRequestFilter.new.default_filter_for_es_search(filter_type.to_s) : transform_fields(custom_ofb_filter_data(filter_type), module_name)
    end

    def fetch_query_for_journey_module(filter_type, module_name, data_hash, sub_module_type)
      sub_module_type.eql?(JOURNEY_ACTIVITY_TYPE) ? fetch_query_for_journey_activity_module(filter_type, module_name, data_hash, sub_module_type) : fetch_query_for_jny_req_module(filter_type, module_name, data_hash)
    end

    def fetch_query_for_jny_req_module(filter_type, module_name, data_hash)
      config = ListView::Configs::Journeys::JourneyRequestConfig.new('journeys.journey_request')
      if default_filter?(filter_type)
        config.default_filter_for_es_search(filter_type.to_s, User.current)
      else
        "#{transform_fields(custom_journey_filter_data(filter_type), module_name)} AND #{config.deleted_condition}"
      end
    end

    def fetch_query_for_journey_activity_module(filter_type, module_name, data_hash, sub_module_type)
      join_clause = Dashboard::Constants::JOURNEY_REQUEST_ACTIVITY_JOIN_CLAUSE
      config = ListView::Configs::Journeys::JourneyRequestActivityConfig.new('journeys.journey_request_activity')
      filter_fql = if default_filter?(filter_type)
        config.default_filter_for_es_search(filter_type.to_s, User.current)
      else
        get_custom_journey_activity_filter_data(filter_type, module_name, config, sub_module_type)
      end
      "#{join_clause} AND #{filter_fql}"
    end

    def get_custom_journey_activity_filter_data(filter_type, module_name, config, sub_module_type)
      @sub_module_type = sub_module_type
      filter_data = transform_fields(custom_journey_activity_filter_data(filter_type), module_name)
      filter_data << " AND #{config.deleted_condition}"
    ensure
      @sub_module_type = nil
    end

    def fetch_query_for_task_module(filter_type, module_name, sub_filter_id, category = nil)
      # For scorecard with sub_filter_id (predefined filters like mytasks + duetoday/overdue/upcoming/completed)
      return transform_fields(Itil::ItTask.task_filter_data(filter_type, sub_filter_id.to_i), module_name) if sub_filter_id.present?

      filter_params = { filter_name: filter_type.to_s }
      unless task_default_filter?(filter_type)
        filter = Account.current.task_custom_filters.find_by(id: filter_type)
        return '' unless filter
        filter_params[:params] = { data_hash: filter.fetch_data_hash }
      end

      Task::Filters::EsFilterBuilder.new(**filter_params).query
    end

    def task_default_filter?(filter_type)
      Task::Filters::CustomTaskFilter.default_views.any? { |view| view[:id] == filter_type.to_s }
    end

    # Example values:
    # query[0] : ["ticketanalytics", "ticketDashboard"],
    # query[1] : "spam:false AND deleted:false"
    # tag : "TagName"
    def get_query_contexts(query, tag = '')
      get_context(tag, [query[0], query[1]].flatten)
    end

    def get_context(tag = '', query)
      context = {'documents' => [query[0]], 'context' => query[1], 'params' => {'filter' => ''}}
      context['freshquery'] = query[2] if query[2].present?
      context['tag'] = (@trends[tag] || tag).to_s if tag.present?
      if @agg_options.present?
        context['group_by'] = [group_by_field(@agg_options[tag.to_i]['group_by_field'][1], true, @limit, nil, query[1]) ] if @agg_options[tag.to_i]['group_by_field'].present?
        context['tag'] = tag.to_s
      end
      context
    end

    def any_lookup_aggregation?
      return @any_lookup_aggregation if defined?(@any_lookup_aggregation)

      @any_lookup_aggregation = @agg_options&.any? { |opt| opt&.dig('group_by_field', 4) == 'custom_lookup' } || false
    end

    def append_lookup_unassigned_contexts(queries, query_contexts)
      queries.size.times do |idx|
        next unless @agg_options[idx]&.dig('group_by_field', 4) == 'custom_lookup'

        module_name = MODULE_TYPE_VS_STR_NAME[@trends[idx][:module_type].to_i]
        next unless Itil::LookupMultiselectCommonMethods.lookup_feature_enabled?(module_name)

        field_id = @agg_options[idx]['group_by_field'][0]
        fieldids_key = (module_name == 'ticket') ? 'custom_multi_select_dropdown_fieldids' : 'custom_multi_select_dropdowns_field_ids'

        ctx = get_query_contexts(queries[idx], idx)
        ctx.delete('group_by')
        ctx.merge!('freshquery' => "#{ctx['freshquery']} AND -#{fieldids_key}: #{field_id}", 'tag' => "#{idx}_custom_lookup_-1")
        query_contexts << ctx
      end
    end

    # Merges supplementary unassigned count into the main result's buckets.
    # Before: {"results" => {"0" => {"total" => 70, "results" => [...]}, "0_custom_lookup_-1" => {"total" => 20, "results" => []}}}
    # After:  {"results" => {"0" => {"total" => 70, "results" => [..., {"value" => "-1", "count" => 20, "lookup_unassigned_value" => true}]}}}
    def merge_lookup_unassigned_results(result)
      return unless result&.dig('results').is_a?(Hash)

      tags_to_delete = []
      result['results'].each_key do |tag|
        next unless tag.end_with?('_custom_lookup_-1')

        base_tag = tag.delete_suffix('_custom_lookup_-1')
        unassigned_count = result.dig('results', tag, 'total').to_i
        main_data = result.dig('results', base_tag)
        main_data['results'] << { 'value' => '-1', 'count' => unassigned_count, 'lookup_unassigned_value' => true } if main_data && main_data['results'].is_a?(Array) && unassigned_count > 0
        tags_to_delete << tag
      end
      tags_to_delete.each { |tag| result['results'].delete(tag) }
    end
  end
end
