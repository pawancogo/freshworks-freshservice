# frozen_string_literal: true

module Dashboard::Widgets
  class TrendCount < Base
    include Dashboard::Widgets::TrendCountMethods

    attr_accessor :es_enabled, :filter_condition, :trends, :widget_type, :view_type

    def initialize(es_enabled, options = {})
      @es_enabled = es_enabled
      @trends = options[:trends]
      @group = options[:group] if options[:group]
      @fetch_details = options[:fetch_details] if options[:fetch_details]
      @view_type = options[:view_type]
    end

    def fetch_count_for_es_widgets
      trends.each_with_object({}) do |trend, obj|
        next if trend.nil?
        es_widget_details = filtered_doc_count(trend[:view], trend[:module_type], group_by: trend[:category], sub_filter_id: trend[:sub_filter_id], workspace_id: trend[:workspace_id], sub_module_type: trend[:sub_module_type], options: trend[:options])
        if trend[:id].nil?
          # preview data id will be null as widget is newly added so setting to 0 explicitly and checking
          obj.merge!(es_widget_details)
        else
          obj.merge!({ "#{trend[:id]}" => es_widget_details })
        end
      end
    end

    # this handles both es and db methods internally. Existing methods.
    def fetch_count_for_score_card
      trends.each_with_object({}) do |counter_type, type|
        next if counter_type.nil?
        score_card_details = filtered_doc_count(counter_type[:view], counter_type[:module_type], sub_filter_id: counter_type[:sub_filter_id], sub_module_type: counter_type[:sub_module_type])
        if counter_type[:id].nil?
          type.merge!(score_card_details)
        else
          type.merge!({ "#{counter_type[:id]}" => score_card_details })
        end
      end
    end

    def fetch_agent_availability
      groups = fetch_groups
      trends.each_with_object({}) do |counter_type, type|
        @group = groups[counter_type[:group].to_i]
        if counter_type[:id].nil?
          type.merge!(get_agent_availability_count)
        else
          type.merge!({ counter_type[:id] => get_agent_availability_count })
        end
      end
    end

    def fetch_agent_availability_details
      groups = fetch_groups
      trends.each_with_object({}) do |counter_type, type|
        @group = groups[counter_type[:group].to_i]
        if counter_type[:id].nil?
          type.merge!(get_agent_availability_details)
        else
          type.merge!({ counter_type[:id] => get_agent_availability_details })
        end
      end
    end

    # fetch_leaderboard_details, fetch_achievement_details, fetch_approval_details
    [:leaderboard, :achievement].each do |widget|
      define_method "fetch_#{widget}_details" do
        trends.each_with_object({}) do |counter_type, type|
          fetch_ws_meta(counter_type[:workspace_id], widget)
          type.merge!({"#{counter_type[:id]}" => {error: WIDGET_INACCESSIBLE} }) and next if (@quest_meta.nil? && widget.eql?(:achievement)) || (!User.current.workspace_privileges_from_cache.key?(counter_type[:workspace_id].to_i) && widget.eql?(:leaderboard))
          widget_data = send("get_#{widget}_details")
          if counter_type[:id].nil? # preview
            type.merge!(widget_data)
          else
            type.merge!({ ("#{counter_type[:id]}") => widget_data }) # widget_data
          end
        end
      end
    end

    def fetch_approval_details
      trends.each_with_object({}) do |counter_type, type|
        widget_data = get_approval_details
        if counter_type[:id].nil? # preview
          type.merge!(widget_data)
        else
          type.merge!({ ("#{counter_type[:id]}") => widget_data }) # widget_data
        end
      end
    end

    def fetch_freshvisual
      trends.each_with_object({}) do |counter_type, type|
        # '-1' would be added in config_data[:group] value when widget has been created in the name of agent.we don't need to
        # validate that during downgrade/group level changes
        next if !counter_type[:group].eql?('-1') && !group_privilege_check(counter_type[:group])
        auth_token = get_freshvisual_auth_token(counter_type[:widget_type], counter_type[:group], counter_type[:duration], {view_type: @view_type})
        if counter_type[:id].nil? # preview
          type.merge!(auth_token)
        else
          # widget_data
          type.merge!({ ("#{counter_type[:id]}") => auth_token })
        end
      end
    end

    private

    def fetch_groups
      group_ids = trends.map { |trend| trend[:group] }
      group_ids ? Account.current.groups.round_robin_groups.select(:id, :name, :account_id).where(id: group_ids).index_by(&:id) : {}
    end

    def group_privilege_check(group_id)
      current_user = User.current
      workspace_id = Account.current.groups.find_by(id: group_id)&.workspace_id
      return true if workspace_id.nil?
      workspace_permission = current_user.workspace_privileges.find_by(workspace_id: workspace_id)
      return true if workspace_permission.nil?
      return true if workspace_permission.all_tickets_permission || ((workspace_permission.group_tickets_permission || workspace_permission&.assigned_tickets_permission) && current_user.agent_groups.where('group_id=?', group_id.to_i).any?)
    end

    def fetch_ws_meta(ws_id, widget_type)
      @current_context = Account.current.workspaces_from_cache_by_display_ids[ws_id.to_i]
      return unless widget_type.eql?(:achievement)
      ActiveRecord::Associations::Preloader.new(records: Array(@current_context), associations: [:quests]).call
      @quest_meta = user_ws_privileges[ws_id.to_i]
    end

    def user_ws_privileges
      @user_ws_privileges ||= begin
        workspace_ids = trends.map { |trend| trend[:workspace_id] }
        ws_privileges = User.current.agent.workspace_privileges.non_global.exclude_archived_ws.where(workspace_id: workspace_ids).includes(:level)
        ws_privileges.each_with_object({}) do |ws_priv, hsh|
          hsh[ws_priv.workspace_id] = { current_level: ws_priv.level, current_points: ws_priv.points, next_level: ws_priv.next_level }
        end
      end
    end
  end
end

# ----- Sample calls -----
# Dashboard::Widgets::TrendCount.new(false,{:filter_options => {:group_id => [1,2]}}).fetch_count
# Dashboard::Widgets::TrendCount.new(false,{:filter_options => {:group_id => [1,3], :product_id => [1,2]}}).fetch_count
# Dashboard::Widgets::TrendCount.new(false).fetch_count
