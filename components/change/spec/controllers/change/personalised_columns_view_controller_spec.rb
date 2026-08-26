# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Change::PersonalisedColumnsViewsController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }

  include Itil::AdminHelper
  include Itil::PersonalisedViewHelper
  include WorkloadHelper
  include WorkspaceHelper

  before(:each) do
    setup
  end

  def setup
    super
    @account.features.default_category.create unless @account.features_included?(:default_category)
  end

  describe 'Change personalised columns cases' do
    it_behaves_like 'personalised_columns', module_name: :change, type: 'CHANGE'
  end

  describe 'Change personalised columns cases filter v2' do
    it_behaves_like 'personalised_columns_v2', module_name: :change, type: 'CHANGE'
  end

  it 'should render response when ember is not enabled' do
    stub_private_api
    get :show, params: controller_params({ type: 'CHANGE' })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
  end

  private

  def cname
    'change'
  end

  def get_params
    { columns: { requester: 1 , ticket_subject: 2 , display_id: 2, department_name: 3, status: 4, category: 5, sub_category: 6, item_category: 7 }}
  end

  def get_params_v2
    { columns: { requester: 1 , ticket_subject: 2 , display_id: 2, requester_vip: 3, requester_location: 4, maintenance_window: 5, updated_at_date: 6 }}
  end

  def more_valid_columns
    db1, db2, db3, db4 = (1..4).each_with_object([]) { |_n, array| array << create_custom_field('change', { field_type: 'custom_dropdown' }) }
    {
      priority: 8, assigned_to: 9, created_at_date: 10, change_type: 11, risk: 12, impact: 13, planned_start_date: 14, planned_end_date: 15,
      status_approval: 16, "#{db1.label}_#{@account.id}": 17, "#{db2.label}_#{@account.id}": 18,
      "#{db3.label}_#{@account.id}": 19, "#{db4.label}_#{@account.id}": 20
    }
  end

  def additional_columns_for_filters_v2
    %w(updated_at_date requester_location requester_vip)
  end

  def enable_ember_and_custom_field_translations
    @account.features.custom_translations.create
    set_authorization_nil
  end

  def disable_ember_and_custom_field_translations
    @account.features.custom_translations.destroy
  end
end
