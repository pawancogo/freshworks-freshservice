# frozen_string_literal: true

module Catalog
  class ItemsBulkUpdateService
    def initialize(params:, items:)
      @params = params.deep_dup # To avoid object mutation
      @group_visibilities = group_visibilities if @params[:user_type]
      ActiveRecord::Associations::Preloader.new(records: Array(items), associations: associations).call
      @applicable_action_type = @params[:applicable_action_type] if @params[:applicable_action_type].present?
      @applicable_to_workspace_ids = @params[:catalog_item][:applicable_to_workspace_ids].map(&:to_i) if @params[:catalog_item][:applicable_to_workspace_ids].present?
      @items = items
      @errors = {}
    end

    def perform
      handle_agent_visibility_params
      update_each_item
      success?
    end

    def errors
      @errors
    end

    private

    def associations
      association_arr = [:category] # used in after_save : category_visiblity
      association_arr << @group_visibilities if @params[:user_type]
      association_arr
    end

    def update_each_item
      is_append_for_user = append? && @params[:user_type]
      is_workspace_change = @applicable_action_type && @applicable_to_workspace_ids.present?
      groups_to_be_added = @params.dig(:catalog_item, @group_visibilities)&.delete(:group_id) if is_append_for_user

      @items.each do |item|
        item.bulk_update = true
        if is_append_for_user
          handle_append(item, groups_to_be_added)
          append_errors(item) unless item.update(whitelisted_params)
        elsif is_workspace_change
          handle_append(item, [], @applicable_to_workspace_ids)
        else
          append_errors(item) unless item.update(whitelisted_params)
        end
      end
    end

    def whitelisted_params
      sliced_params = @params[:catalog_item].slice(:category_id, :visibility, :group_visibility, :agent_group_visibility, :requester_group_visibilities, :agent_group_visibilities, :agent_workspace_visibilities)
      ActionController::Parameters.new(sliced_params).permit!
    end

    def append?
      @_append ||= @params[:append].to_s.eql?('true')
    end

    def handle_append(item, group_to_be_added = [], applicable_to_workspace_ids = [])
      if group_to_be_added.present? && @group_visibilities
        @params[:catalog_item][@group_visibilities] ||= {}
        current_group_ids = item.public_send(@group_visibilities).map(&:group_id)
        @params[:catalog_item][@group_visibilities][:group_id] = current_group_ids | group_to_be_added
      end
      handle_applicable_to_workspace_ids(item, applicable_to_workspace_ids) if applicable_to_workspace_ids.present?
    end

    def handle_agent_visibility_params
      case @group_visibilities
      when :agent_group_visibilities
        @params[:catalog_item][:agent_workspace_visibilities] = {}
      when :agent_workspace_visibilities
        @params[:catalog_item][:agent_group_visibilities] = {}
      end
    end

    # When action type is add
    #   When append is false
    #     If the item applicalitiy is already global worksapce
    #       If the new applicable to workspace ids include global workspace, then we will skip the bulk update action on that item
    #       If the new applicable to workspace ids does not include global workspace, then we will update(replace) the applicable to workspace ids to with the new applicable to workspace ids
    #     If the item applicalitiy is not global worksapce (specific client)
    #       If the new applicable to workspace ids include global workspace, then we will update(replace) the applicable to workspace ids to with the global workspace id
    #       If the new applicable to workspace ids does not include global workspace, then we will update(replace) the applicable to workspace ids to with the new applicable to workspace ids
    #   When append is true
    #     If the item applicalitiy is already global worksapce
    #       If the new applicable to workspace ids include global workspace, then we will skip the bulk update action on that item
    #       If the new applicable to workspace ids does not include global workspace, then we will skip the bulk update action on that item
    #     If the item applicalitiy is not global worksapce (specific client)
    #       If the new applicable to workspace ids include global workspace, then update(replace) the applicable to workspace ids to with the global workspace id
    #       If the new applicable to workspace ids does not include global workspace, then update the applicable to workspace ids to with the existing applicable to workspace ids and new applicable to workspace ids
    # When action type is remove
    #     If the item applicalitiy is already global worksapce or new applicable to workspace ids include global workspace, then we will skip the bulk update action
    #     If the item applicalitiy is not global worksapce (specific client)
    #       remove the new applicable to workspace ids from the existing applicable to workspace ids and update the applicable to workspace ids to with the remaining applicable to workspace ids
    def handle_applicable_to_workspace_ids(item, applicable_to_workspace_ids)
      add_applicable_to_workspace_ids(item, applicable_to_workspace_ids) if @applicable_action_type.to_s.eql?('add')
      remove_applicable_to_workspace_ids(item, applicable_to_workspace_ids) if @applicable_action_type.to_s.eql?('remove')
    end

    def add_applicable_to_workspace_ids(item, applicable_to_workspace_ids)
      if !append?
        replace_applicable_to_workspace_ids(item, applicable_to_workspace_ids)
      else
        append_applicable_to_workspace_ids(item, applicable_to_workspace_ids)
      end
    end

    def replace_applicable_to_workspace_ids(item, applicable_to_workspace_ids)
      current_ids = item.clients_for_service_item.map(&:display_id)
      global_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      if current_ids.include?(global_id)
        return if applicable_to_workspace_ids.include?(global_id)
        item.applicable_to_workspace_ids = applicable_to_workspace_ids
      else
        if applicable_to_workspace_ids.include?(global_id)
          item.applicable_to_workspace_ids = [global_id]
        else
          item.applicable_to_workspace_ids = applicable_to_workspace_ids
        end
      end
    end

    def append_applicable_to_workspace_ids(item, applicable_to_workspace_ids)
      current_ids = item.clients_for_service_item.map(&:display_id)
      global_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      return if current_ids.include?(global_id)
      if applicable_to_workspace_ids.include?(global_id)
        item.applicable_to_workspace_ids = [global_id]
      else
        item.applicable_to_workspace_ids = current_ids | applicable_to_workspace_ids
      end
    end

    def remove_applicable_to_workspace_ids(item, applicable_to_workspace_ids)
      current_ids = item.clients_for_service_item.map(&:display_id)
      global_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      return if current_ids.include?(global_id) || applicable_to_workspace_ids.include?(global_id)
      item.applicable_to_workspace_ids = current_ids - applicable_to_workspace_ids
    end

    def success?
      @errors.blank?
    end

    def append_errors(item)
      @errors[item.id] = { name: item.name, errors: item.errors.as_json }
    end

    def group_visibilities
      if @params[:user_type] == 'requester'
        :requester_group_visibilities
      else
        agent_ws_visibility? ? :agent_workspace_visibilities : :agent_group_visibilities
      end
    end

    def agent_ws_visibility?
      @_agent_ws_visibility ||= (@params.dig(:catalog_item, :agent_group_visibility) == WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level].to_s)
    end
  end
end
