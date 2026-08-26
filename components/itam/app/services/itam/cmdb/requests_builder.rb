# frozen_string_literal: true
module Itam
  module Cmdb
    class RequestsBuilder
      def initialize(req_attr, model_requests)
        @req_attr = req_attr.is_a?(Hash) ? req_attr.with_indifferent_access : req_attr
        @existing_requests = model_requests
        @added_by = req_attr[:added_by] || Itam::Cmdb::Request::ADDED_BY[:user]
      end

      def collect_new_requests
        new_device42_cmdb_requests = []
        Itam::Constants::QUERY_FIELD_NAME_VS_CI_TYPE_MAPPING.each do |key, type_sym|
          next if @req_attr[key.to_sym].blank?
          ids = @req_attr[key.to_sym].is_a?(Array) ? @req_attr[key.to_sym] : @req_attr[key.to_sym].to_s.split(',').map(&:to_i).reject(&:blank?)
          ids.each do |item_id|
            request_attrs = {
              item_id: item_id,
              item_type: Itam::Cmdb::Request::ITEM_TYPE[type_sym]
            }
            request_attrs[:added_by] = @added_by if @added_by.present?
            new_device42_cmdb_requests << request_attrs
          end
        end
        new_device42_cmdb_requests
      end

      def remove_duplicates(new_device42_cmdb_requests)
        existing_pairs = @existing_requests.map { |req| [req.item_id, req.item_type] }
        new_device42_cmdb_requests.reject! { |req| existing_pairs.include?([req[:item_id], req[:item_type]]) }
        new_device42_cmdb_requests
      end
    end
  end
end
