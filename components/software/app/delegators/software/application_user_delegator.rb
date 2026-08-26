# frozen_string_literal: true

class Software::ApplicationUserDelegator < BaseDelegator

	attr_accessor :user_id, :contract_id

	validate :validate_users
	validate :validate_contracts

  def initialize(record, user_scoper, delegator_params = {})
		@current_account = Account.current
		@application_id = delegator_params[:application_id]
		@update = delegator_params[:update]
		@contract_feature_enabled = @current_account.features_included?(:contract)
		@contract_ids_found = @current_account.cmdb_contracts.where(display_id: delegator_params[:contract_ids], application_id: @application_id).pluck(:display_id) if @contract_feature_enabled
    @user_ids_found = delegator_params[:user_ids].present? ? user_scoper.where(id: delegator_params[:user_ids]).pluck(:id) : []
		@app_users_found = @update ? @current_account.cmdb_application_users.where(user_id: delegator_params[:user_ids], application_id: @application_id).pluck(:user_id) : []
		super(record)
	end

	def validate_users
			if @user_id.present? 
				if !@user_ids_found.include?(@user_id)
					errors.add(:user_id, :invalid_contact, id: @user_id)
				elsif (@update && !@app_users_found.include?(@user_id))
					errors.add(:user_id, :invalid_application_user, prime_user_id: @user_id, application_id: @application_id)
				end
			end
		end

		def validate_contracts
			if @contract_id.present?
				if !@contract_feature_enabled
					errors.add(:contract_id, :require_feature_for_attribute, attribute: 'license_id', feature: :contract )
				elsif !@contract_ids_found.include?(@contract_id)
					errors.add(:contract_id, :invalid_application_contract, prime_license_id: @contract_id, application_id: @application_id)
				end
			end
		end
end
