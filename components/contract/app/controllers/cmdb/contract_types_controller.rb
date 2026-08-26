# frozen_string_literal: true
class Cmdb::ContractTypesController < Admin::AdminController
	include GlobalOnlyModuleValidationConcern
	before_action { |c| c.requires_feature :contract }

	before_action :data_scoper, only: [:index, :destroy]

	def destroy
		@contract_type = @contract_types.select {|type| type.contract_type_id == params[:id].to_i }.first || raise(ActiveRecord::RecordNotFound)
		if @contract_type.destroy
			flash[:notice] = t("cmdb.contract_type.delete_notification", :contract_type => @contract_type.name)
		else
			flash[:info] = @contract_type.errors.full_messages.to_sentence
		end
		redirect_to cmdb_contract_types_path
	end

	def check_name_availability
		type_name = params[:name].strip.downcase
		type_id = params[:type_id].to_i
		result = true
		current_account.cmdb_contract_types_from_cache.each do |t|
			result = (t.contract_type_id == type_id) and break if t.name.downcase == type_name
		end
		render :json => { :available => result }.to_json
	end
  
	private

	def data_scoper
		@contract_types = current_account.cmdb_contract_types
	end
end
