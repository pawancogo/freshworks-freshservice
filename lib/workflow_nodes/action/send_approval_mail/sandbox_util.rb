# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      module SandboxUtil
        private

        def transform_send_approval_mail_v2(n_data)
          keys_to_delete = []
          n_data[:value].each do |item|
            case item[:type].to_sym
            when :user_data
              item[:value] = transform_lookup_value(:send_approval_mail, item[:value])
            when :cab_agents
              item[:value] = transform_lookup_value(:send_approval_mail, item[:value])
            when :lookup_data
              transform_lookup_data_meta(item, n_data)
            when :sr_lookup_fields
              sr_item_id, field_name = item[:value].split('.', 2).map(&:to_sym)
              sr_item_api_name, field_api_name, n_data[:meta] = transform_sr_lookup_fields(sr_item_id, field_name, n_data[:meta], keys_to_delete)
              item[:item_api_name] = sr_item_api_name
              item[:field_api_name] = field_api_name
              item.delete(:value)
            else
              item
            end
          end

          n_data[:meta] = transform_cab_meta(n_data[:meta])
          keys_to_delete.uniq.each do |item|
            n_data[:meta][:sr_lookup_fields].delete(item)
          end
          n_data['V1'] = transform_send_approval_mail_v1(n_data['V1']) if n_data['V1'].present?
          n_data
        end

        def transform_lookup_data_meta(item, n_data)
          field_name = item[:value]
          api_name = transform_field_name(field_name)
          n_data[:meta] = transform_approval_lookup_meta(n_data[:meta], item[:type], field_name, api_name)
          item[:value] = api_name
        end

        def transform_approval_lookup_meta(meta_hash, type, field_name, api_name)
          return meta_hash if field_name == api_name

          Rails.logger.info "[SANDBOX_LOGGER][LOOKUP] #{api_name} - #{field_name} - #{meta_hash}"
          meta_hash[:lookup_data][field_name.to_sym][:value] = api_name
          meta_hash[:lookup_data][api_name] = meta_hash[:lookup_data][field_name.to_sym]
          meta_hash[:lookup_data].delete(field_name.to_sym)
          meta_hash
        end

        def transform_sr_lookup_fields(sr_item_id, field_name, meta_hash, key_to_delete)
          Rails.logger.info "[SANDBOX_LOGGER][SR_LOOKUP] #{sr_item_id} - #{field_name} - #{meta_hash}"
          sr_item = Account.current.catalog_items.find_by(id: sr_item_id.to_s)
          sr_item_api_name = construct_dependency(sr_item, sr_item_id, :CatalogItemConfiguration)
          return [sr_item_id, field_name, meta_hash] if sr_item_id == sr_item_api_name # deleted SR item

          field = (sr_item.flat_fields || {}).find { |field| field.name.eql?(field_name.to_s) }
          field_api_name = construct_dependency(field, field_name, :CatalogItemFormFieldConfiguration)

          if field_name == field_api_name # deleted field
            meta_hash[:sr_lookup_fields][sr_item_api_name] ||= {}
            meta_hash[:sr_lookup_fields][sr_item_api_name][field_name] = meta_hash[:sr_lookup_fields][sr_item_id][field_api_name].deep_dup
            key_to_delete << sr_item_id
          else
            meta_hash[:sr_lookup_fields][sr_item_id][field_name][:value] = field_api_name
            meta_hash[:sr_lookup_fields][sr_item_api_name] ||= {}
            meta_hash[:sr_lookup_fields][sr_item_api_name][field_api_name] = meta_hash[:sr_lookup_fields][sr_item_id][field_name].deep_dup
            key_to_delete << sr_item_id
          end
          [sr_item_api_name, field_api_name, meta_hash]
        end

        def transform_send_approval_mail_v1(n_data)
          transform_lookup_data(n_data)
          n_data = transform_send_approval_mail(n_data)
          transform_sr_fields(n_data)
          n_data
        end

        def transform_cab_meta(meta_hash)
          return meta_hash if meta_hash[:cab_data].nil?

          meta_hash[:cab_data] = transform_value(meta_hash[:cab_data], :cab_group_id)
          meta_hash
        end

        def resolve_send_approval_mail_v2(n_data)
          key_to_delete = []
          n_data[:value].each do |item|
            case item[:type].to_sym
            when :user_data
              item[:value] = resolve_lookup_value(:send_approval_mail, item[:value])
            when :cab_agents
              item[:value] = resolve_lookup_value(:send_approval_mail, item[:value])
            when :lookup_data
              resolve_lookup_data_meta(item, n_data)
            when :sr_lookup_fields
              sr_item_id, field_name, n_data[:meta] = resolve_sr_lookup_fields(item[:item_api_name], item[:field_api_name], n_data[:meta], key_to_delete)
              item[:value] = "#{sr_item_id}.#{field_name}"
              item.delete(:field_api_name)
              item.delete(:item_api_name)
            else
              item
            end
          end

          n_data[:meta] = resolve_cab_meta(n_data[:meta])
          n_data[:from_sandbox] = true
          key_to_delete.uniq.each do |item|
            n_data[:meta][:sr_lookup_fields].delete(item)
          end

          if n_data[:V1].present?
            n_data['V1'] = resolve_send_approval_mail_v1(n_data[:V1])
            n_data.delete(:V1)
          end
          n_data
        end

        def resolve_lookup_data_meta(item, n_data)
          api_name = item[:value]
          field_name = resolve_field_name(api_name)
          n_data[:meta] = resolve_approval_lookup_meta(n_data[:meta], field_name, api_name)
          item[:value] = field_name
        end

        def resolve_approval_lookup_meta(meta_hash, field_name, api_name)
          Rails.logger.info "[SANDBOX_LOGGER] [RESOLVE_LOOKUP] #{meta_hash} - #{field_name} - #{api_name}"
          return meta_hash if field_name == api_name

          meta_hash[:lookup_data][api_name.to_sym][:value] = field_name
          meta_hash[:lookup_data][field_name.to_sym] = meta_hash[:lookup_data][api_name.to_sym]
          meta_hash[:lookup_data].delete(api_name.to_sym)
          meta_hash
        end

        def resolve_sr_lookup_fields(sr_item_api_name, field_api_name, meta_hash, key_to_delete)
          sr_item_id = resolve(:CatalogItemConfiguration, sr_item_api_name)
          return [sr_item_id, field_api_name, meta_hash] if sr_item_id == sr_item_api_name # deleted SR item

          sr_item = Account.current.catalog_items.find_by(id: sr_item_id)
          field_id = resolve(:CatalogItemFormFieldConfiguration, field_api_name)
          field = (sr_item.flat_fields || {}).find { |item| item.id.eql?(field_id.to_s) }
          field_name = field&.name || field_id

          if field_name == field_api_name # deleted field
            meta_hash[:sr_lookup_fields][sr_item_id.to_s.to_sym] ||= {}
            meta_hash[:sr_lookup_fields][sr_item_id.to_s.to_sym][field_name.to_sym] = meta_hash[:sr_lookup_fields][sr_item_api_name.to_sym][field_api_name.to_sym]
            key_to_delete << sr_item_api_name.to_sym
          else
            meta_hash[:sr_lookup_fields][sr_item_api_name.to_sym][field_api_name.to_sym][:value] = field_name
            meta_hash[:sr_lookup_fields][sr_item_id.to_s.to_sym] ||= {}
            meta_hash[:sr_lookup_fields][sr_item_id.to_s.to_sym][field_name.to_sym] = meta_hash[:sr_lookup_fields][sr_item_api_name.to_sym][field_api_name.to_sym]
            key_to_delete << sr_item_api_name.to_sym
          end
          [sr_item_id, field_name, meta_hash]
        end

        def resolve_send_approval_mail_v1(n_data)
          resolve_lookup_data(n_data)
          n_data = resolve_send_approval_mail(n_data)
          resolve_sr_fields(n_data)
          resolve_node_value(n_data, :action)
          n_data[:readers].map(&:stringify_keys!) if n_data[:readers]
          n_data
        end

        def resolve_cab_meta(meta_hash)
          return meta_hash if meta_hash[:cab_data].nil?

          meta_hash[:cab_data] = resolve_value(meta_hash[:cab_data], :cab_group_id)
          meta_hash[:cab_data].map!(&:to_i)
          meta_hash
        end
      end
    end
  end
end
