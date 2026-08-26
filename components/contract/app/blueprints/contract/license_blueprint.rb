# frozen_string_literal: true
class Contract::LicenseBlueprint < ApplicationBlueprint

	view :associated_skeleton do 
		fields :name, :contract_id, :license_type, :vendor_id, :contract_type, :notify_expiry, :expiry_notified, :notify_before
		field :application_id, name: :app_id
		field :status_id do |license|
			license.status
		end
		field :license_count do |license|
			license.license_count
		end
		field :expiry_date do |license|
			license.end_date
		end
		exclude :id
	end

	view :central_heavy_fields do 
		fields :to_emails, :description, :description_html
	end
	
	view :public_api_licenses do 
		fields :id, :contract_id
		field :created_at, name: :created_time
		field :updated_at, name: :updated_time
	end

	view :private_api_licenses do 
		field :display_id, name: :id
		field :available_license_count do |license|
			license.get_available_license_count
		end
		include_view :associated_skeleton
		include_view :central_heavy_fields
	end

	view :contracts do
		field :display_id, name: :id
		field :contract_id
		field :contract_type do |license|
			license.type.is_default? ? I18n.t(Contract::ContractConstants::TYPE_KEYS_BY_KEY[license.contract_type]) : license.type.name
		end
		field :name, name: :contract_name
		field :status, name: :contract_status do |license|
			I18n.t(Contract::ContractConstants::STATUS_KEYS_BY_KEY[license.status])
		end
	end

end
