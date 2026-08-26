# frozen_string_literal: true
class Contract::ContractRenewalBlueprint < ApplicationBlueprint
  view :skeleton do
    fields :approver_id, :requester_id, :delegatee_id
    field :status_hash, name: :status
    field :name, name: :subject
    fields :contract_id, :contract_number, :display_id, :license_count, :vendor_id, :start_date, :end_date, :history_type
    field :contract_type_hash, name: :contract_type
    field :license_type_hash, name: :license_type
    field :end_date, name: :expiry_date
    field :application_id, name: :app_id
    field :total_cost do |renewal|
      renewal.cost.to_f.round(2)
    end
    field :approval_processed_at, name: :approved_date
    field :workspace_id do |renewal|
      renewal.contract&.workspace_id
    end
  end

  view :central_heavy_fields do
    fields :license_key, :comments
    field :custom_field_hash_v2, name: :custom_fields
  end

  view :central_associations do
    association :contract, blueprint: Contract::ContractBlueprint, view: :associated_skeleton
    association :requester, blueprint: UserBlueprint, view: :associated_skeleton
    association :approver, blueprint: UserBlueprint, view: :associated_skeleton
    association :delegatee, blueprint: UserBlueprint, view: :associated_skeleton
  end

  view :public_api_list_renewals do
    field :renewal_type_name, name:  :type
    field :status_name, name: :status
    field :history_type do |renewal|
      Contract::ContractConstants::PAST_HISTORY_TYPE_MAPPING.fetch(Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN.key(renewal.history_type), Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN.key(renewal.history_type)).to_s
    end
    fields :approver_id, :start_date, :end_date, :id
    field :cost do |renewal|
      renewal[:cost].to_f
    end
    field :custom_field, name: :custom_fields
    field :billing_cycle, if: ->(_field_name, _renewal, options) { options[:software_contract] } do |_renewal, args|
      args[:billing_cycle]
    end
    field :item_cost_details, if: ->(_field_name, _renewal, options) { options[:software_contract] } do |renewal|
      renewal.renewal_items_hash_v2
    end
  end
end
