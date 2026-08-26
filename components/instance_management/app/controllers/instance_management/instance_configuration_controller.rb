# frozen_string_literal: true
module InstanceManagement
  class InstanceConfigurationController < InstanceManagement::ApplicationController
    include InstanceManagement::InstanceConfigurationHelper

    skip_before_action :check_privilege
    skip_before_action :load_object, only: [:configuration_types, :test_dependencies]

    INDEX_PERMITTED_PARAMS = %w(module_type workspace_id config_set_id created_at updated_at created_by updated_by ws_migrate_page)

    def index
      super
      render_view(InstanceManagement::InstanceConfigurationBlueprint, @items, :ok, {view: :public_index, root: :instance_configurations, meta: meta_options})
    end

    def configuration_types
      lang = User.current.language
      feature_configs = transform_feature_config(InstanceManagement::InstanceModulesConfiguration.instance_configurations.deep_dup)
      @items = instance_config_admin_home_order(ws_migration_target_workspace).filter_map do |module_type|
        options = feature_configs.dig(module_type)
        {
          module_type: module_type,
          module_label: transform_module_type(module_type),
          module_group: options[:group],
          group_label: options[:group].present? ? I18n.t("instance_management.configurations_label.#{options[:group].underscore}", locale: lang) : '',
          sub_group: options[:sub_group],
          sub_group_label: options[:sub_group].present? ? I18n.t("instance_management.configurations_label.#{options[:sub_group].underscore}", locale: lang) : '',
          global: options[:global] || false,
          local: options[:local] || false,
          reorderable: options[:reorderable],
          visible: build_visibility(options, module_type),
          flag_restricted: options[:flags_required] ? flags_enabled?(options[:flags_required]) : true,
          feature_restricted: options[:features_required] ? features_enabled?(options[:features_required].map(&:to_sym)) : true,
          flags_ignored: options[:flags_ignored] ? flags_ignored?(options[:flags_ignored]) : true,
          banner_label: options[:module_in_banner] ? transform_module_type(module_type) : '',
          skip_ws_migration: options[:skip_ws_migration] || false,
        }
      end
      @items.reject! { |item| item[:local].blank? || item[:skip_ws_migration] } if params[:ws_migrate_page].eql?('true')
      @items.reject! { |item| !item[:flag_restricted] || !item[:feature_restricted] || !item[:flags_ignored] }
      render_view(InstanceManagement::InstanceConfigurationBlueprint, @items, :ok, {view: :configuration_types, root: :instance_configurations})
    end

    def test_dependencies
      configuration = Account.current.instance_configurations.find_by(entity_id: params[:id], entity_type: params[:module])
      if configuration.nil?
        @response_data = {dependencies: []}
        render '/response'
      else
        depedency_configurations = configuration.dependent_configurations
        render_view(InstanceManagement::InstanceConfigurationBlueprint, depedency_configurations, :ok, {root: :dependencies, view: :test_dependencies})
      end
    end

    private

    def build_visibility(options, module_type)
      visibility = options[:visible].nil? ? true : options[:visible]
      return visibility if options[:non_bs_template].blank?

      workspace = ws_migration_target_workspace || Workspace.current
      options[:non_bs_template] && workspace.it_like_template?
    end

    def ws_migration_target_workspace
      return unless ws_config_mig_req? && params[:config_set_id].present?

      @ws_migration_target_workspace ||= Workspace.current.config_sets.active.find(params[:config_set_id]).target_workspace
    end

    def scoper
      @subquery ||= InstanceManagement::FilterInstanceConfiguration.new(Account.current, Workspace.current, params).filter_configuration
      sort_selected_configurations(selected_configurations)
    end

    def selected_configurations
      return @subquery.order(order_by_clause) if params[:config_set_id].blank?

      @subquery
        .joins(join_conditions)
        .order(order_by_clause)
        .select('instance_configurations.*, config_set_items.id as config_set_item_id, parent_configurations.title as parent_title')
    end

    def sort_selected_configurations(selected_configurations)
      return selected_configurations unless order_by_title
      configurations = selected_configurations.sort_by { |config| config.configuration_label }
      configurations = configurations.reverse if params[:order_type].eql?('desc')
      configurations
    end

    def order_by_clause
      return if order_by_title
      return {} unless params[:order_by] &&
        InstanceManagement::InstanceConfiguration.columns.map(&:name).include?(params[:order_by])
      { params[:order_by] => params[:order_type] }
    end

    def order_by_title
      params[:order_by].eql?('title')
    end

    def validate_filter_params
      query_hash = params.delete(:query_hash)
      return super(INDEX_PERMITTED_PARAMS) if query_hash.blank?
      params[:query_hash] = query_hash.values
    end

    def join_conditions
      "LEFT JOIN config_set_items ON instance_configurations.account_id = config_set_items.account_id 
                                    AND config_set_items.config_set_id = #{params[:config_set_id].to_i}
                                    AND instance_configurations.entity_api_name = config_set_items.entity_api_name 
                                    AND instance_configurations.workspace_api_name = config_set_items.workspace_api_name 
                                    AND instance_configurations.module_type = config_set_items.module_type AND config_set_items.dependency = 0
       LEFT JOIN instance_configurations parent_configurations ON instance_configurations.account_id = parent_configurations.account_id 
                                    AND instance_configurations.parent_ws_api_name = parent_configurations.workspace_api_name
                                    AND instance_configurations.parent_module_type = parent_configurations.module_type
                                    AND instance_configurations.parent_entity_api_name = parent_configurations.entity_api_name"

    end

    def meta_options
      meta = paginate_options(true)
      meta[:count] = @subquery.count
      meta[:has_next] = response.headers['Link'].present?
      meta
    end

    def admin_module
      true
    end
  end
end
