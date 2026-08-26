# frozen_string_literal: true

module Dashboard::Widgets
  class EsWidget < Base
    include Dashboard::Widgets::CommonMethods
    include Itil::Search::FreshreleaseSearchHelper
    include Task::TaskFiltersHelper

    GROUP_OPTIONS_FOR_ES = [:category]
    VIEW_ALL_LIMIT = 30
    UNASSIGNED_FILTER_FIELDS = %w(custom_dropdown custom_lookup nested_field default_category default_department)
    DROPDOWN_DOM_TYPES = %w[dropdown dropdown_blank].freeze

    def initialize(dashboard, options = {})
      super(dashboard, options)
      @agg_options = fetch_aggs || [fetch_agg_options(options)]
      @view_all = options[:view_all]
    end

    private

    def fetch_views
      return unless @options.empty?
      @widgets = @dashboard.es_widget_widgets
      @widgets.each_with_object([]) do |widget, result|
        unless accessible_widget?(widget)
          handle_inaccessible_widget(widget.id)
          next
        end
        if @dashboard.is_shared && !es_widget_view_access?(widget)
          handle_widget_error(widget.id)
        else
          filter_id = widget.filter_id || widget.config_data[:filter_id]
          workspace_id = filter_workspace_id(MODULE_TYPE_VS_STR_NAME[widget.module_type], filter_id)
          result << { id: widget.id, view: filter_id, module_type: widget.module_type, category: widget.config_data[:category], sub_filter_id: widget.config_data[:sub_filter_id] , workspace_id: workspace_id, sub_module_type: widget.config_data[:sub_module_type], options: widget.config_data[:options] }
        end
      end
    end

    def default_scorecards
      @widgets = @dashboard.widgets.default_scorecards
      @widgets.map do |widget|
        filter_id = widget.filter_id || widget.config_data[:filter_id]
        { id: widget.id, view: filter_id, module_type: widget.module_type, category: widget.config_data[:category], sub_module_type: widget.config_data[:sub_module_type], options: widget.config_data[:options] }
      end
    end

    def fetch_aggs
      return unless @options.empty?
      @widgets.each_with_object([]) do |widget, result|
        next unless accessible_widget?(widget)
        result << fetch_agg_options(widget.config_data, widget.module_type, widget) if es_widget_view_access?(widget)
      end
    end

    def fetch_agg_options(options, widget_module = nil, curr_widget = nil)
      options[:filter_id] = options[:filter_id] || curr_widget.filter_id || curr_widget.config_data.dig(:filter_id)
      widget_module ||= options[:module_type].to_i
      preview_options = options.slice(*GROUP_OPTIONS_FOR_ES)
      preview_options['group_by_field'] = options[:category] ? group_by_field_options(options, widget_module) : []
      preview_options
    end

    def accessible_widget?(widget)
      widget.active && access?(widget.module_name, widget.module_name_in_str) && !category_archived_for_widget_filter_workspace?(widget)
    end

    def category_archived_for_widget_filter_workspace?(widget)
      category = widget.config_data[:category]
      return false if category.blank?

      module_name = MODULE_TYPE_VS_STR_NAME[widget.module_type]
      filter_id = widget.filter_id || widget.config_data[:filter_id]
      workspace_context = workspace_context_for_widget(module_name, filter_id)
      workspace_context.memoized_archived_ticket_fields.key?(category) ||
        workspace_context.memoized_archived_ticket_fields_by_column_name.key?(category)
    end

    def workspace_context_for_widget(module_name, filter_id)
      workspace_id = filter_workspace_id(module_name, filter_id)
      cache_workspace_id = Workspace.single_workspace_mode ? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID : workspace_id.to_i
      workspaces_from_cache_by_display_ids.fetch(cache_workspace_id) { workspaces_from_cache_by_display_ids[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }
    end

    def workspaces_from_cache_by_display_ids
      Account.current.workspaces_from_cache_by_display_ids
    end

    def get_form_field(category, module_type, widget_filter_id)
      module_name = MODULE_TYPE_VS_STR_NAME[module_type]
      return get_task_form_field(category, module_name, widget_filter_id) if Account.current.itsm_task_search? && module_name == 'task'
      workspace_id = filter_workspace_id(module_name, widget_filter_id)
      if category == 'workspace_id'
        form_fields = Account.current.public_send("#{module_name}_fields_from_cache")
      else
        cache_workspace_id = Workspace.single_workspace_mode ? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID : workspace_id.to_i
        context = workspaces_from_cache_by_display_ids.fetch(cache_workspace_id) { workspaces_from_cache_by_display_ids[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }
        form_fields = context.public_send("#{module_name}_fields_from_cache")
      end
      form_fields.select { |field| field if %w[dropdown dropdown_blank].include?(field.dom_type) && (field.name == category || lookup_field?(field, category)) }.first
    end

    def get_task_form_field(category, module_name, widget_filter_id)
      parent_module_name = determine_task_parent_module(widget_filter_id)
      is_parent_field = parent_field?(category)
      category_name = is_parent_field ? Task::FilterConstants::PARENT_FIELD_MAPPING[category] : category

      form_fields = fetch_task_form_fields(is_parent_field, category_name, module_name, widget_filter_id, parent_module_name)

      form_fields.find { |field| DROPDOWN_DOM_TYPES.include?(field.dom_type) && (field.name == category_name) }
    end

    def fetch_task_form_fields(is_parent_field, category_name, module_name, widget_filter_id, parent_module_name)
      if is_parent_field
        fetch_workspace_context_form_fields(category_name, module_name, widget_filter_id, parent_module_name)
      elsif parent_module_name && parent_module_name != :projects
        Account.current.task_fields_from_cache(parent_module_name)
      else
        Account.current.ticket_task_form.default_dropdown_fields
      end
    end

    def fetch_workspace_context_form_fields(category, module_name, widget_filter_id, parent_module_name)
      if category == 'workspace_id'
        Account.current.public_send("#{parent_module_name}_fields_from_cache")
      else
        workspace_id = filter_workspace_id(module_name, widget_filter_id)
        cache_workspace_id = Workspace.single_workspace_mode ? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID : workspace_id.to_i
        context = workspaces_from_cache_by_display_ids.fetch(cache_workspace_id) { workspaces_from_cache_by_display_ids[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }
        context.public_send("#{parent_module_name}_fields_from_cache")
      end
    end

    def fetch_count
      begin
        count_result = Dashboard::Widgets::SearchServiceTrendCount.new(search_count_options).fetch_count
        count_result = parse_search_count_result(count_result) unless count_result.blank?
      rescue SearchService::Errors::RequestTimedOutException => e
        Rails.logger.info("Es read request timed out for account id #{Account.current.id} and user_id #{User.current.id}")
        count_result = handle_search_error(e)
      rescue => e
        Rails.logger.error("Error in es_widget fetch_count: #{e.message} backtrace: #{e.backtrace.join("\n")}")
        Rails.logger.info("Es read request error for account id #{Account.current.id} and user_id #{User.current.id}, error: #{e.message}, backtrace: #{e.backtrace.join("\n")}")
        count_result = handle_search_error(e)
      end
      count_result.merge!(@error_widgets) unless @error_widgets.nil?
      warning_widgets(count_result, 'es_widget')
    end

    def handle_search_error(exception)
      NewRelic::Agent.notice_error(exception)
      @trends = @widget_trends = trend_count_options[:trends] = default_scorecards
      Dashboard::Widgets::TrendCount.new(false, trend_count_options).fetch_count_for_es_widgets.as_json
    end

    def parse_search_count_result(count_result)
      @widget_trends.each_with_index.inject({}) do |result, (trend, i)|
        trend_result = count_result['results'].is_a?(Array) ? count_result : count_result['results'][i.to_s]
        module_url = parse_module_url(trend)
        if trend[:category]
          module_name = MODULE_TYPE_VS_STR_NAME[trend[:module_type]]
          if module_name.eql?('onboarding') || module_name.eql?('offboarding')
            return {} unless Dashboard::Constants::SPECIAL_CATEGORIES['onboarding'].include?(trend[:category])
            category_label = trend[:category].eql?('status') ? I18n.t('dashboard.widget.onbofb.status') : I18n.t('dashboard.widget.onbofb.initiated_by')
            result.merge!(barchart_piechart_response_onb_ofb_journey(trend, module_url, trend_result, i, module_name, category_label))
          elsif module_name.eql?('journey')
            return {} unless Dashboard::Constants::SPECIAL_CATEGORIES['journey'].include?(trend[:category])
            category_label = get_journey_category_label(trend)
            result.merge!(barchart_piechart_response_onb_ofb_journey(trend, module_url, trend_result, i, module_name, category_label))
          elsif module_name.eql?('task') && Account.current.itsm_task_search?
            result.merge!(barchart_piechart_response_task(trend, module_url, trend_result, i, module_name))
          else
            @form_field = get_form_field(trend[:category], trend[:module_type], trend[:view])
            result.merge!(barchart_piechart_response(trend, module_url, trend_result, i, @form_field, module_name))
          end
        else
          trend_result_count = trend_result['total']
          if trend[:module_type] == MODULE_NAME_VS_TYPE[:task] && !Account.current.itsm_task_search?
            filter_name = TASK_TYPE_VS_NAME[trend[:sub_filter_id].to_i]
            fr_task_count = fetch_fr_tasks_count(filter_name)
            trend_result_count += fr_task_count
          end
          result.merge!(score_card_response(trend, module_url, trend_result_count))
        end
      end
    end

    def barchart_piechart_response_task(trend, module_url, count_result, index, module_name)
      category = trend[:category]
      category_label = fetch_task_category_label(category, trend[:module_type], trend[:view])
      { trend[:id] => { filter_type: trend[:view],
        category_type: category,
        category_label: category_label,
        default_field: task_default_field?(category),
        items_count: count_result['total'],
        module_url: module_url,
        module_type: module_name.pluralize,
        chart_details: parse_aggs_result(count_result, @agg_options[index]['group_by_field'], module_name)}
      }
    end

    def fetch_task_category_label(category, module_type, filter_id)
      if parent_field?(category)
        parent_field_labels[category]
      else
        fetch_non_parent_field_label(category, module_type, filter_id)
      end
    end

    def parent_field?(category)
      parent_field_labels.key?(category)
    end

    def fetch_non_parent_field_label(category, module_type, filter_id)
      @form_field = get_form_field(category, module_type, filter_id)
      @form_field.translated_label
    end

    def task_default_field?(category)
      !category.start_with?('cf_')
    end

    def score_card_response(trend, module_url, trend_result_count)
      { trend[:id] => { module_url: module_url,
                        count: trend_result_count }
      }
    end

    def barchart_piechart_response_onb_ofb_journey(trend, module_url, trend_result, index, module_name, category_label)
      { trend[:id] => { filter_type: trend[:view],
        category_type: trend[:category],
        category_label: category_label,
        options: trend[:options],
        items_count: trend_result['total'],
        module_url: module_url,
        module_type: module_name.pluralize,
        chart_details: parse_aggs_result(trend_result, @agg_options[index]['group_by_field'], module_name) }
      }
    end

    def barchart_piechart_response(trend, module_url, trend_result, index, form_field, module_name)
      { trend[:id] => { filter_type: trend[:view],
                        category_type: fetch_category_type(module_name, form_field, trend[:category]),
                        category_label: form_field.translated_label,
                        field_type: form_field.field_type,
                        datasource: form_field.data_source,
                        items_count: trend_result['total'],
                        module_url: module_url,
                        module_type: module_name.pluralize,
                        default_field: form_field.is_default_field?,
                        chart_details: parse_aggs_result(trend_result, @agg_options[index]['group_by_field'], module_name, advanced_any_filter?(trend[:view], module_name)) }
      }
    end

    def advanced_any_filter?(filter_type, module_name)
      return false if !filters_v2?(module_name) || filter_type.to_i.eql?(0) # Default filter
      module_filter = Account.current.send("#{module_name}_filters").find_by(id: filter_type)
      return false unless module_filter.is_a?(Helpdesk::Filters::CustomTicketFilter) || module_filter.is_a?(Itil::Filters::CustomChangeFilter)
      module_filter.data[:advanced_data_hash].present? && module_filter.data[:advanced_data_hash][:any].present?
    end

    def filters_v2?(module_name)
      case module_name
      when 'ticket', 'change'
        true
      else
        false
      end
    end

    def fetch_category_type(module_name, form_field, trend_category)
      if ember_enabled?(module_name)
        form_field.field_display_name
      else
        trend_category
      end
    end

    def ember_enabled?(module_name)
      %w(ticket change problem release).include?(module_name)
    end

    def parse_module_url(trend)
      case trend[:module_type]
      when MODULE_NAME_VS_TYPE[:ticket]
        Ticket::PathHelper.ticket_filter_view_path
      when MODULE_NAME_VS_TYPE[:task]
        '/a/tasks/view/'
      when MODULE_NAME_VS_TYPE[:onboarding]
        "#{Ember::PathConstants::ONBOARDING_REQUEST_LIST_PATH}/view/"
      when MODULE_NAME_VS_TYPE[:offboarding]
        "#{Ember::PathConstants::OFFBOARDING_REQUEST_LIST_PATH}/view/"
      when MODULE_NAME_VS_TYPE[:journey]
        get_journey_module_url(trend[:sub_module_type])
      when MODULE_NAME_VS_TYPE[:problem]
        "#{Ember::PathConstants::PROBLEMS_LIST_PATH}/view/"
      when MODULE_NAME_VS_TYPE[:change]
        "#{Ember::PathConstants::CHANGES_LIST_PATH}/view/"
      when MODULE_NAME_VS_TYPE[:release]
        "#{Ember::PathConstants::RELEASES_LIST_PATH}/view/"
      else
        get_itil_module_url(trend[:module_type], trend[:view])
      end
    end

    def get_itil_module_url(module_type, filter_type)
      itil_scoper = MODULE_TYPE_VS_STR_NAME[module_type]
      if filter_type.integer? && !filter_type.to_i.zero?
        "/itil/#{itil_scoper}s/view/"
      else
        "/itil/#{itil_scoper}s/filter/"
      end
    end

    def get_journey_module_url(sub_module_type)
      sub_module_type.eql?(JOURNEY_ACTIVITY_TYPE) ? "#{Ember::PathConstants::JOURNEYS_REQUEST_ACTIVITY_LIST_PATH}/view/" : "#{Ember::PathConstants::JOURNEYS_REQUEST_LIST_PATH}/view/"
    end

    def group_by_field_options(options, module_type)
      module_name = MODULE_TYPE_VS_STR_NAME[module_type]
      if module_name.eql?('onboarding')
        get_onboarding_field_data(options[:category])
      elsif module_name.eql?('offboarding')
        get_offboarding_field_data(options[:category])
      elsif module_name.eql?('journey')
        get_journey_field_data(options)
      else
        form_field = get_form_field(options[:category], module_type, options[:filter_id])
        return [] unless form_field
        group_by = Dashboard::Widgets::CommonMethods.get_group_by_field(options[:category], form_field, module_type, module_name, true)
        choices = get_choices(form_field, module_name, options)
        [form_field.id, group_by, choices, form_field.translated_label, form_field.field_type]
      end
    end

    def get_choices(form_field, module_name, options)
      # In the widget filter, if Y axis is Workspace, then the list of workpsaces the user is associated should be returned
      return workspaces_associated_to_user if form_field.name == 'workspace_id'
      return filter_groups_by_workspace(module_name, form_field, options[:filter_id]) if form_field.name == 'group'

      is_task_search = Account.current.itsm_task_search? && module_name == 'task' && form_field.is_a?(Itil::ItTaskFormField)
      workspace_id = filter_workspace_id(module_name, options[:filter_id])
      # For task module with no workspace_id, use global workspace
      workspace_id ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID if is_task_search

      context = workspace_id.present? ? current_context(workspace_id) : nil
      choices = is_task_search ? form_field.choices_hash_with_workspace(true, context) : form_field.choices_hash(true, workspace: context)

      needs_reordering = form_field.field_type == 'default_agent' || (is_task_search && form_field.name == 'owner_id')
      needs_reordering ? Dashboard::Widgets::CommonMethods.reorder_agent_choices(choices) : choices
    end

    def extract_workspace_id_from_filter(module_name, filter_id)
      filter_method = if Account.current.itsm_task_search? && module_name == 'task'
        'task_custom_filters'
      else
        "#{module_name}_filters"
      end
      filter = Account.current.send(filter_method).find_by(id: filter_id)
      filter&.workspace_id
    end

    def filter_groups_by_workspace(module_name, form_field, filter_id)
      groups = form_field.choices_hash(true)
      return groups unless filter_id&.integer?
      workspace_id = extract_workspace_id_from_filter(module_name, filter_id)
      return groups if workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      workspace_groups = Account.current.workspaces_from_cache_by_display_ids[workspace_id].groups_from_cache.map(&:id)
      groups.select { |group_id, _| workspace_groups.include? group_id }
    end

    # returns a hash which identifies the workspaces the currently logged in user has access to
    def workspaces_associated_to_user
      User.current.workspace_privileges.exclude_archived_ws.non_global.collect { |wp| [wp.workspace.display_id, wp.workspace.name] }.to_h
    end

    def get_journey_field_data(config_data)
      config_data[:sub_module_type].eql?(JOURNEY_ACTIVITY_TYPE) ? get_jny_activity_field_data(config_data) : get_jny_request_field_data(config_data[:category])
    end

    def get_jny_activity_field_data(config_data)
      category = config_data[:category]
      if category.eql?('journey_request_status')
        [nil, config_data[:options]['column_name'], get_journey_status_hash, get_jny_activity_category_label(category)]
      elsif category.eql?('status')
        [nil, category, get_jny_activity_status_hash, get_jny_activity_category_label(category)]
      elsif category.eql?('journey_request_type')
        [nil, config_data[:options]['column_name'], get_journey_type_hash, get_jny_activity_category_label(category)]
      elsif category.eql?('type')
        [nil, category, get_jny_activity_type_hash, get_jny_activity_category_label(category)]
      elsif category.eql?('assignee_id')
        [nil, category, get_jny_activity_assigned_to_data, get_jny_activity_category_label(category)]
      else
        []
      end
    end

    def get_jny_request_field_data(category)
      if category.eql?('status')
        [nil, category, get_journey_status_hash, I18n.t('journeys.fields.status')]
      elsif category.eql?('type')
        [nil, category, get_journey_type_hash, I18n.t('journeys.fields.type')]
      elsif category.eql?('requester_id')
        [nil, category, get_journey_initiator_data, I18n.t('journeys.fields.requester')]
      elsif category.eql?('owner_id')
        [nil, category, get_journey_owner_data, I18n.t('journeys.fields.owner')]
      else
        []
      end
    end

    def get_onboarding_field_data(category)
      if category.eql?('requester_id')
        [nil, category, get_onboarding_initiator_data, I18n.t('dashboard.widget.onbofb.initiated_by')]
      elsif category.eql?('status')
        [nil, category, get_onboarding_status_hash, I18n.t('dashboard.widget.onbofb.status')]
      else
        []
      end
    end

    def get_offboarding_field_data(category)
      if category.eql?('requester_id')
        [nil, category, get_offboarding_initiator_data, I18n.t('dashboard.widget.onbofb.initiated_by')]
      elsif category.eql?('status')
        [nil, category, get_offboarding_status_hash, I18n.t('dashboard.widget.onbofb.status')]
      else
        []
      end
    end

    def search_count_options
      options = {
        trends: @widget_trends,
        agg_options: @agg_options,
        limit: VIEW_ALL_LIMIT
      }
      options.merge!({ dashboard_id: @dashboard.id }) if @dashboard
      options
    end

    def department_choices(results)
      Itil::Department.where(id: results.map { |res| res['value'].to_i }).pluck(:id, :name).to_h
    end

    def parse_aggs_result(result, options, module_name, disable_redirection = false)
      options[2] = department_choices(result['results']) if options[4].eql? 'default_department'
      options[2] = custom_lookup_choices(result, module_name) if options[4].eql?('custom_lookup') && Itil::LookupMultiselectCommonMethods.lookup_feature_enabled?(module_name)
      data, sum = construct_data(result, options, module_name, disable_redirection)
      options[2] = options[2].to_h if options[2].is_a?(ActionController::Parameters)
      options[2].take(VIEW_ALL_LIMIT - result['results'].size).each do |choice|
        data << generate_data_hash(choice, disable_redirection, module_name)
      end if options[2] and VIEW_ALL_LIMIT > result['results'].size
      ((diff = (result['total'] - sum)) > 0) ? data << { id: 0, count: diff, label: I18n.t('common_js_translations.others'), disabled: true } : data
    end

    def generate_data_hash(choice, disable_redirection, module_name)
      hsh = { id: choice[0], count: 0, label: choice[1] }
      hsh.merge!(disabled: disable_redirection) if filters_v2?(module_name) && disable_redirection
      hsh
    end

    def construct_data(result, options, module_name, disable_redirection = false)
      sum = 0
      default_opts = default_options(options, disable_redirection)
      default_opts[:module_name] = module_name
      data = result['results'].each_with_object([]) do |values, arr|
        value = fetch_value(values, options)
        label = fetch_label(value, options, default_opts)
        if label
          sum += values['count']
          hsh = { id: value, count: values['count'], label: label }
          hsh.merge!(disabled: disable_redirection) if filters_v2?(module_name) && disable_redirection
          arr << hsh
        elsif value == 0 or value == -1
          sum += values['count']
          arr << { id: -1, count: values['count'], label: default_opts[:unassigned_label], disabled: default_opts[:is_disabled] }
        end
      end
      [data, sum]
    end

    def default_options(options, disable_redirection = false)
      opts = {}
      opts[:unassigned_label] = Dashboard::Widgets::CommonMethods.get_unassigned_label(options[1].to_s, options[3])
      opts[:is_disabled] = !(I18n.t('helpdesk.dashboard.summary.unassigned').eql?(opts[:unassigned_label])) || disable_redirection
      opts[:unassigned_fields] = UNASSIGNED_FILTER_FIELDS
      opts
    end

    def fetch_label(value, field_options, default_opts)
      if value.eql?(-1) && filters_v2?(default_opts[:module_name]) && default_opts[:unassigned_fields].include?(field_options[4])
        default_opts[:unassigned_label]
      else
        field_options[2].delete(value) || field_options[2].delete(value.to_s)
      end
    end

    def fetch_value(values, options)
      if options[4].eql?('custom_lookup')
        values['lookup_unassigned_value'] ? -1 : values['value'].split('_')[-1].to_i
      elsif options[4].eql?('default_department') && values['value'].eql?('0') # unassigned
        -1
      else
        value(values, options)
      end
    end

    def value(values, options)
      values['value'].integer? ? values['value'].to_i : options[2].keys.detect { |option| option.mb_chars.downcase.to_s.eql?(values['value']) }
    end

    def preview_trend(options)
      # nil to accommodate for the preview call for scorecard widget
      [{ id: nil, view: options[:filter_id], category: options[:category], sub_module_type: options[:sub_module_type], options: (options[:options].is_a?(String) ? JSON.parse(options[:options]) : options[:options]) }]
    end

    def es_widget_view_access?(widget)
      filter_id = widget.filter_id || widget.config_data[:filter_id]
      module_name = Dashboard::Constants::MODULE_TYPE_VS_NAME[widget.module_type]
      return true unless filter_id.is_a? Integer
      user_filter_ids = module_filters(module_name).map { |filter| filter[:id] }
      user_filter_ids.include?(filter_id) ? true : false
    end

    def custom_lookup_choices(result, module_name)
      return {} if result['results'].blank? || @form_field.data_source.blank?
      result['results'] = result['results'].map { |res| res if res['value'] && (lookup_field_name_match?(res['value']) || res['value'].eql?('-1')) }.compact
      unassigned_lookup_choices(result)
      values = result['results'].map { |res| res['value'].split('_')[-1] if res['value'] != '-1' }.compact
      lookup_datasource_values(module_name, values)
    end

    def lookup_datasource_values(module_name, values)
      if Account.current.custom_lookup_supported_for?(module_name) && @form_field.bo_lookup?
        LookupFields::ViewHandler.bo_source_values(@form_field.bo_id, values).to_h
      else
        LookupFields::ViewHandler.get_datasource_value(@form_field.data_source, values).to_h
      end
    end

    # When supplementary unassigned count (lookup_unassigned_value: true) is present, removes redundant
    # ES unassigned markers (sentinel + missing bucket) to prevent double-counting in construct_data.
    def unassigned_lookup_choices(result)
      unassigned_choice = "#{Ticket::ApiTicketHelper.display_name(@form_field.name)}_#{Search::Utils::FIELD_ID_VALUE_SEPARATOR}_#{Search::Utils::UNASSIGNED_VALUE}"
      return reject_redundant_unassigned(result, unassigned_choice) if result['results'].any? { |res| res['lookup_unassigned_value'] }
    end

    def reject_redundant_unassigned(result, unassigned_choice)
      result['results'].reject! { |res| !res['lookup_unassigned_value'] && (res['value'] == unassigned_choice || res['value'] == '-1') }
    end

    def lookup_field?(field, category)
      (field.is_a?(Helpdesk::TicketField) || field.is_a?(Itil::ChangeField)) && field.prefered_ff_col == category
    end

    def module_filters(module_name)
      if module_name.eql?(:onboarding)
        filter_name = 'custom_onboarding_request_filters'
        args = { filter_name: :my_request_filters, filter_params: [ User.current, :onboardingrequest, Account.current] }
      elsif module_name.eql?(:offboarding)
        filter_name = 'custom_offboarding_request_filters'
        args = { filter_name: :my_request_filters, filter_params: [ User.current, :offboardingrequest, Account.current] }
      elsif module_name.eql?(:journey)
        filter_name = 'custom_journey_request_filters'
        journey_filters = Dashboard::Services::Journey.new(current_account: Account.current, current_user: User.current).custom_journey_filters
        return instance_variable_get("@#{filter_name}") || instance_variable_set("@#{filter_name}", journey_filters)
      elsif module_name.eql?(:task)
        filter_name = 'task_custom_filters'
        args = { filter_name: :my_task_filters, filter_params: [ User.current ] }
      else
        filter_name = "#{module_name}_filters"
        args = Dashboard::Widgets::CommonMethods.ticket?(Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]) ? { filter_name: :my_ticket_filters, filter_params: [ User.current ] } : { filter_name: :my_filters, filter_params: [ User.current, module_name] }
      end
      instance_variable_get("@#{filter_name}") || instance_variable_set("@#{filter_name}", Account.current.safe_send(filter_name).safe_send(args[:filter_name], *args[:filter_params]))
    end

    def lookup_field_name_match?(search_value)
      search_value.split('_')[0..-2].join('_').eql?(Ticket::ApiTicketHelper.display_name(@form_field.name)) ||
          search_value.eql?("#{Ticket::ApiTicketHelper.display_name(@form_field.name)}_#{Search::Utils::FIELD_ID_VALUE_SEPARATOR}_#{Search::Utils::UNASSIGNED_VALUE}")
    end

    def filter_workspace_id(module_name, filter_id)
      # Don't remove @my_filters here, this will be used to fetch filters of PCR in edit mmode.
      # ref def filter_scoper (board_concern.rb)
      filters = instance_variable_get("@#{module_name}_filters") || @my_filters
      filters&.detect { |x| x.id == filter_id }&.workspace_id || @options[:workspace_id]
    end

    class << self
      include Dashboard::Widgets::WidgetConfigValidationMethods

      def valid_config?(options)
        validate_filter_id_and_type(options[:filter_id], options[:module_type].to_i) ? true : ERROR_OPTIONS
      end
    end
  end
end
