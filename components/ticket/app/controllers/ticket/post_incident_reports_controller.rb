# frozen_string_literal: true

require_relative './application_controller'
require_relative '../../../lib/ticket/post_incident_report/filter_constants'

module Ticket
  class PostIncidentReportsController < ApplicationController
    include PersonalisedColumnsViewConcern
    include RestrictPlaceholdersMethods
    include Ticket::PostIncidentReport::FilterConstants

    around_replica_for(actions: %i[show templates export])
    # Reordering the callbacks as we want load_parent to happen before all the other callbacks except the default auth and privilege related callbacks defined in ApiApplicationController
    before_action only: [:generate_summary, :freddy_report_state] do |c|
      c.requires_feature :major_incident
    end
    before_action :load_pir_filter, :check_visibility, :load_personalised_columns_list, only: [:index]
    before_action :parse_query_params, only: [:index], if: -> { public_api? && params[:query].present? }
    before_action :parse_query_hash_params, only: [:index], if: :query_hash_present?
    before_action :assign_query_params, only: [:index]
    before_action :set_selected_tab
    before_action :load_parent, except: [:index, :set_view_preference]
    before_action :access_denied, only: [:generate_summary, :freddy_report_state], unless: :freddy_privilege?
    before_action :validate_view_preference, only: [:set_view_preference]
    before_action :sanitize_params, only: [:create, :update]
    before_action :validate_params, only: [:create, :update]
    before_action :load_object, only: [:show, :update, :destroy, :export]
    before_action :validate_export_params, only: :export
    before_action :validate_generate_summary, only: :generate_summary
    before_action :validate_restricted_placeholders, only: [:create, :update], unless: -> { Account.current.old_sandbox? }
    skip_before_action :build_object, only: [:create]

    def index
      count_only? ? render_pir_count : render_pir_data
    end

    def set_view_preference
      current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { post_incident_report_ui_preference: @preference }))
      head :no_content
    end

    def reviewers
      pir_reviewers = filter_agents_with_privilege('review_post_incident_report', @ticket.workspace_id)
      Rails.logger.info("PostIncidentReportsController#reviewers: Filtered agents with privilege 'review_post_incident_report' for query '#{params[:q]}' - Result: #{pir_reviewers.size} agents found")
      render_view(PostIncidentReportBlueprint, pir_reviewers, :ok, view: :pir_reviewers_private, root: :reviewers)
    end

    def filter_agents_with_privilege(privilege, current_workspace_id)
      query = params[:q]&.downcase
      current_account.agents_with_priv(privilege.to_sym).select do |user|
        priv_ws = user.privileged_workspace_from_cache[privilege.to_sym] || []
        Rails.logger.info("PostIncidentReportsController#filter_agents_with_privilege: Agent ID #{user.id} has privilege '#{privilege}' in workspaces: #{priv_ws.inspect}")
        has_workspace_priv = priv_ws.include?(current_workspace_id)
        (query.nil? || user.name.downcase.include?(query) || user.email.include?(query)) && has_workspace_priv
      end
    end

    def create
      response = PostIncidentReport::CreateService.call(@ticket, params[cname])
      if response.success?
        render_view(PostIncidentReportBlueprint, response.item, :created, blueprinter_options)
      else
        render_custom_errors
      end
    end

    def show
      render_view(PostIncidentReportBlueprint, @item, :ok, blueprinter_options)
    end

    def update
      response = PostIncidentReport::UpdateService.call(@item, params[cname])
      if response.success?
        render_view(PostIncidentReportBlueprint, response.item, :ok, blueprinter_options)
      else
        render_custom_errors
      end
    end

    def templates
      render_data({ templates: [{ id: nil, template: TemplateParser.call(@ticket, pir_template_content) }] })
    end

    # This action will trigger the generation of PIR via Freddy
    # validate_generate_summary will be called, this will check if the feature is enabled and the account has the required FreddyConfigs
    # And enqueues the GenerateSummaryWorker
    # Permitted params are validated and passed to the worker
    def generate_summary
      SidekiqWorker.enqueue(PostIncidentReport::GenerateSummaryWorker, current_user_id: User.current.id, ticket_id: @ticket.display_id, params: permitted_generate_summary_params)
      render_data({ success: true }, status: :accepted)
    end

    # This action returns 3 states
    # If PIR is present for a ticket it will return completed
    # If PIR is generation for a ticket is in progress it will return in_progress
    # If PIR is not present for the ticket it will return not_initiated
    def freddy_report_state
      if @ticket.post_incident_report.present?
        state = PostIncidentReport::Constants::FREDDY_REPORT_STATE[:completed]
      elsif BaseRedis.get_key(freddy_redis_key)
        state = PostIncidentReport::Constants::FREDDY_REPORT_STATE[:in_progress]
      else
        state = PostIncidentReport::Constants::FREDDY_REPORT_STATE[:not_initiated]
      end
      render_data({ post_incident_report: { report_state: state } })
    end

    def export
      export_params = {
        exporter_type: 'pir',
        export_type: 'pir',
        format: params[:type],
        export_object_id: @item.display_id,
        current_user_id: User.current.id,
        account_id: current_account.id,
        start_date: Time.zone.now.to_s,
        end_date: Time.zone.now.to_s
      }
      SidekiqWorker.enqueue(Export::Base, export_params)
      render_data({ success: true }, status: :accepted)
    end

    private

    # Freddy related methods starts here
    def freddy_privilege?
      current_user.privilege?(:freddy_post_incident_report, @ticket)
    end

    def permitted_generate_summary_params
      params[cname].permit(*PostIncidentReport::Constants.permitted_generate_summary_params)
    end

    def validate_generate_summary
      render_request_error(:require_feature, 403, feature: :freddy_copilot) unless FreddyConfigs.freddy_post_incident_report_enabled?
    end

    def freddy_redis_key
      Ticket::FreddyTicketConstants::REDIS_KEYS[:post_incident_report] % { account_id: current_account.id, ticket_display_id: @ticket.display_id }
    end

    # Freddy related methods ends here

    def load_object
      @item = @ticket.post_incident_report
      log_and_render_404 unless @item && @item.display_id == params[:id].to_i
    end

    def view_name
      public_api? ? :public_api_v2 : :private_api
    end

    def blueprinter_options
      { root: :post_incident_report, view: view_name }
    end

    def index_view_name
      public_api? ? :public_api_index : :table_ui_private
    end

    def validate_params
      params[cname] = params[cname].permit(*permitted_fields)
      validator = PostIncidentReportValidation.call(params[cname], params[:action], @ticket)
      render_custom_errors(validator, true) unless validator.valid?
    end

    def validate_export_params
      params.except(cname).permit(*ApiConstants::DEFAULT_PARAMS, *PostIncidentReport::Constants.permitted_export_params)
      validator = PostIncidentReportValidation.call(params, params[:action], @ticket)
      render_custom_errors(validator, true) unless validator.valid?
    end

    def permitted_fields
      return PostIncidentReport::Constants.permitted_update_params if update?
      PostIncidentReport::Constants.permitted_fields
    end

    def scoper
      current_account.post_incident_reports
    end

    def load_parent
      @ticket = current_account.tickets.visible.permissible(current_user).find_by(display_id: params[:ticket_id])
      log_and_render_404 unless @ticket
    end

    def feature_name
      PostIncidentReport::Constants.required_features
    end

    def set_custom_errors(item = @item)
      ErrorHelper.rename_error_fields(PostIncidentReport::Constants::PIR_FIELD_MAPPINGS, item) if public_api?
    end

    # when productising this behaviour, need to recheck the ESM impacts on non-esm accounts
    # we're launching templates per-workspace for now
    def pir_template_content
      if current_account.custom_pir_templates? && (custom_pir = Helpdesk::PostIncidentReportTemplate.active.find_by(workspace_id: @ticket.workspace_id))
        custom_pir.template_data
      else
        PostIncidentReport::Constants.default_template
      end
    end

    # List related methods starts
    def query_hash_present?
      params[:query_hash].present?
    end

    def permitted_index_fields
      ApiConstants::DEFAULT_INDEX_FIELDS +
        (public_api? ?
           Ticket::PostIncidentReport::TableViewConstants::DEFAULT_PIR_INDEX_FIELDS_PUBLIC :
           Ticket::PostIncidentReport::TableViewConstants::DEFAULT_INDEX_FIELDS)
    end

    def validate_filter_params
      params.permit(*permitted_index_fields)
      @filter = PostIncidentReportFilterValidation.new(params, nil, true)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    def validate_view_preference
      @preference = params.delete(:view_preference)&.to_sym
      render_request_error(:unprocessable_entity, 422) unless Ticket::PostIncidentReport::TableViewConstants::VIEW_PREFERENCES.include?(@preference)
    end

    def render_pir_count
      render_data({ post_incident_reports: [], count: fetch_filter_matching_pirs.records.size })
    end

    def render_pir_data
      all_items = fetch_filter_matching_pirs.records
      pagy_obj, items = pagy_array(all_items, page: ((page < 1) ? 1 : page), items: per_page)
      meta = {
        current: pagy_obj.page,
        prev: pagy_obj.prev,
        next: pagy_obj.next,
        last: pagy_obj.last,
        total_count: all_items.size
      }
      render_view(PostIncidentReportBlueprint, items, :ok, view: index_view_name, root: :post_incident_reports, include: params[:personalised_columns], meta: meta)
    end

    def load_pir_filter
      filter_id = params[:filter]
      @pir_filter = get_default_view(filter_id)
      @pir_filter
    end

    def get_default_view(filter_id)
      filter_class.default_views.detect { |x| x[:id].eql?(filter_id) }
    end

    def load_personalised_columns_list
      personalised_columns = User.current.post_incident_report_personalised_columns_view.in_workspace(current_context).first
      params[:personalised_columns] = personalised_columns.present? ? personalised_columns.data_set['columns'].symbolize_keys!.keys : Ticket::PostIncidentReport::TableViewConstants::HEADER_COLUMNS.map(&:to_sym)
    end

    def check_visibility
      access_denied if @pir_filter.is_a?(filter_class) && !@pir_filter.has_permission?(current_user)
    end

    def count_only?
      params[:only].eql?('count')
    end

    def fetch_filter_matching_pirs
      scoper.permissible(User.current).filter_records(params: params, filter: filter_class.to_s)
    end

    def filter_class
      Helpdesk::Filters::CustomPostIncidentReportFilter
    end

    def parse_query_hash_params
      query_hash = JSON.parse(params[:query_hash])
      validate_query_hash_params(query_hash)
      params[:query_hash] = Helpdesk::Filters::PostIncidentReportFilterQueryHash.new(query_hash, current_context).to_system_format.to_json
    end

    def validate_query_hash_params(filter_query_hash)
      filter_query_hash.each do |query|
        query_validator = PostIncidentReportFilterQueryHashValidation.new(query)
        render_errors( { query_hash: :invalid_value} ) and return unless query_validator.valid?
      end
    end

    def validate_restricted_placeholders
      return if params[:content_html].nil?
      content_body = params[:content_html]
      placeholder_validation = validate_placeholders(content_body)
      return unless placeholder_validation
      render_errors( { invalid_content_html: :invalid_value} ) and return
    end

    def assign_query_params
      ParamsHelper.assign_and_clean_params({ query_hash: :data_hash, order_type: :wf_order_type, order_by: :wf_order}, params)
    end

    def ember_view?
      true
    end
    # List related methods ends

    def cname
      'post_incident_report'
    end

    def param_mappings
      public_api? ? { related_incident_enabled: :is_related_incident_enabled } : {}
    end

    def sanitize_params
      ParamsHelper.assign_and_clean_params(param_mappings, params[cname])
    end

    def parse_query_params
      return if params[:query].blank?

      query = CGI.unescape(params[:query].strip)
      validate_query_length(query)
      query_hash = parse_query_params_internal(query)
      params[:query_hash] = query_hash.to_json
    rescue StandardError => e
      handle_query_parsing_error(e)
    end

    def handle_query_parsing_error(error)
      error_message = determine_error_message(error)
      render_errors(query: error_message)
    end

    def determine_error_message(error)
      if QUERY_ERROR_MESSAGES.value?(error.message) || error.message.include?('Invalid')
        error.message
      else
        QUERY_ERROR_MESSAGES[:invalid_format]
      end
    end

    def validate_query_length(query)
      return unless query.length > QUERY_MAX_LENGTH
      error_msg = QUERY_ERROR_MESSAGES[:query_too_long]
      raise StandardError, error_msg
    end

    def parse_query_params_internal(query_string)
      validate_query_string_quotes(query_string)
      query_string = query_string[1..-2] # Remove surrounding quotes
      validate_no_null_bytes(query_string)
      validate_balanced_parentheses(query_string)
      parse_conditions(query_string)
    end

    def validate_query_string_quotes(query_string)
      return if query_string.start_with?('"') && query_string.end_with?('"')

      error_msg = QUERY_ERROR_MESSAGES[:invalid_quotes]
      raise StandardError, error_msg
    end

    def validate_no_null_bytes(query_string)
      return unless query_string.include?("\x00")

      error_msg = QUERY_ERROR_MESSAGES[:null_bytes]
      raise StandardError, error_msg
    end

    def validate_balanced_parentheses(query_string)
      open_count = query_string.count('(')
      close_count = query_string.count(')')

      if open_count != close_count
        error_msg = 'Unbalanced parentheses in query'
        raise StandardError, error_msg
      end

      # Also check for proper nesting (no closing before opening)
      balance = 0
      query_string.each_char do |char|
        case char
        when '('
          balance += 1
        when ')'
          balance -= 1
          if balance < 0
            error_msg = 'Invalid parentheses nesting in query'
            raise StandardError, error_msg
          end
        end
      end
    end

    def parse_conditions(query_string)
      # First split by AND to get major condition groups
      and_conditions = query_string.split(QUERY_PATTERNS[:and_split])
      conditions, operators = extract_conditions_and_operators(and_conditions)
      build_field_conditions(conditions, operators)
    end

    def extract_conditions_and_operators(and_conditions)
      conditions = []
      operators = []

      index = 0
      while index < and_conditions.length
        condition_group = and_conditions[index]
        process_condition_group(condition_group, conditions, operators, index, and_conditions.length)
        index += 1
      end

      [conditions, operators]
    end

    def process_condition_group(condition_group, conditions, operators, index, total_conditions)
      if condition_group.include?(" #{LOGICAL_OPERATORS[:or]} ")
        handle_or_conditions(condition_group, conditions, operators, index, total_conditions)
      else
        handle_and_condition(condition_group, conditions, operators, index, total_conditions)
      end
    end

    def handle_or_conditions(condition_group, conditions, operators, index, total_conditions)
      or_conditions = condition_group.split(QUERY_PATTERNS[:or_split])
      conditions.concat(or_conditions)
      operators.concat(Array.new(or_conditions.length - 1, LOGICAL_OPERATORS[:or]))
      operators << LOGICAL_OPERATORS[:and] unless index == total_conditions - 1
    end

    def handle_and_condition(condition_group, conditions, operators, index, total_conditions)
      conditions << condition_group
      operators << LOGICAL_OPERATORS[:and] unless index == total_conditions - 1
    end

    def build_field_conditions(conditions, operators)
      field_conditions = {}
      current_field = nil
      current_operator = nil

      # Use while loop instead of each_with_index for better performance
      i = 0
      while i < conditions.length
        condition = conditions[i]

        unless condition.match?(QUERY_PATTERNS[:operator_check])
          current_field, current_operator = process_valid_condition(
            condition, field_conditions, current_field, current_operator, operators, i
          )
        end

        i += 1
      end

      convert_to_query_hash(field_conditions)
    end

    def process_valid_condition(condition, field_conditions, current_field, current_operator, operators, index)
      field, value = parse_condition(condition)
      validate_field(field)

      if should_append_to_existing_field?(current_operator, field, current_field)
        field_conditions[field][:values] << value
      else
        field_conditions[field] = build_new_field_condition(field, value)
      end

      update_current_state(field, operators, index)
    end

    def should_append_to_existing_field?(current_operator, field, current_field)
      current_operator == LOGICAL_OPERATORS[:or] && field == current_field
    end

    def build_new_field_condition(field, value)
      {
        values: [value],
        operator: determine_operator(field, value)
      }
    end

    def update_current_state(field, operators, index)
      current_field = field
      current_operator = operators[index] if index < operators.length
      [current_field, current_operator]
    end

    def convert_to_query_hash(field_conditions)
      field_conditions.map do |field, data|
        {
          'value' => transform_value(field, data[:values]),
          'condition' => field,
          'operator' => determine_final_operator(field, data),
          'type' => QUERY_HASH_CONDITION_TYPES.first
        }
      end
    end

    def determine_final_operator(field, data)
      return COMMON_OPERATORS[:is_in] if data[:values].length > 1
      data[:operator]
    end

    def parse_condition(condition)
      field, value = condition.split(':', 2)
      field = field.strip.downcase.gsub(/[()]/, '') # Remove any parentheses from field name
      value = value.strip.gsub(/[()]/, '').strip # Remove parentheses and extra spaces from value

      validate_numeric_value(field, value) if field == COLUMN_NAMES[:impacted_services]

      [field, value]
    end

    def validate_field(field)
      valid_fields = Ticket::PostIncidentReport::FilterConstants.pir_default_filtering_fields
      unless valid_fields.include?(field)
        error_msg = QUERY_ERROR_MESSAGES[:invalid_field] % { field: field }
        raise StandardError, error_msg
      end
      true
    end

    def determine_operator(field, value)
      operator_token = value[0]
      QUERY_OPERATORS[":#{operator_token}"] || QUERY_OPERATORS[':']
    end

    def transform_value(field, values)
      case field
      when COLUMN_NAMES[:state], COLUMN_NAMES[:workspace_id], COLUMN_NAMES[:impacted_services], COLUMN_NAMES[:approval_status] then transform_numeric_field(field, values)
      when COLUMN_NAMES[:created_at] then transform_date_field(values)
      else transform_default_field(values)
      end
    end

    def transform_numeric_field(field, values)
      values = Array(values)
      transformed_values = values.map do |v|
        validate_numeric_value(field, v)
        # Special handling for impacted_services to maintain API compatibility
        (field == COLUMN_NAMES[:impacted_services]) ? { 'id' => v } : v
      end

      # Always return arrays for fields that validation expects to be arrays
      # impacted_services: always array (AUTOCOMPLETE_FIELDS)
      # state: always array (validate_state method expects array)
      # approval_status: always array (validate_approval_status method expects array)
      # For other fields, return single value if only one item
      if field == COLUMN_NAMES[:impacted_services] || field == COLUMN_NAMES[:state] || field == COLUMN_NAMES[:approval_status]
        transformed_values
      else
        (transformed_values.length == 1) ? transformed_values.first : transformed_values
      end
    end

    # Helper method to validate numeric values
    def validate_numeric_value(field, value)
      return if value.match?(/^\d+$/)
      error_msg = QUERY_ERROR_MESSAGES[:invalid_number] % { field: field }
      raise StandardError, error_msg
    end

    def transform_date_field(values)
      value = values.first
      date = value.sub(/^[<>]/, '')
      Date.parse(date) # Validate date format
      build_date_range(value, date)
    rescue ArgumentError
      error_msg = 'Invalid date format for created_at'
      raise StandardError, error_msg
    end

    def build_date_range(value, date)
      case value[0]
      when '>' then { 'from' => date, 'to' => DATE_BOUNDARIES[:max_date] }
      when '<' then { 'from' => DATE_BOUNDARIES[:min_date], 'to' => date }
      else date
      end
    end

    def transform_default_field(values)
      (values.is_a?(Array) && values.length > 1) ? values : values.first
    end

    def set_selected_tab
      @selected_tab = :post_incident_report
    end
  end
end
