# frozen_string_literal: true
module Task
  module Filters
    class EsFilterBuilder
      include Task::Filters::CustomTaskFilterMethods

      attr_reader :params, :filter_name, :request_id, :parent_module_name, :query_params

      def initialize(filter_name:, params: {}, request_id: nil)
        @filter_name = filter_name
        @params = params
        @request_id = request_id
        @parent_module_name = fetch_parent_module_name
        @query_params = build_query_params
      end

      def build_execution_params
        preload_models = determine_preload_models
        query_params.merge(
          page: params[:page] || ApiSearchConstants::DEFAULT_PAGE,
          per_page: params[:per_page] || ApiSearchConstants::MAX_ITEMS_PER_PAGE,
          wf_order: params[:wf_order] || ApiSearchConstants::SORT_BY,
          wf_order_type: params[:wf_order_type] || ApiSearchConstants::SORT_DIRECTION,
          search_preload_models: preload_models,
          blueprint_includes: determine_blueprint_includes(preload_models)
        ).compact
      end

      def query
        es_filter_instance(query_params).fql_query
      end

      private

      def es_filter_instance(filter_params)
        Filter::TaskEsFilter.new(filter_params, parent_module_name, request_id)
      end

      def build_query_params
        {
          filter_name: filter_name,
          data_hash: fetch_filter_conditions
        }.compact
      end

      def fetch_filter_conditions
        return parse_data_hash(params[:data_hash]) if params[:data_hash].present?
        default_filter_conditions
      end

      def parse_data_hash(data_hash)
        data_hash.is_a?(String) ? JSON.parse(data_hash) : data_hash
      end

      def default_filter_conditions
        default_filters = Workspace.multi_workspace_mode? ?
                          Task::Filters::CustomTaskFilter::TASK_DEFAULT_FILTERS_ESM :
                          Task::Filters::CustomTaskFilter::TASK_DEFAULT_FILTERS

        default_filters[filter_name]
      end

      def determine_preload_models
        preload_associations = []

        if include_personalised_columns?
          columns = (params[:personalised_columns] || []).map(&:to_sym)
          preload_associations += [:owner, :group] if columns.include?(:assigned_to)
          preload_associations << :taskable if (parent_entity_columns & columns).any?
        else
          preload_associations = default_preload_associations
        end
        preload_associations << :flexifield_0 if needs_custom_field_data? # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
        preload_associations.uniq
      end

      def fetch_parent_module_name
        return nil if params[:data_hash].blank?
        conditions = parse_data_hash(params[:data_hash])
        Task::Filters::CustomTaskFilter.parent_module_from_conditions(conditions)
      end

      def include_personalised_columns?
        params[:personalised_columns].present?
      end

      def parent_entity_columns
        Task::ApiTasksContants::PARENT_ENTITY_HEADER_COLUMNS
      end

      def default_preload_associations
        [:owner, :group, :taskable]
      end

      def needs_custom_field_data?
        return false if params[:data_hash].blank?

        conditions = parse_data_hash(params[:data_hash])
        conditions.any? { |c| c['condition']&.start_with?('itil_task_field_data.') }
      end

      def determine_blueprint_includes(preload_models)
        blueprint_includes = []
        blueprint_includes << :assigned_to if (preload_models & [:owner, :group]).any?
        blueprint_includes << :parent_id if preload_models.include?(:taskable)
        blueprint_includes
      end
    end
  end
end
