class Admin::EmployeeOnboardingController < Admin::AdminController
  include Catalog::EmpOnboardingControllerMethods
  include GlobalOnlyModuleValidationConcern

  before_action { |c| c.requires_feature :employee_onboarding }
  before_action :load_categories, :load_items, only: [:fetch_catalog]

  def fetch_catalog
    # @Vig - should we modify the total_pages accessing
    render :json => { categories: @categories, category: @category, items: @item_details || [], total_pages: @items.try(:total_pages) }
  end
end
