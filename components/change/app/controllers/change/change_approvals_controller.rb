# frozen_string_literal: true
module Change
  class ChangeApprovalsController < Itil::ApiApprovalsController
    before_action :load_cab_object, only: :cab_members
    before_action :delegator_validation, only: :create

    def cab_members
      selected_members = selected_cab_members
      group_members = @cab_item.agents.each_with_object([]) do |agent, group_members|
        group_members << { name: agent.name, id: agent.id, selected: selected_members.include?(agent.id), email: agent.email }
      end
      render_data({ approval_agents: group_members })
    end

    def service_owners
      selected_members = selected_service_owners
      impact_service_owners = @item.config_service_items.includes(:agent).each_with_object({}) do |item, impact_service_owners|
        agent = item.agent
        impact_service_owners[agent.id] = { name: agent.name, id: agent.id, selected: selected_members&.include?(agent.id), email: agent.email } if agent
      end
      render_data({ approval_agents: impact_service_owners.values })
    end

    private

    def fetch_parent_object
      current_account.itil_changes.find_by(display_id: params[:change_id])
    end

    def filter_params
      return %w(change_id cab_id) if action.eql?(:cab_members)
      %w(change_id)
    end

    def user_can_view_approval_list?
      # When flag is enabled, permission check is evaluated in microservice end for mobile_index
      return true if Account.current.approvals_writes_to_service? && mobile_request_for_index?
      @has_change_permission = @item && view_change_permission?
      @has_change_permission || (mobile_request_for_index? && user_in_approval_list?)
    end

    def view_change_permission?
      api_current_user && api_current_user.has_change_permission?(@item)
    end

    def load_cab_object
      @cab_item = current_account.cabs.find_by(id: params[:cab_id])
      render_errors({ cab_id: :invalid_cab_id }) if @cab_item.blank?
    end

    def approvable_item?
      json_response and return if is_assumed_user? || @item.closed?
    end

    def feature_name
      :itil_modules
    end

    def module_name
      'change'
    end

    def delegator_validation
      @approval_delegator = ApprovalDelegator.new(@item)
      render_custom_errors(@approval_delegator, true) unless @approval_delegator.valid?
    end

    def cancel_permission?
      current_user.privilege?(:admin_tasks) || current_user.privilege?(:delete_changes, @item) || @approval.user_id.eql?(current_user.id)
    end

    def selected_cab_members
      if Account.current.approvals_writes_to_service?
        approvals_resp = approvals_in_latest_chain(latest_triggerable_level: true)
        approvals_resp.success? ? approvals_resp.response[:approvals].map { |approval| approval[:member_id] } : []
      else
        @item.get_nth_level_approvals(triggerable_approval_level(@item)).map(&:member_id)
      end
    end

    def selected_service_owners
      if Account.current.approvals_writes_to_service?
        approvals_resp = approvals_in_latest_chain(latest_triggerable_level: false)
        approvals_resp.success? ? approvals_resp.response[:approvals].select { |approval| approval[:approval_status] == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] }.map { |approval| approval[:member_id] } : []
      else
        get_level_approvals(@item).select { |approval| approval.approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] }.map(&:member_id) if @item.approvals.present?
      end
    end

    def approvals_in_latest_chain(latest_triggerable_level: false)
      req_body = {
        scopes: [
          {
            name: 'approvals_in_latest_chain',
            arguments: {
              approvable_id: @item.id,
              approvable_type: @item.class.name,
              latest_triggerable_level: latest_triggerable_level
            }
          }
        ]
      }
      Approval::ApprovalActionService.call(params: req_body, options: {client_type: :private}, action: :filter_multiple_approvals)
    end
  end
end
