# frozen_string_literal: true
require_relative '../../spec_helper'

describe Offboarding::ApprovalsController do
  before { setup }
  after { teardown }

  def setup
    super
    @account.reload
    enable_offboarding_feature_and_flags
    @account.employee_offboarding_form.clear_eof_groups
    @account.reload
    login_admin
  end

  def teardown
    disable_offboarding_feature_and_flags
  end

  describe '#approvals' do
    routes { Offboarding::Engine.routes }

    it 'should get approvals of offboarding form' do
      get :show, format: :json
      expect(response).to be_successful
      parsed_response = JSON.parse(response.body)
      parsed_response.should_not be_nil
    end

    it 'should update approvals of offboarding form' do
      field_id1 = '98b13183-1cc8-4d00-93bc-28eb77105374'
      field_id2 = 'a25034dd-8dbd-459b-ad85-b29f554d35e5'
      put :update, params: { "fields": { "reporting_manager": field_id1, "department": field_id2 },
          "auto_approve": { "reporting_manager": true, "department": true } }, format: :json
      expect(response).to be_successful
      parsed_response = JSON.parse(response.body)
      parsed_response.dig('approvals', 'fields', 'reporting_manager').should be_eql field_id1
      parsed_response.dig('approvals', 'fields', 'department').should be_eql field_id2
    end
  end

  def enable_offboarding_feature_and_flags
    @account.features.offboarding.create
    account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
  end

  def disable_offboarding_feature_and_flags
    @account.employee_offboarding_form.clear_eof_groups
    @account.features.offboarding.destroy
    @account.employee_offboarding_form.destroy!
  end

end
