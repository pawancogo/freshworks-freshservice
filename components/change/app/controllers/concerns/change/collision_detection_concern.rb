# frozen_string_literal: true
module Change
  module CollisionDetectionConcern
    extend ActiveSupport::Concern

    def d42_collision_detection(items_hash, ci_name_id_mapping) # items_hash => { business_services: [<ci_id>], devices: [<ci_id>] }, ci_name_id_mapping => { business_services: { <ci_id>: '<ci_name>', <ci_id>: '<ci_name>'}, devices: { <ci_id>: '<ci_name>'}}
      return {} if cis_empty?(items_hash)
      conflicts = current_account.itil_changes.active.where(d42_collision_detection_condition(items_hash))
      .joins(:device42_cmdb_requests).select(:item_id, :item_type, :display_id)

      conflicts.each_with_object({}) do |conflict, result_hash|
        item_type = Itam::Cmdb::Request::ITEM_TYPE_BY_ID[conflict.item_type]
        ci_name = ci_name_id_mapping.dig(item_type, conflict.item_id)
        result_hash[ci_name] ||= []
        result_hash[ci_name] << conflict.display_id
      end
    end

    private

    def d42_collision_detection_condition(items_hash)
      base_condition = ['( planned_end_date > ? ) and ( planned_start_date < ? ) and itil_changes.id != ?', @current_start_date, @current_end_date, @collision_delegator.change_id]
      ci_conditions = []
      ci_params = []
      items_hash.each do |item_type, item_ids|
        next if item_ids.blank?
        ci_conditions << '(item_type = ? AND item_id IN (?))'
        ci_params << Itam::Cmdb::Request::ITEM_TYPE[item_type.to_sym]
        ci_params << item_ids
      end
      base_condition[0] += " AND (#{ci_conditions.join(' OR ')})"
      base_condition.concat(ci_params)
      base_condition
    end

    def cis_empty?(items_hash)
      items_hash.empty? || items_hash.values.all?(&:blank?)
    end
  end
end
