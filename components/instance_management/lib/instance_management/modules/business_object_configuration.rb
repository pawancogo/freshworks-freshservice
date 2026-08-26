# frozen_string_literal: true
# rubocop:disable all
module InstanceManagement
    module Modules
        class BusinessObjectConfiguration < InstanceManagement::Core::Configuration
            include InstanceManagement::Modules::Concerns::BaseConditionConfigurationConcern
            include Itil::BusinessObject::LegoUtil

            def scoper
                Workspace.current.ws_business_objects
            end

            def export(model)
                BusinessObjectBlueprint.render_as_hash(model, view: :config_export)
            end

            def import(business_object, api_name, model_hash, import_options = {})
                business_object ||= scoper.new(api_name: api_name)
                business_object.assign_attributes(model_hash.slice(*%i(title description id_field)))
                exclude_lookup_fields(model_hash[:fields], business_object) if import_options[:first_pass] # remove lookup fields during first cycle
                transform_api_names(model_hash[:fields])
                raise InstanceManagement::Exceptions::ImportValidationException.new('Validation Failed: Name has already been taken') if business_object.invalid? && business_object.errors[:name].present?
                if business_object.new_record?
                    update_entity_params = model_hash.deep_dup
                    create_lego_fields(business_object, model_hash)
                    update_lego_fields(business_object, update_entity_params, check_fields: true)
                else
                    model_hash[:fields] = reorder_fields(model_hash[:fields], business_object) unless import_options[:first_pass]
                    update_lego_fields(business_object, model_hash)
                end
                business_object.save!
                import_result(:completed, business_object)
            end

            def populate_all_configuration
                super
                scoper.find_each(batch_size: 300) do |record|
                    record.safe_send(:populate_lego_field_api_names)
                end
            end

            def verify_all_configurations
                scoper.find_each(batch_size: 300) do |record|
                    validate_configuration(record)
                    verify_in_batches(record.lego_fields)
                end
                instance_config_ids_tracker
            end

            private

            def create_lego_fields(business_object, entity_params)
                fields = entity_params[:fields]
                entity_params[:fields].reject! { |field| field[:fields].present? }
                lego_entity = create_lego_entity(entity_params, false,  bo_api_name: business_object.api_name )
                raise StandardError unless lego_entity

                business_object.lego_entity_id = lego_entity.id
                business_object
            end

            def update_lego_fields(business_object, entity_params, options = {})
                map_lego_fields_id(entity_params[:fields], business_object.lego_entity)
                reconcile_id_and_primary_fields(entity_params, business_object.lego_entity)
                lego_entity = update_lego_entity(business_object.lego_entity_id, entity_params)
                raise StandardError unless lego_entity
                business_object
            end

            # (x) denotes primary field
            # s: [a(x) b] | t: [a(x) b]
            # s: [a(x) b] | t: [a b(x)]
            # s: [a(x) b] | t: [a b]
            # s: [a(x) b] | t: [b]
            # s: [a b]    | t: [a(x) b]
            # s: [b]      | t: [a(x)]
            def reconcile_id_and_primary_fields(src_entity_data, tgt_entity)
                if Account.current.ticket_custom_lookup?
                    sn = src_entity_data.dig(:form_options, :fs_identity_fields)
                    tn = tgt_entity.form_options['fs_identity_fields']
                    if tn && (!sn || (tn != sn))
                        sf = src_entity_data[:fields].detect { |f| f[:name] == tn }
                        sf && sf[:id] && raise(::InstanceManagement::Exceptions::ImportValidationException.new(I18n.t('admin.business_object.identity_field')))
                    end
                end

                k = '_primary'.to_sym

                spf = nil
                sm = src_entity_data[:fields].each_with_object({}) do |f, o|
                    f[:field_options] ||= {}
                    !spf && f[:field_options].key?(k) && (spf = f)
                    f[:id] && (o[f[:id]] = f)
                end
                tpf = tgt_entity.fields.detect { |f| f.field_options.key?(k.to_s) }

                if tpf && sm.key?(tpf.id)
                    spf && spf[:field_options].delete(k)
                    sm[tpf.id][:field_options][k] = true
                else
                    spf && spf[:id] && spf[:field_options].delete(k)
                end

                nil
            end

            def map_lego_fields_id(fields, lego_entity)
                lego_field_map = lego_entity.fields.group_by(&:name)

                fields.each do |field|
                    lego_field = lego_field_map[field[:name]]&.first
                    next unless lego_field
                    field[:id] = lego_field.id if field[:id].blank?
                    if lego_field.type.eql?(Itil::BusinessObject::BoConstants::FIELD_TYPES[:section])
                        field[:fields].each do |nested_field|
                            nested_lego_field = lego_field.fields.find {|f| f.name.eql?(nested_field[:name]) }
                            nested_field[:id] = nested_lego_field.id if nested_field[:id].blank?
                        end
                    end
                end
            end

            def transform_api_names(fields)
                fields.each do |field|
                    transform_lookup_field(field) if co_lookup_field?(field)
                    field_options = field[:field_options]
                    next if field_options.blank?

                    case
                    when field_options.key?(:catalog_item_id) && field_options.key?(:field_id)
                        transform_item_data(field_options)
                    when field_options.key?(:field_id)
                        transform_source_data(field_options)
                    when field_options.key?(:custom_object_id)
                        transform_bo_data(field_options)
                    end
                end
            end

            def transform_item_data(field_options)
                field_options[:catalog_item_id] = resolve(:CatalogItemConfiguration, field_options[:catalog_item_id])
                item = Account.current.catalog_items.find_by(id: field_options[:catalog_item_id])

                if item.present?
                    field = item.flat_fields.find { |field| field.safe_send(:entity_api_name).eql?(field_options[:field_id]) }
                    field_options[:field_id] = field&.id || field_options[:field_id]
                end
            end

            def transform_source_data(field_options)
                api_name = field_options[:field_id]

                field_id = case DD_SOURCE_NAME_BY_ID[field_options[:source_id].to_i]
                when :ticket
                    resolve(:TicketFieldConfiguration, api_name)
                when :problem
                    resolve(:ProblemFieldConfiguration, api_name)
                when :change
                    resolve(:ChangeFieldConfiguration, api_name)
                when :release
                    resolve(:ReleaseFieldConfiguration, api_name)
                when :requester
                    resolve(:UserFieldConfiguration, api_name)
                when :service_catalog_shared_fields
                    resolve(:ServiceCatalogSharedFieldConfiguration, api_name)
                end

                field_options[:field_id] = field_id if field_id.present?
            end

            def transform_bo_data(field_options)
                bo_id = resolve(:BusinessObjectConfiguration, field_options[:custom_object_id], save_partially_completed: true)
                field_options[:custom_object_id] = bo_id if bo_id.present?
            end

            def construct_hyperlink(model)
                "/ws/#{model.workspace_id}/a/admin/custom_objects/#{model.id}"
            end

            def fallback_url(workspace_id)
                "/ws/#{workspace_id}/a/admin/custom_objects"
            end

            def exclude_lookup_fields(fields, business_object)
                lookup_check = false
                lego_field_names = business_object.new_record? ? [] : business_object.lego_fields.group_by(&:name)
                fields.reject! { |field| co_lookup_field?(field) && !lego_field_names.include?(field[:name]) && lookup_check = co_lookup_field?(field) }
                mark_partially_completed_status(Workspace.current, :BusinessObjectConfiguration, business_object.api_name) if lookup_check
            end

            def reorder_fields(ordered_fields, business_object) # need to reorder since lego only support new field addition at the end
                new_order, lookup_order = [], []
                lego_field_names = business_object.lego_fields.group_by(&:name)
                ordered_fields.each_with_index do |field, ind|
                    lego_field_names.include?(field[:name]) ? new_order << ind : lookup_order << ind
                end
                new_order.concat(lookup_order)
                new_order.map { |ind| ordered_fields[ind] }
            end

            def transform_lookup_field(field)
                bo_id = resolve(:BusinessObjectConfiguration, field[:related_entity_id], { save_partially_completed: true })
                bo = Workspace.current.business_objects.find_by(id: bo_id)
                bo && (field[:related_entity_id] = bo.lego_entity_id)
            end

            def co_lookup_field?(field)
                field[:type].eql?(FIELD_TYPES[:relationship]) && field[:field_options].key?(:custom_object_id)
            end
        end
    end
end
# rubocop:enable all
