# frozen_string_literal: true
module Itil
  module ApiBulkActionsHelper
    def worker_enqueue_enabled
      false
    end

    private

    def privilege
      case params[:action]
      when 'pick_up', 'assign_multiple'
        "edit_#{cname.pluralize}".to_sym
      when 'move_ws'
        "move_#{cname.pluralize}".to_sym
      when 'delete_multiple', 'restore_multiple', 'delete_forever', 'empty_trash'
        "delete_#{cname.pluralize}".to_sym
      end
    end

    def entity_type
      Itil::ApiItilConstants::PARENT_MAPPING[params[:type]]
    end

    def load_objects_for
      @items = scoper.permissible(api_current_user, privilege).where(display_id: params[:ids])
      @unprivileged_ids = params[:ids] - @items.map(&:display_id)
    end

    def validate_business_rules_for_bulk_action
      @failed_ids = []
      @items.each do |item|
        next if @unprivileged_ids.include?(item.display_id)
        validate_business_rules(:agent, :edit_form, { owner_id: params[cname][:owner_id], group_id: params[cname][:group_id], workspace_id: params[:workspace_id] }, nil, item, false, nil, {render: false, current_action: action_name.to_sym})
        @failed_ids << item.display_id and next if item.errors[:business_rules].present?
      end
      @items = @items.reject { |item| @failed_ids.include?(item.display_id) }
    end

    def mark_as_trash!(display_ids: nil)
      condition = { deleted: true }.tap { |hsh| hsh[:display_id] = display_ids if display_ids }
      scoper.permissible(api_current_user, privilege).where(condition).update(trashed: true)
    end

    def bulk_actions_validation
      clean_bulk_action_params
      permitted_params = [:delete_forever, :delete_multiple].include?(action_name.to_sym) ? params : params[cname].permit(:ids, *get_bulk_validation_fields)
      permitted_params[:type] = params[:type]
      bulk_itil_actions_validation = Itil::ApiBulkActionsValidation.new(permitted_params)
      render_errors(bulk_itil_actions_validation.errors, bulk_itil_actions_validation.error_options) unless bulk_itil_actions_validation.valid?(action)
    end

    def get_bulk_validation_fields
      if current_action?('assign_multiple')
        [:group_id, :owner_id]
      elsif current_action?('move_ws')
        [:group_id, :owner_id, :workspace_id]
      else
        []
      end
    end

    def clean_bulk_action_params
      # Add other bulk actions related cleanups when required.
      # Now delete_forever only comes here.
      return unless params[:ids]
      params[:ids] = params[:ids].split(',') if !params[:ids].is_a?(Array)
      params[:ids].map!(&:to_i) if current_action?('delete_multiple') || current_action?('delete_forever')
    end

    def assign_multiple_sanitization
      bulk_assign_delegator = ::Itil::ItilQuickUpdateDelegator.new(
        { assign: 'bulk_assign_agent', value: params[cname][:group_id], sub_value: params[cname][:owner_id] }, cname)
      render_custom_errors(bulk_assign_delegator) unless bulk_assign_delegator.valid?
    end

    def delete_or_restore_items(deleted)
      if worker_enqueue_enabled
        SidekiqWorker.enqueue(Itil::BulkActions::DeleteRestoreItilItemsWorker, entity_ids: @items.pluck(:display_id), entity_type: entity_type, delete_or_restore: deleted)
        @failed_ids = []
      else
        @failed_ids = @items.each_with_object([]) { |item, failure_arr| failure_arr << item.display_id unless item.update(deleted: deleted) }
      end
    end

    def assign_itil_items
      bulk_failed_items_info = BulkItilFailureResponse.get_failed_items_hash(action, { unprivileged_ids: @unprivileged_ids })
      group_id = params[cname][:group_id]
      owner_id = current_action?('pick_up') ? current_user.id : params[cname][:owner_id]
      push_to_worker_queue = worker_enqueue_enabled
      entity_ids = []
      br_validate_fields = { owner_id: owner_id }
      if group_id
        br_validate_fields[:group_id] = group_id
      else
        agent_groups = current_account.agent_groups.participant.where(user_id: owner_id).pluck(:group_id)
      end

      @items.each do |item|
        error_present = bulk_action_pre_execution_hook(item, bulk_failed_items_info, br_validate_fields)
        next if error_present

        # agent group validation
        bulk_failed_items_info[:workspace_configurations_violated][:ids] << item.display_id and next if workspace_privileges_violated?(item, owner_id)
        if group_id
          item.group_id = group_id
          item.owner_id = owner_id
          if push_to_worker_queue
            entity_ids << item.display_id
          else
            item.save
          end
        else
          if item.group_id.nil? || agent_groups.include?(item.group_id)
            item.owner_id = owner_id
            if push_to_worker_queue
              entity_ids << item.display_id
            else
              item.save
            end
          else
            bulk_failed_items_info[:violated_agent_groups_items][:ids] << item.display_id
          end
        end
      end
      push_to_worker_queue && SidekiqWorker.enqueue(Itil::BulkActions::AssignItilItemsWorker, entity_ids: entity_ids, entity_type: entity_type, owner_id: owner_id, group_id: group_id)
      BulkItilFailureResponse.get_bulk_error_response(bulk_failed_items_info)
    end

    def render_bulk_action_response
      failed_count = @unprivileged_ids.size + (@failed_ids&.size || 0)
      if failed_count.zero?
        head :no_content
      else
        total_count = params[:ids].is_a?(Array) ? params[:ids].size : params[:ids].split(',').size
        @response_data = {
            success: 'partial',
            total_count: total_count,
            success_count: total_count - failed_count,
            failed_count: failed_count
        }
        @response_data.merge!(BulkItilFailureResponse.get_bulk_error_response(
            BulkItilFailureResponse.get_failed_items_hash(action, { unprivileged_ids: @unprivileged_ids, failed_ids: @failed_ids, entity_type: entity_type })))
        render_data(@response_data, status: :multi_status)
      end
    end

    def bulk_action_pre_execution_hook(item, bulk_failed_items_info, br_validate_fields)
      error_present = false
      if item.is_a?(Itil::Change)
        validate_business_rules(:agent, :edit_form, br_validate_fields, nil, item, false, nil, {render: false})
        if item.errors[:business_rules].present?
          bulk_failed_items_info[:violated_business_rules][:ids] << item.display_id
          error_present = true
        end
      end
      error_present
    end

    # Note: We need to handle workspace_privileges for MSP while working on PCR module similar to tickets(lib/ticket_fields_validation.rb)
    def workspace_privileges_violated?(item, owner_id)
      Account.current.users.find_by(id: owner_id)&.workspace_privileges&.where(workspace_id: item.workspace_id).blank?
    end
  end
end
