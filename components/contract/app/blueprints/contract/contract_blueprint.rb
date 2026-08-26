# frozen_string_literal: true

class Contract::ContractBlueprint < ApplicationBlueprint
  view :central_heavy_fields do
    fields :description, :description_html
    fields :group_id, :auto_renew
    field :application_id, name: :software_id
    field :d42_application_id
    field :billing_cycle do |contract|
      contract.billing_cycle if contract.software_contract?
    end
    field :is_renewed do |contract|
      contract.current_renewal&.renewal? && contract.current_renewal&.approved?
    end
  end

  # To be used for pushing central specific payload
  view :central_heavy_fields do
    fields :name, :description, :attached_cis, :current_status,
           :status, :renewal_status, :renewal_status_name, :requester_id, :human_display_id
  end

  view :central_skeleton do
    fields :workspace_id, :product_name
  end

  view :associated_skeleton do
    field :contract_id, name: :contract_number
    field :name, name: :subject
    fields :display_id, :license_count, :vendor_id, :d42_vendor_id,
           :contract_type, :notify_expiry, :expiry_notified, :notify_before, :to_emails
    field :contract_type_hash, name: :contract_type
    field :license_type_hash, name: :license_type
  end

  view :central_associations do
    association :vendor, blueprint: Cmdb::VendorBlueprint, view: :associated_skeleton, if: -> (_field_name, _contract, _options) { !Account.current.itam_powered_from_device42? }
    association :group, blueprint: GroupBlueprint, view: :associated_skeleton
    association :cmdb_application, blueprint: Software::ApplicationBlueprint, view: :associated_skeleton, if: -> (_field_name, _contract, _options) { !Account.current.itam_powered_from_device42? }
    association :current_data_users, blueprint: UserBlueprint,
                        view: :associated_skeleton,
                        name: :users
  end

  view :public_api_show do
    include_view :public_api_index
  end

  view :public_api_index do
    field :display_id, name: :id
    fields :name, :description, :auto_renew, :notify_expiry, :notify_before, :approver_id, :start_date, :end_date
    field :vendor_id do |obj|
      if Account.current.itam_powered_from_device42?
        obj.d42_vendor_id
      else
        obj.vendor_id
      end
    end
    field :workspace_id, if: -> (_field_name, _contract, _options) { Workspace.multi_workspace_mode? }
    field :cost do |contract|
      contract.cost.to_f
    end
    field :status do |contract|
      Contract::ContractConstants::STATUS_VALUES[contract.status].parameterize.underscore
    end
    field :contract_id, name: :contract_number
    field :contract_type, name: :contract_type_id
    field :group_id, name: :visible_to_id
    field :to_emails, name: :notify_to
    field :custom_field, name: :custom_fields
    field :application_id, name: :software_id, if: ->(_field_name, contract, _options) { contract.contract_type == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software] }
    field :license_type, if: ->(_field_name, contract, _options) { contract.contract_type == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software] }  do |contract|
      Contract::ContractConstants::LICENSE_TYPE_VALUES[contract.license_type].parameterize.underscore
    end
    field :billing_cycle, if: ->(_field_name, contract, _options) { contract.contract_type == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software] } do |contract|
      Contract::ContractConstants::BILLING_CYCLE_ID_TO_VALUE[contract.billing_cycle].to_s
    end
    field :license_key, if: ->(_field_name, contract, _options) { contract.contract_type == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software] }
    field :item_cost_details, if: ->(_field_name, contract, _options) { contract.contract_type == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software] } do |contract|
      contract.current_data.renewal_items_hash_v2
    end
    field :future_contract_id do |contract|
      current_renewal = contract.current_renewal
      current_renewal.id if current_renewal&.approved?
    end
    field :has_associated_assets do |contract|
      (contract.contract_items.size > 0) ? true : false
    end
    field :has_attachments do |contract|
      (contract.attachments.size > 0) ? true : false
    end
    fields :expiry_notified, :requester_id, :delegatee_id
    fields :created_at, :updated_at
    field :type_name, name: :contract_type_name, if: ->(_field_name, _contract, _options) { Current.private_api? }
    field :workspace_name, name: :workspace_name, if: ->(_field_name, _contract, _options) { Current.private_api? && Workspace.multi_workspace_mode? }
  end

  view :private_api_search do
    field :id
    field :name
  end
end
