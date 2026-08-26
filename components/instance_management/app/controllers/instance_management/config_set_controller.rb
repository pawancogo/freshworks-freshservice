# frozen_string_literal: true
module InstanceManagement
  class ConfigSetController < InstanceManagement::ApplicationController
    include InstanceManagement::ConfigSetConstant
    include InstanceManagement::InstanceConfigurationHelper

    skip_before_action :verify_authenticity_token
    skip_before_action :load_object, only: [:delete_multiple, :sync_history]
    before_action :load_objects, only: [:sync_history]
    before_action :delete_config?, only: [:destroy]
    before_action :filter_params, only: [:index]
    before_action :validate_target_account, only: [:selective_sync, :update]
    before_action :check_if_sync_in_progress, only: [:selective_sync]
    before_action :block_selective_sync, only: [:create, :update, :selective_sync, :calculate_dependencies]
    before_action :validate_status, only: [:destroy, :update]
    before_action :add_config_set_items, :remove_config_set_items, only: [:update]
    before_action :valid_create_request?, only: [:create]

    def index
      super
      render_view(InstanceManagement::ConfigSetBlueprint, @items, :ok, {view: :public_index, root: :config_sets, meta: meta_options})
    end

    def show
      render_view(InstanceManagement::ConfigSetBlueprint, @item, :ok, {view: :public_show, root: :config_set})
    end

    def create
      @item.from_ui = true
      render_custom_errors(@item) and return unless @item.save
      render_view(InstanceManagement::ConfigSetBlueprint, @item, :created, {view: :public_show, root: :config_set})
    end

    def update
      super
      return unless @item.valid?
      render_view(InstanceManagement::ConfigSetBlueprint, @item, :ok, {view: :public_show, root: :config_set})
    end

    def destroy
      render_custom_errors and return unless @item.destroy
      head :no_content
    end

    def delete_multiple
      @items = Workspace.current.config_sets.active.export_set.selective_sync.where(id: params[:ids].split(',').map(&:to_i), status: InstanceManagement::ConfigSet.statuses[:not_initiated])
      render_custom_errors and return unless @items.update(status: :trashed)
      head :no_content
    end

    def config_items_meta
      lang = User.current.language
      selected_items_count_map = @item.config_set_items.group(:module_type).count
      feature_configs = transform_feature_config(InstanceManagement::InstanceModulesConfiguration.instance_configurations.deep_dup)
      result = instance_config_admin_home_order.map do |module_type|
                  next unless selected_items_count_map.key?(module_type)
                  options = feature_configs.dig(module_type)
                  module_group = options[:group]
                  sub_group = options[:sub_group]
                  flags_ignored = options[:flags_ignored] ? flags_ignored?(options[:flags_ignored]) : true
                  next if !flags_ignored
                  {
                    module_type: module_type,
                    module_label: transform_module_type(module_type),
                    count: selected_items_count_map[module_type],
                    module_group: module_group,
                    group_label: module_group.present? ? I18n.t("instance_management.configurations_label.#{module_group.underscore}", locale: lang) : '',
                    sub_group: sub_group,
                    sub_group_label: sub_group.present? ? I18n.t("instance_management.configurations_label.#{sub_group.underscore}", locale: lang) : '',
                    flag_restricted: options[:flags_required] ? flags_enabled?(options[:flags_required]) : true,
                    feature_restricted: options[:features_required] ? features_enabled?(options[:features_required]) : true
                  }
                end.compact
      render_view(InstanceManagement::ConfigSetBlueprint, result, :ok, {view: :config_items_meta, root: :config_set})
    end

    def config_set_items
      result = @item.config_set_items.where(config_item_filter_params)
      render_view(InstanceManagement::ConfigSetBlueprint, paginate_items(result), :ok, {view: :config_set_items, root: :config_set_items, meta: meta_options(result.count)})
    end

    def selective_sync
      @item.status = InstanceManagement::ConfigSet.statuses[:initiated]
      render_custom_errors and return unless @item.save
      SidekiqWorker.enqueue(@item.fetch_worker_class(:selective_sync), {
        account_id: Account.current.id,
        config_set_id: @item.id,
        user_api_name: User.current.api_name
      })
      head :no_content
    end

    def sync_history
      render_view(InstanceManagement::ConfigSetBlueprint, @items, :ok, {view: :sync_history, root: :sync_history, meta: meta_options})
    end

    def calculate_dependencies
      if @item.dependency_initiated?
        @response_data = { status: :ok, message: 'dependency_already_in_progress'}
      else
        @item.dependency = { status: 'dependency_initiated' }
        SidekiqWorker.enqueue(@item.fetch_worker_class(:calculate_dependencies), { config_set_id: params[:id], account_id: Account.current.id })
        @response_data = { status: :ok, message: 'dependency_initiated' }
      end
      render '/response'
    end

    def missing_dependency_response
      if @item.dependency_completed?
        result = @item.dependent_config_set_items.order(dep_order_by_clause)
        render_view(InstanceManagement::ConfigSetItemBlueprint, paginate_items(result), :ok, {view: :missing_dependencies, root: :config_set_items, meta: meta_options(result.count)})
      elsif @item.dependency_failed?
        @response_data = { resp_code: 'failed'.freeze }
        render '/response'
      else
        @response_data = {resp_code: 'not_found'.freeze}
        render '/response'
      end
    end

    def view_references
      configuration = @item.all_config_set_items.find_by(id: params[:config_set_item_id])&.configuration
      @response_data = {}

      if configuration
        @response_data = configuration.referenced_configurations(@item.id).group_by(&:module_type).transform_values do |references|
          references.map { |ref| InstanceManagement::InstanceConfigurationBlueprint.render_as_hash(ref, view: :references) }
        end
      end

      render '/response'
    end

    def calculate_action_status
      @item.action_status = { status: 'action_status_initiated' }
      SidekiqWorker.enqueue(@item.fetch_worker_class(:calculate_action_status), { config_set_id: params[:id], account_id: Account.current.id })
      @response_data = { status: :ok, message: 'action_status_initiated' }
      render '/response'
    end

    def calculate_action_status_response
      if @item.action_status_completed?
        @response_data = { status: :ok, message: 'action_status_completed' }
      elsif @item.action_status_failed?
        @response_data = { status: :ok, message: 'action_status_failed' }
      else
        @response_data = {resp_code: 'calculating'.freeze}
      end
      render '/response'
    end

    private

    def scoper
      config_sets = Workspace.current.config_sets.active
      config_sets = config_sets.safe_send(params[:operation_type]) if params[:operation_type].present?
      config_sets = config_sets.safe_send(params[:operation_context]) if params[:operation_context].present?
      config_sets.includes(:target_account, :source_account, :config_set_items).order(order_by_clause)
    end

    def order_by_clause
      return {} if params[:order_by].blank?

      if params[:order_by].eql?('source_instance_name')
        "accounts.name #{params[:order_type]}"
        { 'accounts.name' => params[:order_type] }
      else
        { params[:order_by] => params[:order_type] }
      end
    end

    def valid_create_request?
      render_request_error(:bad_request, 400) and return if Account.current.cloned_instance.detached?
    end

    def dep_order_by_clause
      return {} if params[:dep_order_by].blank?

      { params[:dep_order_by] => params[:dep_order_type] }
    end


    def delete_config?
      render_request_error(:access_denied, 403) and return unless @item.not_initiated? || @item.completed?
    end

    def meta_options(count = nil)
      meta = paginate_options(true)
      meta[:count] = count || scoper.count
      meta[:has_next] = response.headers['Link'].present?
      meta
    end

    def config_item_filter_params(query = {})
      query[:module_type] = params[:module_type] if params[:module_type].present?
      query
    end

    def remove_config_set_items
      params[cname].delete(:removed)
      return if params[:removed].blank?
      @item.config_set_items.where(id: params.delete(:removed)).destroy_all
    end

    def add_config_set_items
      params[cname].delete(:added)
      return if params[:added].blank?
      configurations = Workspace.current.all_configurations.where(id: params.delete(:added))
      import_config_set_item(configurations)
    end

    def import_config_set_item(configurations)
      config_set_items = []
      configurations.each do |configuration|
        config_set_items << InstanceManagement::ConfigSetItem.new(
          config_set_id: @item.id,
          workspace_api_name: configuration.workspace_api_name,
          module_type: configuration.module_type,
          entity_api_name: configuration.entity_api_name,
          entity_type: configuration.entity_type,
          title: configuration.title,
          dependency: 0
        )
      end
      InstanceManagement::ConfigSetItem.import(config_set_items, on_duplicate_key_update: %i[dependency])
    end

    def filter_params
      filter_param = {
        order_by: params[:order_by] || DEFAULT_ORDER_BY,
        order_type: params[:order_type] || DEFAULT_ORDER_TYPE,
        page: params[:page],
        per_page: params[:per_page]
      }
      params.merge!(filter_param)
    end

    def validate_params
      permitted_params = params[cname].permit(*CREATE_FIELDS) if create?
      permitted_params = params[cname].permit(*UPDATE_FIELDS) if update?
      params[cname] = permitted_params
    end

    def validate_filter_params
      params.permit(*INDEX_FIELDS, *ApiConstants::DEFAULT_INDEX_FIELDS)
    end

    def validate_target_account
      target_account_valid = InstanceManagement::TargetAccountValidator.new(@item, { source_user_email_api_name: User.current.api_name, validation_context: :export, source_workspace_mode: Account.current.multi_workspace_mode? }).validate_target_account
      return if target_account_valid
      render_custom_errors @item, false
    end

    # TODO: temporary code; to be cleaned up once migrations for FS-239112 are completed.
    # :nocov:
    def block_selective_sync
      is_blocked = BaseRedis.key_exists?("BLOCK_SELECTIVE_SYNC:#{@item.source_account_id}") ||
        BaseRedis.key_exists?("BLOCK_SELECTIVE_SYNC:#{@item.target_account_id}")
      !is_blocked && return
      @item.errors.add(:base, 'Instance configuration population is in progress; Please try again later.')
      render_custom_errors(@item, false)
    end
    # :nocov:

    def validate_status
      return if @item.not_initiated?
      @item.errors.add(:status, :invalid_update_status)
      render_custom_errors @item, false
    end

    def admin_module
      true
    end

    def ws_migration_request?
      return true if params['operation_context'] == 'workspace_migration'
      if params.key?('id')
        load_object
        return @item.present? && @item.workspace_migration?
      end
      false
    end

    def check_privilege
      if ws_migration_request?
        render_request_error :access_denied, 403 unless ws_migrate_privilege?
      else
        super
      end
    end

    def ws_migrate_privilege?
      workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      api_current_user.privilege?(:manage_agents, nil, options: { workspace_id: workspace_id }) ||
        api_current_user.privilege?(:manage_workspace, nil, options: { workspace_id: workspace_id }) ||
          api_current_user.privilege?(:admin_tasks)
    end

    def check_if_sync_in_progress
      another_config = InstanceManagement::ConfigSet.unscoped.where(operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], status: IMPORT_IN_PROGRESS_STATUS, target_account_id: @item.target_account_id).or(InstanceManagement::ConfigSet.unscoped.where(operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], status: IMPORT_IN_PROGRESS_STATUS, source_account_id: @item.source_account_id))
      return if another_config.blank?
      target_instance_name = InstanceManagement::ClonedInstance.find_by(cloned_account_id: @item.target_account_id).name
      @item.errors.add(:invalid_action, I18n.t('activerecord.errors.models.instance_management/config_set.sync.restricted_msg', target_instance_name: target_instance_name))
      render_custom_errors @item, false
    end
  end
end
