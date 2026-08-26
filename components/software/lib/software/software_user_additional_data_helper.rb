# frozen_string_literal: true
module Software
  module SoftwareUserAdditionalDataHelper
    def additional_usage_columns_data
      additional_usage_columns = Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMN_DATATYPE_MAPPING[application.lookup_name]
      {}.tap do |hs|
        additional_usage_columns.each do |key, value|
          next unless processed_usage_data_without_metric.key?(key)
          hs[value] = value[0..-3].eql?("df_string_") ? processed_usage_data_without_metric[key].first : processed_usage_data_without_metric[key]
        end
      end
    end

    def processed_usage_data_without_metric
      @processed_usage_data_without_metric ||= {}.tap do |hs|
        return {} if data.blank?
        data['usage'].each do |column|
          key = column['key'].gsub(' ', '_').downcase
          hs[key] = column['value']
        end
      end
    end
  end
end
