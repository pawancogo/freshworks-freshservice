# frozen_string_literal: true
module Va
  module ItamEntitiesDefinitionHelper
    DATA_URL_FOR_ENTITY_SEARCH = {
      'device' => '/api/_/itam/device/autocomplete',
      'asset' => '/api/_/itam/asset/autocomplete',
      'resource' => '/api/_/itam/resource/autocomplete',
      'business_service' => '/api/_/itam/businessservice/autocomplete'
    }

    CI_TYPE_TO_CONDITION_LABEL = {
      device: 'admin.workflow.placeholders.associated_inventory_devices',
      resource: 'admin.workflow.placeholders.associated_inventory_resources',
      asset: 'admin.workflow.placeholders.associated_inventory_assets',
      business_service: 'admin.workflow.placeholders.associated_business_services',
      impacted_business_service: 'admin.workflow.placeholders.impacted_business_services'
    }

    private

    def impacted_service_event_def
      Account.current.itam_powered_from_device42? ? [:impacted_d42_business_service_added, :impacted_business_service_added, :label, nil, 0] : [:impacted_service_added, :impacted_service_added, :label, nil, 0]
    end

    def d42_entities_filter_defs
      filters = []
      return filters if Workspace.current.global_workspace? || !Account.current.ham_enabled?
      Itam::Constants::CI_CATEGORIES.each do |entity|
        filters << { name: :"associated_d42_#{entity}_ids", value: t(CI_TYPE_TO_CONDITION_LABEL[entity.to_sym]), domtype: :autocomplete_multiple_select, operatortype: :multi_dropdown, choices: [], data_url:  DATA_URL_FOR_ENTITY_SEARCH[entity] }
      end
      filters
    end

    def impacted_business_service_filter_def
      [{ name: :impacted_d42_business_service_ids, value: t(CI_TYPE_TO_CONDITION_LABEL[:impacted_business_service]), domtype: :autocomplete_multiple_select, operatortype: :multi_dropdown, choices: [], data_url: DATA_URL_FOR_ENTITY_SEARCH["business_service"] }]
    end

    def add_itam_entity_names(filter_data)
      data = filter_data[:any] || filter_data[:all]
      return if data.blank?
      data.collect do |f|
        if Itam::WorkflowUtils::WF_CONDITION_ID_TO_ITAM_ENTITY.key?(f[:name].to_sym)
          if f[:value].present?
            ci_names_by_id_hash = Itam::WorkflowUtils.entity_names_by_ids(f[:value], Itam::WorkflowUtils::WF_CONDITION_ID_TO_ITAM_ENTITY[f[:name].to_sym])
            f[:ci_names] = ci_names_by_id_hash.map { |record| [ record['id'], record['name'] ] }
          else
            f[:ci_names] = []
          end
        end
      end
    end

    def add_itam_meta_values(meta_hsh, value)
      meta_hsh[:asset_types] = itam_lookup_field_meta_values(value['asset_types'], :asset_types) if value['asset_types'].present?
      meta_hsh[:physical_subtypes] = itam_lookup_field_meta_values(value['physical_subtypes'], :physical_subtypes) if value['physical_subtypes'].present?
    end

    def itam_lookup_field_meta_values(ids, entity_type)
      ids = [ids] unless ids.is_a?(Array)
      records = Itam::WorkflowUtils.entity_names_by_ids(ids, entity_type)
      records.map { |record| [ record['id'], record['name'] ] }.to_h
    end
  end
end
