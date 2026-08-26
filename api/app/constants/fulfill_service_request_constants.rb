# frozen_string_literal: true
module FulfillServiceRequestConstants
	BASE_FIELDS = %w(requested_item_id update).freeze
	CI_FIELDS = [:asset_ids, quantity:{}]
	SOFTWARE_FIELDS = %w(application_id license_id).freeze
	REQUESTED_ITEM_FIELDS = %w(stage).freeze
	UNPERMITTED_STAGES_FOR_CREATE = [Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled]]
	ASSET_FIELDS = %w(user_id department_id assigned_on_date assigned_on_time asset_state).freeze
  PUT_BACK_PRESET_VALUES = { user_id: '', department_id: '', assigned_on: '', asset_state: Cmdb::CmdbHelper::IN_STOCK}
end