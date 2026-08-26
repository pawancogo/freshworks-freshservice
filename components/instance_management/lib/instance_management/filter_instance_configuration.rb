# frozen_string_literal: true

module InstanceManagement
  class FilterInstanceConfiguration
    attr_accessor :current_account, :current_workspace, :custom_filter, :params

    def initialize(current_account, current_workspace, args)
      @current_account = current_account
      @current_workspace = current_workspace
      @params = args
      @custom_filter = args['query_hash'].present?
    end

    def filter_configuration
      # Add search method in the future
      # filter_configuration_es
      filter_configuration_db
    end

    private

    def filter_configuration_db
      filter_configurations = scoper.where(filtered_params)
      filter_configurations = filter_configurations.where(
        workspace_api_name: Workspace.primary_workspace.api_name
      ) if params[:ws_migrate_page].eql?('true')
      filter_configurations = filter_loop_configurations(filter_configurations)
      filter_configurations
    end

    def filter_loop_configurations(filter_configurations)
      return filter_configurations unless filter_configurations.present? && filter_configurations.first.module_type.in?(%w(TicketSubflowConfiguration ChangeSubflowConfiguration ProblemSubflowConfiguration ReleaseSubflowConfiguration IttaskSubflowConfiguration))
      loop_block_ids = current_account.workflows.where(workflow_type: Workflow::TYPES[:loop_block]).ids
      if loop_block_ids.empty?
        filter_configurations
      else
        filter_configurations.where(
          "instance_configurations.entity_id not IN (?)",
          loop_block_ids
        )
      end
    end

    def scoper
      configuration_assoc = Workspace.single_workspace_mode ? :all_configurations : :configurations
      current_workspace.safe_send(configuration_assoc).visible.includes(:workspace)
    end

    def filtered_params(query = {})
      query.merge!(params.slice(*FILTER_PARAMS))
      apply_custom_filters(query) if custom_filter
      query
    end

    def apply_custom_filters(query)
      query_hash = query.delete('query_hash')
      query_hash.each do |filter_query|
        query_field = filter_query['name']
        query_value = format_value_based_on_type(query_field, filter_query['value'], {to: filter_query['to'], from: filter_query['from']})
        next if query_value.blank?
        query[query_field] = query_value
      end
    end

    def format_value_based_on_type(field_name, value, options = {})
      return value unless field_name.eql?('updated_at')
      return Date.parse(options[:from])..Date.parse(options[:to]) if value.eql?('created_at_time_period')

      value = case value
              when '-1'
                nil
              when ->(val) { val.to_i.to_s.eql?(val) }
                value.to_i.minutes.until.iso8601..Time.zone.now.iso8601
              when 'today'
                Date.today.iso8601
              when 'yesterday'
                (Date.today - 1).iso8601
              when 'week'
                1.weeks.until.iso8601..Time.zone.now.iso8601
              when 'month'
                1.months.until.iso8601..Time.zone.now.iso8601
              when 'two_months'
                2.months.until.iso8601..Time.zone.now.iso8601
              when 'six_months'
                6.months.until.iso8601..Time.zone.now.iso8601
              end
    end

    FILTER_PARAMS = %w(module_type created_at updated_at created_by updated_by query_hash parent_api_name)
  end
end
