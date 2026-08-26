# frozen_string_literal: true

require 'spec_helper'

# Split from employee_onboarding_controller_spec.rb to keep the large file under CI time thresholds.
describe Support::EmployeeOnboardingController, '#fetch_catalog_item_fields', type: :controller do
  include Catalog::ItemHelper
  include Itil::RequesterGroupHelper
  include GroupHelper
  include EmployeeOnboardingHelper

  setup :activate_authlogic

  before_all do
    @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
    Workspace.primary_workspace.make_current
    @requester_group = add_requester_group(@account)
    requester_group_mappings = @requester_group.requester_group_mappings
    @user = User.find(requester_group_mappings.first.requester_id)

    @account.onboarding_kits.destroy_all
    if @account.employee_onboarding_form.nil?
      build_onboarding_form_v2
    else
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_onboarding_lookup_field
    end

    create_onboarding_kit_fields(@account)
    create_onboarding_kits(@account)
    @account.employee_onboarding_form.update_active(true)
  end

  before(:each) do
    log_in(@user)
    @account.clear_onboarding_groups_from_cache
    update_form_group(@account, [@requester_group.id])
    @account.employee_onboarding_form.clear_eob_groups
    @account.reload
    @account.make_current
    @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
    @account.employee_onboarding_form.update_active(true)
  end

  before do
    @category = create_service_category
    @service_item = create_service_item(@category.id, { name: 'Email Access' })
  end

  after do
    @category.destroy
    @service_item.destroy
  end

  it 'renders json with fields from filtered_item_fields (support_portal: true)' do
    get :fetch_catalog_item_fields, params: { item_id: @service_item.id }, format: :json
    expect(response).to have_http_status(:ok)
    body = JSON.parse(response.body)
    expect(body).to have_key('fields')
    expect(body['fields']).to be_an(Array)
  end
end
