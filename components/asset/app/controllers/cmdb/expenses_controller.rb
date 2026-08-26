class Cmdb::ExpensesController < ApplicationController

	include CurrencyMethods

	include FormatDates
	before_action { |c| c.requires_feature :cmdb }
	before_action :load_item
	before_action :load_expense, only: [:edit, :update, :destroy]
	before_action { |c| c.requires_feature :finance }
  before_action :select_currency, :validate_user, only: [:new, :create, :edit, :destroy, :update]
	before_action :parse_expense_date, only: [:update, :create]

	def new
		@expense = @config_item.cmdb_expenses.new
		render :partial => "new"
	end

	def create
		@expense = @config_item.cmdb_expenses.new(params[:cmdb_config_item_expense])
		@expense.save
		load_expenses
		render :partial => "update_expense",locals: { action: "new" }
	end

	def edit
		render :partial => "edit"
	end

	def update
		if @expense.update(params[:cmdb_config_item_expense])
			load_expenses
		end
		render :partial => "update_expense",locals: { action: "edit" }
	end

	def destroy
		@expense.destroy unless @expense.is_purchase_cost?
		load_expenses
		render :partial => "update_expense"
	end

	private

	def load_expenses
		@expenses = @config_item.cmdb_expenses
	end

	def load_item
		@config_item = current_account.config_items.find_by(display_id: params[:item_id])
		(@config_item && current_user.has_asset_permission?(@config_item)) ? @config_item : raise(ActiveRecord::RecordNotFound)
	end

	def load_expense
		@expense = @config_item.cmdb_expenses.find_by(id: params[:id])
	end

	def parse_expense_date
		exp_date = params["cmdb_config_item_expense"]["expense_date"]
		params["cmdb_config_item_expense"]["expense_date"] = default_date_format(exp_date) if exp_date
	end

	def allowed_permit_action?
		[:create, :update].include?(action_name.to_sym)
	end

	def validate_user
    access_denied unless @current_user.privilege?(:manage_cost, @config_item, options: {workspace_id: @config_item.workspace_id})
	end

	def permit_cname
		:cmdb_config_item_expense
	end

	def accessible_permit_keys
		[:description, :cost, :expense_type, :expense_date]
	end
end
