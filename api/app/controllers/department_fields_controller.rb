# frozen_string_literal: true
class DepartmentFieldsController < ApiApplicationController
  include DefaultLocaleConcern
  def index
    super
    view = private_api? ? :private_api : :public_api
    @items = WorkspaceStrategies::Helpers::DepartmentField.fetch(:filter_keys, @items)
    @json_response = Itil::DepartmentFieldBlueprint.render(@items, view: view, root: :department_fields)
    render "/json_response"
  end

  private
  def scoper
    current_account.department_form_from_cache.active_fields
  end
  
end