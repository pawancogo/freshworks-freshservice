# frozen_string_literal: true

module Dashboard
  module Helpers
    module WidgetHelper
      include Task::TaskFiltersHelper

      def build_filter_list(filters)
        filter_array = []
        filters.each do |filter|
          filter_array << filter[:id]
        end
        filter_array
      end

      def ticket_module_filter_list
        custom_filter = Account.current.safe_send(:ticket_filters).my_ticket_filters(User.current).map do |filter|
          { id: filter.id.to_s }
        end
        default_filter = ::Ticket::TicketsFilter.default_views_without_spam_delete.map do |filter|
          {id: filter[:id]}
        end
        filters = [custom_filter, default_filter, my_dashboard_hidden_filters].reduce([], :concat)
        build_filter_list(filters)
      end

      def my_dashboard_hidden_filters
        return [] unless widget_id == Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard']
        ::Ticket::TicketsFilter::MY_DASHBOARD_HIDDEN_FILTERS.map do |filter|
          { id: filter }
        end
      end

      def itil_custom_filters(module_name)
        Account.current.safe_send("#{module_name}_filters").my_filters(User.current, module_name)
      end

      def itil_default_filters(module_name)
        "#{module_name.to_s.classify}::Filter".constantize.default_views_without_spam_delete
      end

      def itil_filter_list(module_name)
        custom_filter = itil_custom_filters(module_name).map do |filter|
          { id: filter.id.to_s }
        end
        default_filter = itil_default_filters(module_name).map do |filter|
          { id: filter[:id] }
        end
        filters = default_filter.concat(custom_filter)
        build_filter_list(filters)
      end

      def onboarding_filter_list
        list = []
        Account.current.safe_send(:custom_onboarding_request_filters).my_request_filters(User.current, :onboardingrequest, Account.current).map do |filter|
          list << filter.id.to_s
        end
        Onboarding::Filter.default_views.map do |filter|
          list << filter[:id]
        end
        list << Onboarding::Filter::MY_DASHBOARD_HIDDEN_FILTERS
        list.flatten.uniq
      end

      def offboarding_filter_list
        list = []
        Account.current.safe_send(:custom_offboarding_request_filters).my_request_filters(User.current, :offboardingrequest, Account.current).map do |filter|
          list << filter.id.to_s
        end
        Offboarding::Filter.default_views.map do |filter|
          list << filter[:id]
        end
        list << Offboarding::Filter::MY_DASHBOARD_HIDDEN_FILTERS
        list.flatten.uniq
      end

      def journey_filter_list
        list = []
        journey_dashboard_service = Dashboard::Services::Journey.new(current_account: Account.current, current_user: User.current)
        journey_dashboard_service.custom_journey_filters.map do |filter|
          list << filter.id.to_s
        end
        journey_dashboard_service.default_journey_filters.map do |filter|
          list << filter[:id]
        end
        list << Journeys::Filter::MY_DASHBOARD_HIDDEN_FILTERS
        list.flatten.uniq
      end

      def task_filter_list
        list = []
        # Add custom task filters
        Account.current.safe_send(:task_custom_filters).my_task_filters(User.current).each do |filter|
          list << filter.id.to_s
        end
        # Add default task filters
        Task::Filters::CustomTaskFilter.default_views.each do |filter_view|
          list << filter_view[:id]
        end
        list.flatten.uniq
      end

      def category_list(module_name) # used for barchart and piechart
        categories = []
        return Dashboard::Constants::SPECIAL_CATEGORIES[module_name] if Dashboard::Constants::SPECIAL_CATEGORIES.key?(module_name)
        Account.current.safe_send("#{module_name}_fields_from_cache").each do |field|
          next if module_name == :change && field.field_type.eql?('default_change_window')
          next if field.all_multi_select_field?
          categories << field.name if field.dom_type.eql?('dropdown_blank') || field.dom_type.eql?('dropdown')
          categories << field.prefered_ff_col if field.lookup_field?
        end
        categories
      end

      def task_category_list(filter_id) # used for barchart and piechart
        categories = []
        fetch_task_parent_module_fields(filter_id).each do |field|
          categories << field[:value]
        end
        categories << 'owner_id'
        categories
      end

      def group_list # used for agent availability
        groups = []
        Account.current.groups.round_robin_groups.each { |group| groups << group.id }
        groups
      end

      def my_group_list # used for freshvisuals
        groups = [Dashboard::Constants::ME_GROUP_ID]
        ws_gp_by_scp = User.current.privileged_workspaces_groups_by_scope(:tickets, :manage_tickets)
        ws_gp_by_scp.each do |scope, scpd|
          next if scpd[:ws].blank?
          case scope
          when /all/
            groups.concat(Account.current.groups.where("id not in (?) AND workspace_id in (?)", User.current.unaccessible_group_ids_to_user.presence || 0, scpd[:ws]).ids)
          when /group/
            groups.concat(Account.current.groups.where(id: scpd[:gp], type: 'Group'.freeze, workspace_id: scpd[:ws]).ids)
          end
        end
        groups
      end
    end
  end
end
