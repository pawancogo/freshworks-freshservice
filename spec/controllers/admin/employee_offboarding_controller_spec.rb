# frozen_string_literal: true
require 'spec_helper'
require_relative Rails.root.join('components/offboarding/spec/offboarding_helper.rb')

RSpec.describe Admin::EmployeeOffboardingController do
  include OffboardingHelper
  include Itil::RequesterGroupHelper
  include GroupHelper
  setup :activate_authlogic

  before(:each) do
    login_admin
  end
  before_all do
    enable_offboarding_feature_and_flags
    @requester_group = add_requester_group(@account)
    @agent_group = create_group(@account, {name:  Faker::Name.name})
    @agent = add_agent_to_account(@account, { first_name: 'testing', last_name: 'lname', email: Faker::Internet.email,
                                              active: 1, user_roles_attributes: [{role_id: @account.roles.find_by(name: 'Contract Manager').id , scope: 0, group_id: nil}], group_id: @agent_group.id})
  end

  before(:each) do
    log_in(@agent)
    @account.clear_offboarding_groups_from_cache
  end

  context 'success' do
    it 'should go to the index page' do
      get 'index'
      response.should render_template 'admin/employee_offboarding/index'
    end

    it 'should go to the generic_form_builder page' do
      get 'generic_form_builder'
      response.should render_template 'admin/employee_offboarding/_generic_form_builder'
    end

    it 'should throw access denied' do
      disable_offboarding_feature_and_flags
      get 'index'
      response.body =~ %r{#{@account.full_domain}\/support\/login}
      response.should be_redirect
    end
  end
end
