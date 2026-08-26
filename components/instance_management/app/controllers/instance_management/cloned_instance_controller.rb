# frozen_string_literal: true
module InstanceManagement
  class ClonedInstanceController < InstanceManagement::ApplicationController
    include InstanceManagement::ClonedInstanceConstant
    before_action :cloned_instance?, only: [:update, :destroy]
    before_action :verify_instance_destroy, only: :destroy
    skip_before_action :load_object, only: :update_scheduled_instances
    before_action :validate_schedule_update, only: :update_scheduled_instances

    def index
      super
      @items = [Account.current.cloned_instance] if Account.current.cloned_instance.detached?
      render_view(InstanceManagement::ClonedInstanceBlueprint, @items, :ok, { view: :public_index, root: :cloned_instances, meta: meta_options })
    end

    def show
      render_view(InstanceManagement::ClonedInstanceBlueprint, @item, :ok, { view: :public_show, root: :cloned_instance })
    end

    def create
      render_custom_errors(@item) and return unless @item.save
      render_view(InstanceManagement::ClonedInstanceBlueprint, @item, :created, { view: :public_show, root: :cloned_instance })
    end

    def update
      super
      return unless @item.valid?
      render_view(InstanceManagement::ClonedInstanceBlueprint, @item, :ok, { view: :public_show, root: :cloned_instance })
    end

    def destroy
      render_custom_errors and return unless delete_instance
      head :no_content
    end

    def update_scheduled_instances
      scheduled_ids = Account.current.cloned_instances.scheduled_for_deletion.sort_by { |obj| -obj.id }.map(&:id)

      accounts_to_dequeue = scheduled_ids - params['ids']
      Account.current.cloned_instances.where(id: accounts_to_dequeue).find_each(&:dequeue_soft_delete)

      accounts_to_enqueue = params['ids'] - scheduled_ids
      Account.current.cloned_instances.where(id: accounts_to_enqueue).find_each do |acc|
        acc.enqueue_soft_delete
      end

      @response_data = { status: :ok }
      render '/response'
    end

    private

    def scoper
      InstanceManagement::ClonedInstance.where(parent_account_id: current_account.current_instance.parent_account_id)
                                        .where.not(status: InstanceManagement::ClonedInstance.deleted_statuses)
                                        .includes([:create_user, :last_sync_user, cloned_account: [:main_portal]])
    end

    def delete_instance
      (@item.status.eql?('creation_error') && @item.cloned_account_id.nil?) ? @item.delete : @item.soft_delete
    end

    def validate_schedule_update
      return if valid_schedule_update_params
      @response_data = { success: false, message: 'invalid request body' }
      render '/response', status: :bad_request
    end

    def valid_schedule_update_params
      params['ids'].count.eql?(Account.current.cloned_instances.scheduled_for_deletion.count) && (Account.current.cloned_instances.other_active_instances.ids & params['ids'].map do |i|
        i.to_i
      end).sort == params['ids'].map do |i|
                     i.to_i
                   end.sort
    end

    def validate_params
      permitted_params = params[cname].permit(*(CREATE_FIELDS)) if create?
      permitted_params = params[cname].permit(*(UPDATE_FIELDS)) if update?
      params[cname] = permitted_params
    end

    def verify_instance_destroy
      return unless @item.cloned_account_id
      target_account_id = @item.cloned_account_id
      source_account_id = @item.source_account_id
      return unless validate_sync_or_dependency_status(target_account_id) || validate_sync_or_dependency_status(source_account_id)
      @item.errors.add(:invalid_action, 'instance cannot be destroyed during sync/dependency calculation')
      render_custom_errors(@item) and return
    end

    def validate_sync_or_dependency_status(account_id)
      is_invalid = false
      InstanceManagement::Helper::SwitchAccount.switch_account_and_run(account_id) do |_original_account, switched_account|
        if switched_account.config_sets.where(status: InstanceManagement::ConfigSet.statuses[:initiated]).any?
          is_invalid = true
        else
          is_invalid = switched_account.config_sets.where(
            status: InstanceManagement::ConfigSet.statuses[:not_initiated]).any? { |cs| cs.dependency_initiated? }
        end
      end
      is_invalid
    end

    def cloned_instance?
      access_denied and return if @item.production?
    end

    def meta_options
      { clone_limit: InstanceManagement::ClonedInstance.allowed_clone_limit }
    end

    # TO-DO : Need to refactor this method with proper error handling for cloned instance controller methods
    def check_privilege
      return true if allowed_to_access?
      if read_action?
        super
      else
        @response_data = { errors: [{ message: "Access restricted. Only admins with \"Play God with Super Admin\" permissions can #{action_name.to_s} a Sandbox" }] }
        render '/response', status: :forbidden
      end
    end

    def allowed_to_access?
      read_action? ? super : (api_current_user.privilege?(:admin_tasks) || api_current_user.privilege?(:manage_account))
    end

    def read_action?
      @index_or_show ||= [:index, :show].include?(action)
    end
  end
end
