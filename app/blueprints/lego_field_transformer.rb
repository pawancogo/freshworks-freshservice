# frozen_string_literal: true
class LegoFieldTransformer < InstanceManagementTransformer
    include Itil::BusinessObject::BoConstants
    
    REMOVEABLE_ATTRIBUTES = %i(id parent_id position)

    def transform(result_hash, object, options = {})
        result_hash.merge!(JSON.parse(object.to_json).symbolize_keys)
        result_hash.except!(*REMOVEABLE_ATTRIBUTES)

        result_hash[:fields].each do |field|
            field.symbolize_keys!
            field.except!(*REMOVEABLE_ATTRIBUTES)
        end
        result_hash.except!(:fields) unless result_hash[:fields]
        transform_lego_entity_id(result_hash) if result_hash[:type].eql?(FIELD_TYPES[:relationship])
        if result_hash[:field_options].present?
            field_options = result_hash[:field_options]
            case
            when field_options.key?('field_id') && field_options.key?('catalog_item_id')
                transform_item_data(field_options)
            when field_options.key?('field_id')
                transform_source_data(field_options)
            when field_options.key?('custom_object_id')
                transform_bo_data(field_options)
            end
            result_hash[:field_options] = field_options
        end
        super
    end

    private

    def transform_item_data(field_options)
        item_id = field_options['catalog_item_id']
        field_id = field_options['field_id']

        item = Account.current.catalog_items.active.find_by(id: item_id)
        field = item.flat_fields.find { |field| field.id.eql?(field_id) } if item.present?

        field_options['catalog_item_id'] = construct_dependency(item, item_id, :CatalogItemConfiguration)
        field_options['field_id'] = construct_dependency(field, field_id, :CatalogItemFormFieldConfiguration)
    end

    def transform_source_data(field_options)
        field_id = field_options['field_id']
        config_module_type = nil

        lego_source = case DD_SOURCE_NAME_BY_ID[field_options['source_id'].to_i]
        when :ticket
          config_module_type = :TicketFieldConfiguration
          Account.current.ticket_fields.find_by(id: field_id)
        when :problem
          config_module_type = :ProblemFieldConfiguration
          Account.current.problem_fields.find_by(id: field_id)
        when :change
          config_module_type = :ChangeFieldConfiguration
          Account.current.change_fields.find_by(id: field_id)
        when :release
          config_module_type = :ReleaseFieldConfiguration
          Account.current.release_fields.find_by(id: field_id)
        when :requester
          config_module_type = :UserFieldConfiguration
          Account.current.all_contact_fields.find_by(id: field_id)
        when :service_catalog_shared_fields
          config_module_type = :ServiceCatalogSharedFieldConfiguration
          ServiceCatalog::ReferenceForm.find_shared_field(field_id)
        end

        field_options['field_id'] = construct_dependency(lego_source, field_id, config_module_type)
    end

    def transform_bo_data(field_options)
      bo = Account.current.business_objects.find_by(id: field_options['custom_object_id'])
      field_options['custom_object_id'] = construct_dependency(bo, field_options['custom_object_id'], :BusinessObjectConfiguration)
    end

    def transform_lego_entity_id(field)
      bo = Account.current.business_objects.find_by(lego_entity_id: field[:related_entity_id])
      field[:related_entity_id] = construct_dependency(bo, field[:related_entity_id], :BusinessObjectConfiguration)
    end
end
