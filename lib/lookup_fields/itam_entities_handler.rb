# frozen_string_literal: true
module LookupFields
  module ItamEntitiesHandler
    class << self
      include LookupFields::Constants
      include LookupFields::ActsAs::Datasource

      # @Override
      def lookup_choices_for(search_string, conditions, datasource_token, _include_workspace = false)
        []
      end

      def datasource_conditions
        sources = fetch_datasources('itam_data_sources')
        Hash[sources.map { |ds| [ds[0], { label: ds[3].constantize.translated_key(ds[1].to_s), filters: LookupFields::ViewHandler.send(:filter_conditions, ds[3].constantize, ds[1]) }] }]
      end

      def supported_view_filters(persona, _module_name = nil)
        sources = fetch_datasources('itam_data_sources')
        Hash[sources.map { |i| [i[1], i[2]] }][persona]
      end

      def translated_key(key)
        i18n_key = case key.to_sym
                   when :itam_assets, :itam_devices, :itam_resources, :itam_business_services
                     "#{I18N_PREFIX_DS}#{key}"
                   when :department
                     Account.current.msp_enabled? ? "#{I18N_PREFIX_COND}#{key}_msp" : "#{I18N_PREFIX_COND}#{key}"
                   else
                     "#{I18N_PREFIX_COND}#{key}" end
        I18n.t(i18n_key)
      end

      # @Override
      def validate_lookup_value(id, conditions, data_source_token, column = nil, options = {})
        return false if id.blank?
        key = LookupFields::Constants::ITAM_LOOKUP_DATA_SOURCE_TO_CI_CATEGORY[data_source_token.to_s]
        records = Itam::Cache::ConfigItem.fetch_data_from_cache('itam_ci_list')[key] || []
        conditions ||= []
        ids = id.to_s.split(',').map(&:strip)
        ids.all? do |single_id|
          records.any? do |ci_item|
            ci_item_id(ci_item.with_indifferent_access, key) == single_id &&
              conditions.all? { |cond| matches_condition?(ci_item.with_indifferent_access, cond) }
          end
        end
      end

      # @Override
      def lookup_value(id, data_source_token)
        return if id.blank?
        key = LookupFields::Constants::ITAM_LOOKUP_DATA_SOURCE_TO_CI_CATEGORY[data_source_token.to_s]
        records = Itam::Cache::ConfigItem.fetch_data_from_cache('itam_ci_list')[key] || []
        id.is_a?(Array) ? lookup_multiple(id, records, key) : lookup_single(id, records, key)
      end

      alias :lookup_datasource_objects :lookup_value

      private

      def lookup_multiple(id, records, key)
        ids = id.reject { |v| v.to_s == '-1' }
        return ids.filter_map do |single_id|
          record = find_record(records, key, single_id)
          record && [ci_item_id(record.with_indifferent_access, key).to_i, record['name']]
        end
      end

      def lookup_single(id, records, key)
        record = find_record(records, key, id)
        record ? record['name'] : nil
      end

      def find_record(records, key, id)
        records.find { |ci_item| ci_item_id(ci_item, key) == id.to_s }
      end

      def ci_item_id(ci_item, key)
        case key
        when :assets
          ci_item['asset_id'].to_s
        when :business_services
          ci_item['businessapp_id'].to_s
        when :devices
          ci_item['device_id'].to_s
        when :resources
          ci_item['id'].to_s
        else
          nil
        end
      end

      def matches_condition?(record, condition)
        key = condition['name']
        value = condition['value']
        record[key].to_s == value.to_s
      end
    end
  end
end
