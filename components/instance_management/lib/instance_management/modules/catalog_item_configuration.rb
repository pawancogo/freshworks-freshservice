# frozen_string_literal: true

module InstanceManagement
  module Modules
    class CatalogItemConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Helpers::CatalogItemFieldHelper
      include InstanceManagement::Modules::Concerns::EmbeddedChecklistTemplateMappingsImport

      def scoper
        Workspace.current.catalog_items.active.includes(%i[category additional_items ci_type icon requester_group_visibilities agent_group_visibilities agent_workspace_visibilities]).order(:display_id)
      end

      def find_config_by_api_name(api_name, workspace = Workspace.current)
        workspace.catalog_items.find_by(api_name: api_name) || Account.current.catalog_items.find_by(api_name: api_name)
      end

      def export(model)
        Catalog::ItemBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(item, api_name, model_hash, import_options = {})
        item ||= scoper.new(api_name: api_name)
        embedded_checklist_mappings = model_hash.delete(:checklist_template_mappings)
        model_hash[:category_id] = resolve(:CatalogCategoryConfiguration , model_hash.delete(:category_api_name))
        model_hash[:template_id] = resolve(:DocumentTemplateConfiguration , model_hash.delete(:document_api_name))
        resolve_config(model_hash)
        resolve_agent_group_visibilities(model_hash)
        resolve_requester_group_visibilities(model_hash)
        resolve_agent_ws_visibilities(model_hash)
        resolve_asset(model_hash)
        resolve_attached_product(model_hash)
        shared_fields = resolve_shared_fields(model_hash)
        build_fields(item, model_hash[:fields], shared_fields)
        model_hash[:item_mappings_attributes] = build_additional_items(model_hash.delete(:item_mappings_attributes), item) || {}
        icon_attrs = build_icon_attributes(model_hash)
        incoming_field_api_names = []
        unless account_clone?
          model_hash.delete(:display_id)
          incoming_field_api_names = fetch_field_api_names(model_hash[:fields])
        end
        item.assign_attributes(model_hash)
        resolve_co_lookup(item, incoming_field_api_names)
        set_icon_attributes(item, icon_attrs)

        # Ensuring the loaner case failure dependency for asset type & product,
        # similar type errors also will be handled with saving in draft state to skip validations
        if !item.save
          base_errors = item.errors[:base].join(', ')
          item.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
          item.save!
          raise InstanceManagement::Exceptions::DraftException.new(base_errors)
        end
        apply_embedded_checklist_template_mappings_import!(item, embedded_checklist_mappings)
        import_result(:completed, item)
      end

      private

      def resolve_config(model_hash)
        model_hash[:configs] || return
        ::InstanceManagement::Utils.each_requested_for_condition(model_hash[:configs]) do |cond, mod, klass|
          cond['value'], ok = ::InstanceManagement::Utils.test_resolve_static_field(cond['value'])
          unless ok
            o = mod.find_by(api_name: cond['value'])
            e = InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration',
                Workspace.current.entity_api_name, klass, cond['value'])
            selective_sync? && !o && (raise e)
            o && (cond['value'] = o.id.to_s)
          end
        end
      end

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/catalog/items/#{model.display_id}/edit"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/catalog/items"
      end

      def resolve_agent_group_visibilities(model_hash)
        return if model_hash[:agent_group_visibilities].blank?
        model_hash[:agent_group_visibilities][:group_id].map! { |api_name| resolve(:AgentGroupConfiguration, api_name) || api_name }
      end

      def resolve_requester_group_visibilities(model_hash)
        return if model_hash[:requester_group_visibilities].blank?
        requester_group_ids = (model_hash[:requester_group_visibilities][:group_id] || []).map { |api_name| resolve(:RequesterGroupConfiguration, api_name) }
        model_hash[:requester_group_visibilities][:group_id] = requester_group_ids.compact
      end

      def resolve_agent_ws_visibilities(model_hash)
        return if model_hash[:agent_workspace_visibilities].blank?
        model_hash[:agent_workspace_visibilities][:group_id] = Account.current.workspaces_from_cache.where(api_name: model_hash[:agent_workspace_visibilities][:group_id]).pluck(:display_id)
      end

      def build_fields(item, field_hash, shared_fields)
        new_api_names = []
        field_hash.each do |field_attributes|
          field_attributes[:name] = transform_name(field_attributes[:name])
          is_nested_field = field_attributes[:fields].present?
          build_nested_fields(field_attributes[:fields], item, shared_fields)
          resolve_derived_field(field_attributes, shared_fields) if field_attributes[:derived] && shared_fields.present?
          resolve_field_options(field_attributes, item)
          field = item.find_field_by(:im_api_name, field_attributes[:field_options][:im_api_name])
          api_name_mapper = fetch_api_name_mapper(field, field_attributes)
          build_choices(field_attributes, api_name_mapper, is_nested_field) if field_attributes[:choices].present?
          resolve_choice_dependent_ids(field_attributes)
          field_attributes[:parent_id] = nil
          if field.present?
            field_attributes[:column_name] = field.column_name
          else
            field_attributes.delete(:column_name)
          end
          next if field.nil?
          field_attributes[:id] = field.id if field_attributes[:type] == field.type
          @item_field_choice_cache = {}
          new_api_names << field_attributes[:name]
        end
      end

      def resolve_field_options(field_attributes, item = nil)
        super
        section_field_option = field_attributes[:field_options][:section_info].each do |options|
          options[:sectionFields].map! do |field_name|
            next if field_name.nil?
            item_field_name_cache[transform_name(field_name)] || field_name
          end
        end
        field_attributes[:field_options][:section_info] = section_field_option.to_json unless section_field_option.nil?
      end

      def existing_api_name(fields)
        fields.map { |choice| [choice.name, choice.id] }.to_h
      end

      def build_icon_attributes(model_hash)
        icon_hash = model_hash.delete(:icon)
        return {} if icon_hash.blank?
        {
          content_remote_url: icon_hash[:content_path],
          content_content_type: icon_hash[:content_content_type],
          content_file_size: icon_hash[:content_file_size],
          content_file_name: icon_hash[:content_file_name]
        }
      end

      def set_icon_attributes(item, icon_attrs)
        return if icon_attrs.blank?
        begin
          RequestStore.store[:force_icon_image] = true
          item.icon_attributes = icon_attrs
        rescue => e
          ::Utils::TaggedLogger.info("message = #{e.message}", 'SetCatalogItemIcon')
          ::Utils::TaggedLogger.info("backtrace = #{e.backtrace}", 'SetCatalogItemIcon')
        ensure
          RequestStore.delete(:force_icon_image)
        end
      end

      def build_additional_items(bundle_item_attributes, item)
        return if bundle_item_attributes.blank?
        item_ids = []
        bundle_item_mappings = {}
        index_key = 0

        item_mappings_cache = item.item_mappings.map { |item_mapping|  [item_mapping.additional_item_id, item_mapping.id] }.to_h
        bundle_item_attributes.each.with_index(1) do |(mandatory, item_api_name, workspace_api_name), num|
          item_id = resolve(:CatalogItemConfiguration, item_api_name, workspace_api_name: workspace_api_name, allow_missing_workspace: true, save_partially_completed: true)
          next if item_id.blank?
          item_ids << item_id
          bundle_item_mappings[index_key.to_s] = { _destroy: false, additional_item_id: item_id, position: num, mandatory: mandatory, id: item_mappings_cache[item_id]}
          index_key += 1
        end

        item.item_mappings.each do |bundle_item|
          next if bundle_item.additional_item_id.in?(item_ids)
          bundle_item_mappings[index_key.to_s] = { _destroy: true, additional_item_id: bundle_item.additional_item_id, position: bundle_item.position, mandatory: bundle_item.mandatory, id: bundle_item.id}
          index_key += 1
        end unless item.new_record?
        bundle_item_mappings
      end

      def resolve_co_lookup(item, incoming_field_api_names)
        all_field_obj = item.flat_fields
        all_field_obj.each do |field|
          next unless incoming_field_api_names.include?(field.send(:im_api_name))
          field_options = field.field_options
          if field_options && field_options[:bo_id].present?
            field_options[:bo_id] = resolve(:'BusinessObjectConfiguration', field_options[:bo_api_name], save_partially_completed: true)
            data_source = field_options[:data_source].split('_')
            data_source[-1] = field_options[:bo_id]
            field_options[:data_source] = data_source.join('_')
            conditions = JSON.parse(field_options[:conditions])
            conditions.each do |_category, rules|
              resolve_co_filter(rules, all_field_obj)
            end
            field_options[:conditions] = conditions.to_json
          end
        end
      end

      def resolve_attached_product(model_hash)
        return if model_hash[:product_id].blank?
        model_hash[:product_id] = resolve(:'ProductConfiguration', model_hash[:product_id])
      end

      def resolve_asset(model_hash)
        return if model_hash[:ci_type_id].blank?
        model_hash[:ci_type_id] = resolve(:AssetTypeConfiguration, model_hash[:ci_type_id])
      end

      def resolve_co_filter(rules, all_field_obj)
        rules.each do |cond|
          if cond['parent_value'].eql?('item_fields')
            cond['value'] = all_field_obj.find { |i| i.api_name.eql?(cond['value']) }&.name
          elsif cond['parent_value'].eql?('current_user')
            resolved_id = resolve(:UserFieldConfiguration, cond['value'])
            cond['value'] = Account.current.all_contact_fields.find_by(id: resolved_id)&.name
          else
            Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(cond, self)
            cond.delete('resolver_meta')
            cond.delete('name_module_type')
            cond.delete('name_api_name')
            cond.delete('lego_field_partially_completed')
          end
        end
      end

      def resolve_shared_fields(model_hash)
        shared_field_api_names = model_hash.delete(:shared_field_api_names)
        shared_field_api_names.index_with { |sf_api_name| resolve(:ServiceCatalogSharedFieldConfiguration, sf_api_name) }
      end

      def resolve_derived_field(field_attributes, shared_fields)
        reference_field_options = field_attributes[:reference].delete(:field_options)
        field_attributes[:reference][:field_id] = shared_fields[reference_field_options[:im_api_name]]
        field_attributes[:reference][:form_id] = reference_form.service_form_id
      end

      def reference_form
        Workspace.current.service_catalog_reference_form
      end

      def populate_all_configuration
        super
        scoper.find_each(batch_size: 300) do |record|
          record.safe_send(:populate_field_configurations)
        end
      end

      def verify_all_configurations
        scoper.find_each(batch_size: 300) do |record|
          validate_configuration(record)
          verify_in_batches(record.flat_fields)
        end
        instance_config_ids_tracker
      end
    end
  end
end
