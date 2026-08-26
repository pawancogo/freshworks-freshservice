# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module ServiceCatalog
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self
      include ::Ticket::RequestItemsConstants
      include Catalog::ItemApiMethods
      include ::Itil::OthersRedis

      private

      def allowed_keys
        @allowed_keys ||= %i[search_context indexed_catalog_columns allow_doc_fields can_see_workspace_fields access_to_workspace?
        workspace_id_from_param? agent_group_visibility_scope permitted_index_params permitted_categories_params permitted_additional_items_params
        subject_place_holders formula_default_placeholders custom_validation_default_placeholders seed_additional_ticket_views? can_seed_ws_sr_ticket_views? shared_fields_limit skip_sr_business_rules? permitted_linked_forms
        permitted_consolidated_forms linked_items_count associated_service_forms permitted_item_filter_params valid_workspace_ids permitted_service_item_params
        item_visibility filter_approvers_based_on_workspace? search_params scoper force_visibility_for_admin_in_support?].freeze
      end

      def itsm_search_context
        ::User.current.agent? ? :service_catalog_search : :portal_catalog_item_search
      end

      # TODO_SC_MSP: Need to covert this to full_text_search once search service starts supporting it
      def msp_search_context
        # :full_text_search
        ::User.current.agent? ? :service_catalog_search : :portal_catalog_item_search
      end

      def itsm_indexed_catalog_columns
        [:account_id, :created_at, :updated_at]
      end

      def msp_indexed_catalog_columns
        itsm_indexed_catalog_columns.concat([:applicable_to_workspace_ids])
      end

      def itsm_allow_doc_fields
        true
      end

      def msp_allow_doc_fields
        false
      end

      def itsm_access_to_workspace?
        true
      end

      def msp_access_to_workspace?
        false
      end

      def itsm_filter_approvers_based_on_workspace?
        false
      end

      def msp_filter_approvers_based_on_workspace?
        true
      end

      def msp_workspace_id_from_param?
        true
      end

      def itsm_workspace_id_from_param?
        false
      end

      def itsm_can_see_workspace_fields
        false
      end

      def msp_can_see_workspace_fields
        true
      end

      def itsm_agent_group_visibility_scope
        {
          all_agents: 1,
          group_level: 2,
          workspace_level: 3
        }
      end

      def msp_agent_group_visibility_scope
        {
          all_agents: 1,
          group_level: 2,
        }
      end

      def itsm_permitted_additional_items_params
        PERMITTED_ADDITIONAL_ITEMS_PARAMS.freeze
      end

      def msp_permitted_additional_items_params
        (PERMITTED_ADDITIONAL_ITEMS_PARAMS + APPLICABLE_TO_WORKSPACE_ID).freeze
      end

      def itsm_permitted_index_params
        PERMITTED_INDEX_PARAMS.freeze
      end

      def msp_permitted_index_params
        (PERMITTED_INDEX_PARAMS + APPLICABLE_TO_WORKSPACE_ID).freeze
      end

      def itsm_permitted_categories_params
        PERMITTED_CATEGORIES_PARAMS.freeze
      end

      def msp_permitted_categories_params
        (PERMITTED_CATEGORIES_PARAMS + APPLICABLE_TO_WORKSPACE_ID).freeze
      end

      def itsm_scoper(context)
        context || ::Workspace.current
      end

      def msp_scoper(context)
        context || Account.current
      end

      def msp_permitted_item_filter_params
        @msp_permitted_items_params ||= %w(workspace_id category_id applicable_to_workspace_id).freeze
      end

      def itsm_permitted_item_filter_params
        @itsm_permitted_items_params ||= %w(workspace_id category_id).freeze
      end

      def msp_permitted_service_item_params
        @msp_permitted_service_item_params ||= [::ServiceCatalog::ServiceItemValidation::ATTRS, :applicable_to_workspace_ids, agent_group_visibilities: { group_id: [] }, requester_group_visibilities: { group_id: []}]
      end

      def itsm_permitted_service_item_params
        @itsm_permitted_service_item_params ||= [::ServiceCatalog::ServiceItemValidation::ATTRS, agent_workspace_visibilities: { workspace_ids: [] }, agent_group_visibilities: { group_id: [] }, requester_group_visibilities: { group_id: []}]
      end

      def itsm_permitted_linked_forms
        ReferenceForm::FieldConstants::LINKED_FORMS_PARAMS.freeze
      end

      def msp_permitted_linked_forms
        (ReferenceForm::FieldConstants::LINKED_FORMS_PARAMS + APPLICABLE_TO_WORKSPACE_ID).freeze
      end

      def itsm_permitted_consolidated_forms
        ReferenceForm::FieldConstants::CONSOLIDATED_FORMS_PARAMS.freeze
      end

      def msp_permitted_consolidated_forms
        (ReferenceForm::FieldConstants::CONSOLIDATED_FORMS_PARAMS + APPLICABLE_TO_WORKSPACE_ID).freeze
      end

      def itsm_subject_place_holders
        {
          service_item: [
            ['{{requestor.name}}', CustomTranslate.by_strategy('catalog.category.item.requester_name'), '', 'requestor_name', { field_type: 'text' }],
            ['{{requestor.firstname}}', CustomTranslate.by_strategy('catalog.category.item.requester_firstname'), '', 'requestor_firstname', { field_type: 'text' }],
            ['{{requestor.lastname}}', CustomTranslate.by_strategy('catalog.category.item.requester_lastname'), '', 'requestor.lastname', { field_type: 'text' }],
            ['{{requested_for}}', I18n.t('catalog.category.item.requested_for'), '', 'requested_for', { field_type: 'text' }],
            ['{{item.name}}', I18n.t('catalog.category.item.item_name'), '', 'item_name', { field_type: 'text' }],
            ['{{item.category_name}}', I18n.t('catalog.category.item.item_category_name'), '', 'item_category_name', { field_type: 'text' }],
            ['{{item.cost_with_currency}}', I18n.t('catalog.category.item.item_cost'), '', 'item_cost', { field_type: 'text' }]
          ],
          custom_fields: []
        }
      end

      def msp_subject_place_holders
        {
          service_item: [
            ['{{contact.name}}', CustomTranslate.by_strategy('catalog.category.item.requester_name'), '', 'requestor_name', { field_type: 'text' }],
            ['{{contact.firstname}}', CustomTranslate.by_strategy('catalog.category.item.requester_firstname'), '', 'requestor_firstname', { field_type: 'text' }],
            ['{{contact.lastname}}', CustomTranslate.by_strategy('catalog.category.item.requester_lastname'), '', 'requestor.lastname', { field_type: 'text' }],
            ['{{contact.client_name}}', CustomTranslate.by_strategy('catalog.category.item.requester_client_name'), '', 'requestor_client_name', { field_type: 'text' }],
            ['{{contact.departments}}', CustomTranslate.by_strategy('catalog.category.item.requester_department_name'), '', 'requestor_department_name', { field_type: 'text' }],
            ['{{contact.location_name}}', CustomTranslate.by_strategy('catalog.category.item.requester_location_name'), '', 'requestor_location_name', { field_type: 'text' }],
            ['{{requested_for}}', I18n.t('catalog.category.item.requested_for'), '', 'requested_for', { field_type: 'text' }],
            ['{{item.name}}', I18n.t('catalog.category.item.item_name'), '', 'item_name', { field_type: 'text' }],
            ['{{item.category_name}}', I18n.t('catalog.category.item.item_category_name'), '', 'item_category_name', { field_type: 'text' }],
            ['{{item.cost_with_currency}}', I18n.t('catalog.category.item.item_cost'), '', 'item_cost', { field_type: 'text' }]
          ],
          custom_fields: []
        }
      end

      # Shared formula default placeholders for both ITSM and MSP
      FORMULA_DEFAULT_PLACEHOLDERS = [
        ['{{name}}', I18n.t('catalog.category.item.item_name'), '', 'item_name'],
        ['{{category_name}}', I18n.t('catalog.category.item.item_category_name'), '', 'item_category_name'],
        ['{{cost}}', I18n.t('catalog.category.item.item_cost'), '', 'item_cost'],
        ['{{short_description}}', I18n.t('catalog.category.item.short_description'), '', 'item_short_description'],
        ['{{delivery_time}}', I18n.t('catalog.category.item.estimated_delivery'), '', 'item_delivery_time']
      ].freeze

      def itsm_formula_default_placeholders
        FORMULA_DEFAULT_PLACEHOLDERS
      end

      def msp_formula_default_placeholders
        FORMULA_DEFAULT_PLACEHOLDERS
      end

      # Shared custom validation default placeholders for both ITSM and MSP
      CUSTOM_VALIDATION_DEFAULT_PLACEHOLDERS = [
        ['{{name}}', I18n.t('catalog.category.item.item_name'), '', 'item_name'],
        ['{{category_name}}', I18n.t('catalog.category.item.item_category_name'), '', 'item_category_name'],
        ['{{short_description}}', I18n.t('catalog.category.item.short_description'), '', 'short_description'],
        ['{{cost}}', I18n.t('catalog.category.item.item_cost'), '', 'item_cost'],
        ['{{estimated_delivery}}', I18n.t('catalog.category.item.estimated_delivery'), '', 'estimated_delivery']
      ].freeze

      def itsm_custom_validation_default_placeholders
        CUSTOM_VALIDATION_DEFAULT_PLACEHOLDERS
      end

      def msp_custom_validation_default_placeholders
        CUSTOM_VALIDATION_DEFAULT_PLACEHOLDERS
      end

      def itsm_item_visibility(_item, _applicable_to_workspace_id)
        true
      end

      def msp_item_visibility(item, applicable_to_workspace_id)
        item.accessible_to_client?(applicable_to_workspace_id)
      end

      def itsm_skip_sr_business_rules?
        false
      end

      def msp_skip_sr_business_rules?
        true
      end

      def itsm_shared_fields_limit
        ::ServiceCatalog::SharedFieldsConstants::MAX_ALLOWED_FIELDS
      end

      def msp_shared_fields_limit
        redis_value = get_others_redis_key(Redis::RedisKeys.key(:service_catalog_shared_fields_limit_msp, Account.current.id))
        (redis_value || ::ServiceCatalog::SharedFieldsConstants::MSP_MAX_ALLOWED_FIELDS).to_i
      end

      def itsm_seed_additional_ticket_views?
        NewFeature.greater_than?(:service_catalog_seed_v2, Account.current.id)
      end

      def msp_seed_additional_ticket_views?
        true
      end

      def itsm_can_seed_ws_sr_ticket_views?
        true
      end

      def msp_can_seed_ws_sr_ticket_views?
        false
      end

      def itsm_valid_workspace_ids
        Account.current.workspaces_from_cache_by_display_ids.keys - [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
      end

      def msp_valid_workspace_ids
        [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
      end

      def itsm_linked_items_count(total_associations_count, _linked_forms_size)
        total_associations_count
      end

      def msp_linked_items_count(total_associations_count, linked_forms_size)
        linked_forms_size || total_associations_count
      end

      def itsm_associated_service_forms(service_form_id, params, cname)
        ::ServiceCatalog::ServiceObjects::SharedFieldAssociationsService.new({form_id: service_form_id, field_id: params[:id]}).fetch_paginated_associations(cname.dig(:prev_token), cname.dig(:next_token), cname.dig(:per_page))
      end

      def msp_associated_service_forms(service_form_id, params, _cname)
        ::ServiceCatalog::ServiceObjects::SharedFieldAssociationsService.new({form_id: service_form_id, field_id: params[:id]}).get_field_associations
      end

      def itsm_search_params(workspace_id)
        workspace_id.present? ? { workspace_id: workspace_id } : {}
      end

      def msp_search_params(workspace_id)
        workspace_id = workspace_id.presence || ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        { workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: construct_applicable_to_workspace_id(workspace_id, true) }
      end

      def itsm_force_visibility_for_admin_in_support?
        false
      end

      def msp_force_visibility_for_admin_in_support?
        true
      end
    end
  end
end
