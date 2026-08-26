class Cmdb::Finance::DepreciationsController < Cmdb::FinanceController

	before_action :load_depreciation, only: [:update, :edit, :destroy]

	def create
		depreciation = scoper.new(params[:cmdb_finance_depreciation])
		depreciation.save
		render(:partial => "create", :locals => {:depreciation => depreciation})
	end

	def update
		# Disable in UI the depreciation_type
		params[:cmdb_finance_depreciation].delete(:depreciation_type)
		@depreciation.update(params[:cmdb_finance_depreciation])
		render :partial => "update"
	end

	def edit
		render :partial => "edit_depreciation"
	end

	def destroy
		@depreciation.destroy
		render :partial => "destroy"
	end

	private

	def scoper
		current_account.cmdb_depreciations
	end

	def load_depreciation
		@depreciation = scoper.find_by(id: params[:id])
	end

	def allowed_permit_action?
		[:create, :update].include?(action_name.to_sym)
	end

	def permit_cname
		:cmdb_finance_depreciation
	end

	def accessible_permit_keys
		[:name, :description, :depreciation_type, :years]
	end
end
