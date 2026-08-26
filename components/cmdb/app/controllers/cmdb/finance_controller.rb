class Cmdb::FinanceController < Admin::AdminController
  include GlobalOnlyModuleValidationConcern

  before_action :load_default, only: [:index]
  before_action { |c| c.requires_feature :finance }

  private

  def allowed_to_access?
    return super
  end

  def load_default
    @depreciations = current_account.cmdb_depreciations.all
    @depreciation = current_account.cmdb_depreciations.new
    @module = params[:module] || 'depreciation'
  end
end
