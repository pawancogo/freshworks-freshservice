# frozen_string_literal: true

module Dashboard::Widgets
  module TrendCountMethods
    include Dashboard::Constants
    include TimeHelperMethods
    include Dashboard::Widgets::FreshvisualMethods
    include Itil::ApprovalHelperMethods
    include Itil::ApiApprovalsConstants

    DEFAULT_TREND = %w[unresolved overdue due_today on_hold open new].deep_freeze
    AGGREGATION_ERROR_RESPONSE = { 'total' => -1, 'results' => [] }
    MULTI_AGGREGATION_ERROR_RESPONSE = { 'total' => 0, 'results' => [] }
    LATEST_3_ACHIEVEMENTS = 3
    LATEST_4_ACHIEVEMENTS = 4

    private

    def filtered_doc_count(filter_type, module_type, options = {})
      data_val = {}
      module_type = module_type.to_i
      module_name = MODULE_TYPE_VS_STR_NAME[module_type]
      action_hash = build_action_hash(filter_type, module_type, data_val, options[:sub_filter_id], !options[:group_by].nil?, options[:sub_module_type])
      return { count: data_val[:"#{filter_type}"], module_url: data_val["#{filter_type}url".underscore.to_sym] } unless options[:group_by]
      filtered_doc_for_category_widget(filter_type, module_name, module_type, options, action_hash, data_val)
    end

    def filtered_doc_for_category_widget(filter_type, module_name, module_type, options, action_hash, data_val)
      return {} if Account.current.itsm_task_search? && module_name.eql?('task')
      return filtered_doc_for_journey_category_widget(filter_type, module_name, module_type, options, action_hash, data_val) if module_name.eql?('journey')
      return filtered_doc_for_onb_ofb_category_widget(filter_type, module_name, module_type, options, action_hash, data_val) if module_name.eql?('onboarding') || module_name.eql?('offboarding')
      workspace_id = fetch_filter_workspace_id(action_hash) || options[:workspace_id]
      mod_field = get_dropdown_fields(module_name, options, workspace_id)
      return {} if mod_field.nil?
      group_by = Dashboard::Widgets::CommonMethods.get_group_by_field(options[:group_by], mod_field, module_type, module_name)
      filter_params = { data_hash: action_hash.to_json, group_by: group_by, raw_query: true, workspace_id: workspace_id }
      resultant = get_filter_data(module_type, module_name, filter_params)
      items_count = resultant.values.inject(0, :+)
      unassigned_label = Dashboard::Widgets::CommonMethods.get_unassigned_label(group_by, mod_field.try(:translated_label))
      choices = mod_field.lookup_field? ? lookup_field_choices(mod_field, resultant.keys, module_name) : get_choices(mod_field, workspace_id)
      grouped_items_hsh = build_grouped_items_hash(resultant, unassigned_label, choices)
      choices.each_with_object([]) { |(id, label), _arr| grouped_items_hsh << { id: id, label: label, count: 0 } }

      module_name = MODULE_TYPE_VS_STR_NAME[module_type]
      { filter_type: filter_type, category_type: mod_field.name, category_label: mod_field.translated_label,
        module_type: module_name.pluralize, chart_details: grouped_items_hsh, items_count: items_count,
        module_url: data_val["#{filter_type}url".underscore.to_sym] }
    end

    def filtered_doc_for_journey_category_widget(filter_type, module_name, module_type, options, action_hash, data_val)
      return {} unless Dashboard::Constants::SPECIAL_CATEGORIES['journey'].include?(options[:group_by])
      filter_params = { data_hash: action_hash.to_json, group_by: options[:group_by], raw_query: true }
      resultant = get_filter_data(module_type, module_name, filter_params)
      items_count = resultant.values.sum
      translated_label, choices = get_journey_grouping_config(options[:group_by], options[:sub_module_type])
      unassigned_label = Dashboard::Widgets::CommonMethods.get_unassigned_label(options[:group_by], translated_label)
      grouped_items_hsh = build_grouped_items_hash(resultant, unassigned_label, choices)
      choices.each_with_object([]) { |(id, label), _arr| grouped_items_hsh << { id: id, label: label, count: 0 } }
      module_name = MODULE_TYPE_VS_STR_NAME[module_type]
      { filter_type: filter_type, category_type: options[:group_by], category_label: translated_label, options: options[:options],
        module_type: module_name.pluralize, chart_details: grouped_items_hsh, items_count: items_count,
        module_url: data_val["#{filter_type}url".underscore.to_sym] }
    end

    def get_journey_grouping_config(group_by, sub_module_type)
      sub_module_type.eql?(JOURNEY_ACTIVITY_TYPE) ? get_jny_activity_grouping_config(group_by) : get_jny_request_grouping_config(group_by)
    end

    def get_jny_activity_grouping_config(group_by)
      case group_by
      when 'journey_request_status'
        [get_jny_activity_category_label(group_by), get_journey_status_hash]
      when 'status'
        [get_jny_activity_category_label(group_by), get_jny_activity_status_hash]
      when 'journey_request_type'
        [get_jny_activity_category_label(group_by), get_journey_type_hash]
      when 'type'
        [get_jny_activity_category_label(group_by), get_jny_activity_type_hash]
      when 'assignee_id'
        [get_jny_activity_category_label(group_by), get_jny_activity_assigned_to_data]
      end
    end

    def get_jny_request_grouping_config(group_by)
      case group_by
      when 'status'
        [I18n.t('journeys.fields.status'), get_journey_status_hash]
      when 'type'
        [I18n.t('journeys.fields.type'), get_journey_type_hash]
      when 'requester_id'
        [I18n.t('journeys.fields.requester'), get_journey_initiator_data]
      when 'owner_id'
        [I18n.t('journeys.fields.owner'), get_journey_owner_data]
      end
    end

    def filtered_doc_for_onb_ofb_category_widget(filter_type, module_name, module_type, options, action_hash, data_val)
      return {} unless %w(status requester_id).include?(options[:group_by])
      filter_params = { data_hash: action_hash.to_json, group_by: options[:group_by], raw_query: true }
      resultant = get_filter_data(module_type, module_name, filter_params)
      items_count = resultant.values.inject(0, :+)
      if options[:group_by].eql?('status')
        translated_label = I18n.t('dashboard.widget.onbofb.status')
        unassigned_label = Dashboard::Widgets::CommonMethods.get_unassigned_label(options[:group_by], translated_label)
        choices = module_name.eql?('onboarding') ? get_onboarding_status_hash : get_offboarding_status_hash
      elsif options[:group_by].eql?('requester_id')
        translated_label = I18n.t('dashboard.widget.onbofb.initiated_by')
        unassigned_label = Dashboard::Widgets::CommonMethods.get_unassigned_label(options[:group_by], translated_label)
        choices = module_name.eql?('onboarding') ? get_onboarding_initiator_data : get_offboarding_initiator_data
      end
      grouped_items_hsh = build_grouped_items_hash(resultant, unassigned_label, choices)
      choices.each_with_object([]) { |(id, label), _arr| grouped_items_hsh << { id: id, label: label, count: 0 } }
      module_name = MODULE_TYPE_VS_STR_NAME[module_type]
      { filter_type: filter_type, category_type: options[:group_by], category_label: translated_label,
        module_type: module_name.pluralize, chart_details: grouped_items_hsh, items_count: items_count,
        module_url: data_val["#{filter_type}url".underscore.to_sym] }
    end

    def get_choices(dropdown, workspace_id)
      current_context = workspace_id.present? ? current_context(workspace_id) : nil
      choices = dropdown.try(:choices_hash, true, workspace: current_context)
      choices = Itil::Department.get_departments.collect { |dept| [dept[0], dept[1]] }.to_h if dropdown.field_type.eql?('default_department')
      choices = Dashboard::Widgets::CommonMethods.reorder_agent_choices(choices) if dropdown.field_type.eql?('default_agent')
      choices
    end

    def lookup_field_choices(field, values, module_name)
      (Account.current.custom_lookup_supported_for?(module_name) && field.bo_lookup?) ? LookupFields::ViewHandler.bo_source_values(field.bo_id, values).to_h : LookupFields::ViewHandler.get_datasource_value(field.data_source, values).to_h
    end

    def get_dropdown_fields(module_name, options, workspace_id)
      if  options[:group_by] == 'workspace_id'
        module_fields = Account.current.public_send("#{module_name}_fields_from_cache")
      else
        cache_workspace_id = Workspace.single_workspace_mode ? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID : workspace_id.to_i
        context = Account.current.workspaces_from_cache_by_display_ids.fetch(cache_workspace_id) { Account.current.workspaces_from_cache_by_display_ids[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }
        module_fields = context.public_send("#{module_name}_fields_from_cache")
      end
      module_fields.detect { |field| field if (field.dom_type == 'dropdown_blank' || field.dom_type == 'dropdown') && field.name == options[:group_by] }
    end

    def get_filter_data(module_type, module_name, filter_params)
      if Dashboard::Widgets::CommonMethods.ticket?(module_type)
        resultant = default_scoper.filter_records(params: filter_params, filter: 'Helpdesk::Filters::CustomTicketFilter').count
      elsif module_name.eql?('onboarding')
        resultant = onb_scoper.filter_records(params: filter_params, filter: 'Onboarding::Filters::CustomRequestFilter').count
      elsif module_name.eql?('offboarding')
        resultant = ofb_scoper.filter_records(params: filter_params, filter: 'Offboarding::Filters::CustomRequestFilter').count
      elsif module_name.eql?('journey')
        resultant = {}
      else
        filter_props = "Itil::Filters::Custom#{module_name.camelize}Filter"
        resultant = itil_scoper(module_name).filter_records(params: filter_params, filter: filter_props).count
      end
      resultant
    end

    def build_grouped_items_hash(resultant, unassigned_label, choices)
      resultant.each_with_object([]) do |(id, count), arr|
        arr << (id.nil? ? { id: -1, label: unassigned_label, count: count } : { id: id, label: CGI.unescapeHTML(choices[id].to_s), count: count })
        choices.delete id
      end
    end

    # TODO: Remove the feature check after Ember dashboard GA
    def get_leaderboard_details
      @mini_list_leaderboard = {}
      support_score = SupportScore.new
      current_time = Time.now.in_time_zone(Account.current.time_zone)
      category_list.each do |category|
        user = agents_leaderboard_scoper(current_time.beginning_of_month, current_time.end_of_month).send(category.eql?(:mvp) ? :all : category)&.first&.user
        next unless user
        json = user.as_json
        json[:user_image] = user.avatar_url_with_expiry
        @mini_list_leaderboard[category] = json
      end
      @mini_list_leaderboard
    end

    def get_agent_availability_count
      available_agents_count = @group.round_robin_queue.size
      unavailable_agents_count = @group.assignable_agent_groups.select(:user_id).count - available_agents_count
      { available: available_agents_count, unavailable: unavailable_agents_count, group: @group.name }
    end

    def get_agent_availability_details
      return {} if (agent_ids = @group.assignable_agent_groups.pluck(:user_id).map(&:to_s)).empty?
      all_agents = Account.current.agents
                          .where(user_id: agent_ids).includes(user: :avatar)
                          .reorder(available: :desc).order(Arel.sql("field(user_id, #{agent_ids.join(',')})"))
                          .select('users.id', 'users.name', :user_id, :active_since, :available, :availability_mode)
      build_agent_hash(all_agents)
    end

    def build_agent_hash(agents)
      result = {}
      agent_ids_in_queue = @group.round_robin_queue
      result[:agents] = agents.map do |agent|
        {
          name: agent.user.name,
          id: agent.user.id,
          avatar_url: agent.user.avatar_url_with_expiry(:thumb, nil, 300),
          available: agent_ids_in_queue.include?(agent.id.to_s),
          availability_mode: agent.availability_mode,
          since: agent.active_since.nil? ? 'NA' : I18n.t('since_time', time_words: get_active_time_duration(agent)).capitalize
        }
      end
      result[:name] = @group.try(:name)
      result[:id] = @group.try(:id)
      result
    end

    def get_achievement_details
      quests = @current_context.quests # get quests active for the given account/ws
      limit = LATEST_3_ACHIEVEMENTS
      badge_selector = :name
      user_achievements = User.current.achieved_quests.includes(:quest).where(quest_id: quests.map(&:id)).order(updated_at: :desc).limit(limit) if quests
      user_quests = []
      user_achievements.each do |achievement|
        quest = achievement.quest
        q = quest.as_json
        q[:badge] = quest.badge[badge_selector]
        user_quests.push(q)
      end
      @quest_meta['quests'] = user_quests
      @quest_meta.as_json
    end

    def get_approval_details
      if Account.current.approvals_writes_to_service?
        homepage_approvables = Itil::Approval::HOMEPAGE_DASHBOARD_APPROVABLES.dup
        homepage_approvables -= ['Itil::Change'] if sorted_key_exists?
        user_id = User.current.id if User.current&.id?
        req_body = {
          scopes: [
            {
              name: 'portal_pending_approvals',
              arguments: {
                user_id: user_id,
                approvable_types: homepage_approvables
              }
            }
          ]
        }
        result = ::Approval::ApprovalActionService.call(params: req_body, parent_obj: nil, options: {}, action: :approvals_count_by_scope)
        result.success? ? { count: result.response[:count] } : 0
      else
        { count:  approval_scoper.requested_approvals.count }
      end
    end

    def approval_scoper
      sorted_key_exists? ? Itil::Approval.ticket_approvals : Itil::Approval.itil_approvals
    end

    def sorted_key_exists?
      return BaseRedis.sorted_key_exists(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, Account.current.id)
    end

    def category_list
      categories = [:mvp, :sharpshooter, :speed]
      categories.insert(1, :love) if Account.current.features_included?(:surveys)
      categories
    end

    def build_action_hash(filter_type, module_type, data_val, sub_filter_id, is_barchart, sub_module_type)
      # Builds the action hash to get chart_details for barchart and piechart
      # [{"condition"=>"due_by", "operator"=>"due_by_op", "value"=>1}, {"condition"=>"spam", "operator"=>"is", "value"=>false}, {"condition"=>"deleted", "operator"=>"is", "value"=>false}, {"condition"=>"created_at", "operator"=>"is_greater_than", "value"=>"six_months"}]
      case module_type
      when MODULE_NAME_VS_TYPE[:ticket]
        action_hash = build_ticket_action_hash(filter_type, is_barchart, data_val)
      when MODULE_NAME_VS_TYPE[:task]
        build_task_data_val(filter_type, sub_filter_id, data_val)
      when MODULE_NAME_VS_TYPE[:onboarding]
        action_hash = build_onb_action_hash(filter_type, is_barchart, data_val)
      when MODULE_NAME_VS_TYPE[:offboarding]
        action_hash = build_ofb_action_hash(filter_type, is_barchart, data_val)
      when MODULE_NAME_VS_TYPE[:journey]
        action_hash = build_journey_action_hash(filter_type, is_barchart, data_val, sub_module_type)
      else
        action_hash = build_itil_module_action_hash(filter_type, module_type, is_barchart, data_val)
      end
      action_hash
    end

    def build_ticket_action_hash(filter_type, is_barchart, data_val)
      action_hash = default_filter?(filter_type) ? default_filter_data(filter_type) : custom_filter_data(filter_type.to_i)
      unless is_barchart
        filter_params = action_hash.is_a?(Array) ? { data_hash: action_hash.to_json } : { advanced_data_hash: action_hash }
        data_val[:"#{filter_type}"] = default_scoper.filter_records(params: filter_params, filter: 'Helpdesk::Filters::CustomTicketFilter').count
      end
      data_val["#{filter_type}url".underscore.to_sym] = Ticket::PathHelper.ticket_filter_view_path
      action_hash
    end

    def build_task_data_val(filter_type, sub_filter_id, data_val)
      sub_filter_id = TASK_TYPE_VS_NAME[sub_filter_id.to_i]
      data_val[:"#{filter_type}"] = task_count(filter_type, sub_filter_id)
      data_val[:"#{filter_type}url"] = '/a/tasks/view/'
    end

    def build_onb_action_hash(filter_type, is_barchart, data_val)
      action_hash = default_filter?(filter_type) ? default_onb_filter_data(filter_type) : custom_onb_filter_data(filter_type.to_i)
      unless is_barchart
        filter_params = { data_hash: action_hash.to_json }
        data_val[:"#{filter_type}"] = onb_scoper.filter_records(params: filter_params, filter: 'Onboarding::Filters::CustomRequestFilter').count
      end
      data_val["#{filter_type}url".underscore.to_sym] = "#{Ember::PathConstants::ONBOARDING_REQUEST_LIST_PATH}/view/"
      action_hash
    end

    def build_ofb_action_hash(filter_type, is_barchart, data_val)
      action_hash = default_filter?(filter_type) ? default_ofb_filter_data(filter_type) : custom_ofb_filter_data(filter_type.to_i)
      unless is_barchart
        filter_params = { data_hash: action_hash.to_json }
        data_val[:"#{filter_type}"] = ofb_scoper.filter_records(params: filter_params, filter: 'Offboarding::Filters::CustomRequestFilter').count
      end
      data_val["#{filter_type}url".underscore.to_sym] = "#{Ember::PathConstants::OFFBOARDING_REQUEST_LIST_PATH}/view/"
      action_hash
    end

    def build_journey_action_hash(filter_type, is_barchart, data_val, sub_module_type)
      sub_module_type.eql?(JOURNEY_ACTIVITY_TYPE) ? build_journey_activity_action_hash(filter_type, is_barchart, data_val) : build_jny_req_action_hash(filter_type, is_barchart, data_val)
    end

    def build_journey_activity_action_hash(filter_type, is_barchart, data_val)
      action_hash = default_filter?(filter_type) ? default_journey_activity_filter_data(filter_type) : custom_journey_activity_filter_data(filter_type.to_i)
      unless is_barchart
        { data_hash: action_hash.to_json }
        data_val[:"#{filter_type}"] = 0
      end
      data_val["#{filter_type}url".underscore.to_sym] = "#{Ember::PathConstants::JOURNEYS_REQUEST_ACTIVITY_LIST_PATH}/view/"
      action_hash
    end

    def build_jny_req_action_hash(filter_type, is_barchart, data_val)
      action_hash = default_filter?(filter_type) ? default_journey_filter_data(filter_type) : custom_journey_filter_data(filter_type.to_i)
      unless is_barchart
        { data_hash: action_hash.to_json }
        data_val[:"#{filter_type}"] = 0
      end
      data_val["#{filter_type}url".underscore.to_sym] = "#{Ember::PathConstants::JOURNEYS_REQUEST_LIST_PATH}/view/"
      action_hash
    end

    def build_itil_module_action_hash(filter_type, module_type, is_barchart, data_val)
      itil_scoper = MODULE_TYPE_VS_STR_NAME[module_type]
      action_hash = default_filter?(filter_type) ? default_itil_filter_data(filter_type, itil_scoper) : custom_itil_filter_data(filter_type.to_i, itil_scoper)
      unless is_barchart
        filter_params = { data_hash: action_hash.to_json }
        data_val[:"#{filter_type}"] = itil_scoper(itil_scoper).filter_records(params: filter_params, filter: "Itil::Filters::Custom#{itil_scoper.camelize}Filter").count
      end
      if filter_type.integer? && !filter_type.to_i.zero?
        data_val["#{filter_type}url".underscore.to_sym] = "/itil/#{itil_scoper}s/view/"
      else
        data_val["#{filter_type}url".underscore.to_sym] = "/itil/#{itil_scoper}s/filter/"
      end
      action_hash
    end

    def custom_filter_data(filter_type)
      ticket_filter = Account.current.ticket_filters.find_by(id: filter_type)
      return [] unless ticket_filter.is_a?(Helpdesk::Filters::CustomTicketFilter)
      ticket_filter.data[:advanced_data_hash] || ticket_filter.data[:data_hash]
    end

    def custom_onb_filter_data(filter_type)
      onb_filter = Account.current.custom_onboarding_request_filters.find_by(id: filter_type)
      onb_filter ? onb_filter.data[:data_hash] : []
    end

    def custom_ofb_filter_data(filter_type)
      ofb_filter = Account.current.custom_offboarding_request_filters.find_by(id: filter_type)
      ofb_filter ? ofb_filter.data[:data_hash] : []
    end

    def custom_journey_filter_data(filter_type)
      journey_filter = Account.current.custom_journey_request_filters.find_by(id: filter_type)
      return [] unless journey_filter
      handle_journey_filter_data(journey_filter.data[:data_hash])
    end

    def custom_journey_activity_filter_data(filter_type)
      journey_activity_filter = Account.current.custom_journey_request_activity_filters.find_by(id: filter_type)
      return [] unless journey_activity_filter
      handle_journey_filter_data(journey_activity_filter.data[:data_hash])
    end

    def handle_journey_filter_data(filter_data)
      filter_data.each do |f|
        f['condition'] = f.dig('options', 'column_name') || f['condition']
        f['value'] = (JSON.parse(f['value']) rescue f['value']) if f['value'].is_a?(String)
        f['value'] = f['value'].map { |v| v['id'] } if f['value'].is_a?(Array) && f['value'].first.is_a?(Hash)
      end
    end

    def default_filter_data(filter_type)
      Helpdesk::Filters::CustomTicketFilter.new.default_filter(filter_type.to_s)
    end

    def default_onb_filter_data(filter_type)
      Onboarding::Filters::CustomRequestFilter.new.default_filter(filter_type.to_s)
    end

    def default_ofb_filter_data(filter_type)
      Offboarding::Filters::CustomRequestFilter.new.default_filter(filter_type.to_s)
    end

    def default_journey_filter_data(filter_type)
      ListView::Configs::Journeys::JourneyRequestConfig.new('journeys.journey_request').default_filter(filter_type.to_s)
    end

    def default_journey_activity_filter_data(filter_type)
      ListView::Configs::Journeys::JourneyRequestActivityConfig.new('journeys.journey_request_activity').default_filter(filter_type.to_s)
    end

    def default_itil_filter_data(filter_type, itil_scoper)
      Itil::Filters.const_get("Custom#{itil_scoper.capitalize}Filter").new.default_filter(filter_type.to_s)
    end

    def custom_itil_filter_data(filter_type, itil_scoper)
      itil_filter = Account.current.send("#{itil_scoper}_filters").find_by(id: filter_type)
      itil_filter ? (itil_filter.data[:advanced_data_hash] || itil_filter.data[:data_hash]) : []
    end

    def default_filter?(filter_type)
      filter_type.to_i == 0
    end

    def task_count(filter_name, task_filter_id)
      current_user = User.current
      module_val = Itil::ItTask.permissible_taskable_types

      # my tasks filter condtion- since  alltasks & task on my tickets are not viable to implement
      local_scope = Account.current.itil_tasks.by_module(module_val).mytasks(current_user)

      case task_filter_id
      when :duetoday, :overdue, :upcoming
        local_scope.my_tasks(current_user).public_send(task_filter_id).count
      when :completed
        local_scope.my_completed_tasks(current_user).count
      end
    end

    def get_freshvisual_auth_token(widget_type, group_or_agent, duration, options = {})
      identifier = FRESHVISUALS_CONFIG['resource_identifier'][widget_type]
      group_or_agent = Account.current.groups_from_cache.find { |group| group.id == group_or_agent.to_i }.name unless group_or_agent.eql?('-1')
      payload = get_payload(User.current, identifier, group_or_agent, duration, widget_type, options)
      token = JWT.encode(payload, WorkspaceStrategies::Helpers::Analytics.fetch('client_secret'), 'HS256')
      { "url": FRESHVISUALS_CONFIG['base_url'] + '/?auth=' + token + '&appName=' + WorkspaceStrategies::Helpers::Analytics.fetch('client_name') }
    end

    def get_active_time_duration(agent)
      # if login time is greater than last stored active_since for an available agent, since_time = login time
      return unless agent.active_since
      if agent[:available] && agent.user.current_login_at.present? && agent.user.current_login_at > agent.active_since
        since_time = agent.user.current_login_at
      else
        since_time = agent.active_since
      end
      timediff_in_words(Time.zone.now - since_time)
    end

    def agents_leaderboard_scoper(start_time, end_time)
      @current_context.support_scores.by_performance.user_score({ conditions: ['user_id is not null'] }).created_at_inside(start_time, end_time)
    end

    def fetch_filter_workspace_id(action_hash)
      ws_id = action_hash.find { |hash| hash['condition'] == 'workspace_id' }.try(:fetch, 'value', nil)
      return Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s if Account.current.msp_ws_multi_select? && ws_id.to_s.split(',').size > 1
      ws_id
    end
  end
end
