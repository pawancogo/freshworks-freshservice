# frozen_string_literal: true
module ServiceCatalog
  class ServiceItemDelegator < BaseDelegator
    validate :validate_workspace_id
    validate :validate_category_id
    validate :validate_catalog_item_name
    validate :validate_display_to_requester_field
    validate :handle_requester_visibility_params
    validate :handle_agent_visibility_params
    validate_for_account :validate_applicable_to_workspace_ids, mode: :msp

    def initialize(request_params)
      super(request_params)
      @item = request_params[:service_item]
      @workspace_id = request_params[:workspace_id]
      @applicable_to_workspace_ids = request_params[:service_item][:applicable_to_workspace_ids]
      @action = request_params[:action].to_sym if request_params[:action].present?
      @display_id = request_params[:id] if @action == :update
    end

    private

    def validate_workspace_id
      return true if @workspace_id.nil?
      return errors.add(:workspace_id, message: I18n.t('js_translations.workspace.validation.invalid_workspace_id')) unless fetch_workspace_ids.include?(@workspace_id)
    end

    def fetch_workspace_ids
      WorkspaceStrategies::Helpers::ServiceCatalog.fetch('valid_workspace_ids')
    end

    def validate_applicable_to_workspace_ids
      return if @applicable_to_workspace_ids.blank?

      invalid_workspace_ids = @applicable_to_workspace_ids - Account.current.workspaces_from_cache_by_display_ids.keys
      return if invalid_workspace_ids.blank?

      errors.add(:applicable_to_workspace_ids, :invalid_client_id, invalid_client_ids: invalid_workspace_ids.join(', '), code: :invalid_workspace_id)
    end

    def validate_category_id
      return errors.add(:category_id, message: 'Invalid category id') unless Workspace.current.catalog_categories.exists?(id: @item[:category_id])
    end

    def validate_catalog_item_name
      @action == :create && validate_catalog_item_name_on_create
      @action == :update && validate_catalog_item_name_on_update
    end

    def validate_catalog_item_name_on_create
      return unless Workspace.current.catalog_items.active.exists?(name: @item[:name])
      errors.add(:name, message: I18n.t('automations.duplicate_title'))
    end

    def validate_catalog_item_name_on_update
      service_items = Workspace.current.catalog_items.active.where(name: @item[:name])
      return if service_items.count == 0 || (service_items.count == 1 && service_items[0][:display_id].to_s == @display_id)
      errors.add(:name, message: I18n.t('automations.duplicate_title'))
    end

    def validate_display_to_requester_field
      fetch_reference_form if shared_fields_feature_enabled?
      @item[:custom_fields].each do |field_key|
        merge_shared_fields_data(field_key) if shared_field_referenced(field_key)
        field_options = field_key[:field_options]
        return unless field_options
        field_options[:visible_in_portal] = true unless field_options.key?(:visible_in_portal)
        if field_options.key?(:displayed_to_requester)
          display_to_requester = (field_options[:displayed_to_requester] == false) && (field_options[:requester_can_edit] == true)
          errors.add(:displayed_to_requester, message: :boolean_true) if display_to_requester
        else
          field_options[:displayed_to_requester], field_options[:requester_can_edit] = field_options[:visible_in_portal]
        end
      end
    end

    def handle_requester_visibility_params
      @item[:requester_group_visibilities] = {} if @item[:group_visibility] == Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:all_requesters]
      validate_visibility_group_ids(@item[:requester_group_visibilities][:group_id], 'requester_groups', :requester_group_visibilities) if @item[:group_visibility] == Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]
    end

    def handle_agent_visibility_params
      case @item[:agent_group_visibility]
      when WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents]
        @item[:agent_group_visibilities] = {}
        @item[:agent_workspace_visibilities] = {}
      when WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level]
        validate_visibility_group_ids(@item[:agent_group_visibilities][:group_id], 'groups', :agent_group_visibilities)
        @item[:agent_workspace_visibilities] = {}
      when WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level]
        validate_visibility_workspace_ids
        @item[:agent_group_visibilities] = {}
      end
    end

    def validate_visibility_group_ids(group_id, group_type, visibility)
      errors.add(visibility, 'Invalid group_id') unless Account.current.safe_send(group_type).exists?(id: group_id)
    end

    def validate_visibility_workspace_ids
      return unless WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level]

      workspace = fetch_workspace_ids & (@item.dig(:agent_workspace_visibilities, :workspace_ids) || [])
      errors.add(:workspace_ids, I18n.t('js_translations.workspace.validation.invalid_workspace_id')) if workspace.blank?
    end

    # Workspace.current is an optional for public APIs
    def fetch_workspace
      Workspace.find_by(display_id: @workspace_id).make_current unless @workspace_id.nil?
      Workspace.current || Workspace.primary_workspace
    end

    def fetch_reference_form
      @reference_form ||= (fetch_workspace).service_catalog_reference_form
    end

    def invalid_shared_field_error(field)
      errors.add(:reference, I18n.t('sr_shared_fields.no_shared_field_found', shared_field_id: field[:reference][:field_id]))
    end

    def merge_shared_fields_data(field)
      invalid_shared_field_error(field) and return if @reference_form.nil?
      shared_field = @reference_form.find_field_by(:id, field[:reference][:field_id])
      invalid_shared_field_error(field) and return if shared_field.nil? || shared_field.safe_send('deleted') == true || shared_field.archived?
      merge_all_values(field, shared_field)
    end

    def merge_all_values(field, shared_field)
      merge_base_values(field, shared_field)
      merge_choices(field, shared_field) if field[:field_type].to_sym == :custom_dropdown || field[:field_type].to_sym == :custom_multi_select_dropdown
      merge_field_options(field, shared_field)
      field.permit!
    end

    def merge_base_values(field, shared_field)
      field[:reference][:form_id] = @reference_form.service_form_id
      field[:field_type] = shared_field.field_type if shared_field.respond_to?('field_type')
      field[:custom] = true
      field[:derived] = true
      field[:visible] = field[:visible] || true
      field[:action] = field[:id].nil? ? :create : :update
      field[:label] = shared_field.label
      field[:placeholder] = shared_field.placeholder
      atrs = %w(visible required name).freeze
      atrs.each do |attribute|
        field[attribute.to_sym] = shared_field.safe_send(attribute) if shared_field.respond_to?(attribute) && field[attribute.to_sym].nil?
      end
    end

    def merge_field_options(field, shared_field)
      field[:field_options] = {} if field[:field_options].nil?
      field[:field_options].merge!(shared_field.safe_send('field_options'))
      field[:reference][:field_options] = shared_field.safe_send('field_options')
      field[:field_options][:im_api_name] = nil if field[:id].nil?
      field[:field_options][:dependent] = false
      field[:field_options][:visible_in_portal] = true if field[:field_options][:visible_in_portal].nil?
    end

    def merge_choices(field, shared_field)
      parse_choices(field, shared_field)
    end

    def parse_choices(field, shared_field)
      field_choices = []
      shared_field.safe_send('choices').each do |choice|
        field_choices << { id: choice.safe_send('id'), value: choice.safe_send('value'), position: choice.safe_send('position') }
      end
      field[:choices] = field_choices
    end

    def shared_fields_feature_enabled?
      ::Account.current.features_included?(::FeatureConstants::SERVICE_CATALOG)
    end

    def shared_field_referenced(field)
      shared_fields_feature_enabled? && field&.dig(:reference, :field_id) != nil
    end
  end
end
