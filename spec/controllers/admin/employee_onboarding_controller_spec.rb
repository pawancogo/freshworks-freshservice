# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('spec/support/employee_onboarding_helper.rb')

RSpec.describe Admin::EmployeeOnboardingController do
  include OnboardingHelper
  include Itil::RequesterGroupHelper
  include Catalog::ItemHelper
  include GroupHelper
  include FormService::EmpOnboardingConstants
  include Catalog::FormservMethods
  include FormService::EmpOnboardingControllerMethods
  include Catalog::EmpOnboardingControllerMethods
  setup :activate_authlogic

  before_all do
    @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
    @requester_group = add_requester_group(@account)
    @category = create_service_category
    @category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
    @category.save!
    @agent_group = create_group(@account, {name:  Faker::Name.name})
    @agent = add_agent_to_account(@account, { first_name: 'testing', last_name: 'lname', email: Faker::Internet.email,
                                              active: 1, user_roles_attributes: [{role_id: @account.roles.find_by(name: 'Contract Manager').id , scope: 0, group_id: nil}], group_id: @agent_group.id})
  end

  before(:each) { login_admin }

  context 'fetch_catalog' do
    it 'should fetch service catalog' do
      allow_any_instance_of(Admin::EmployeeOnboardingController).to receive(:items_hash).and_return([])
      get :fetch_catalog, params: { category_id: @category.id }
      expect(response).to be_successful
    end

    it 'should fetch service catalog by default' do
      allow_any_instance_of(Admin::EmployeeOnboardingController).to receive(:items_hash).and_return([])
      get :fetch_catalog, params: { category_id: @category.id }
      expect(response).to be_successful
    end

    it 'should fetch service catalog with search term' do
      allow_any_instance_of(Admin::EmployeeOnboardingController).to receive(:items_hash).and_return([])
      get :fetch_catalog, params: { search_term: 'adobe', category_id: @category.id }
      expect(response).to be_successful
    end
  end
end
