# frozen_string_literal: true

require 'spec_helper'

RSpec.describe UserDelegationController, type: :controller, v2_controller: true do
  include UsersHelper
  include ControllerTestHelper

  before do
    setup
    @account.make_current
    @agent.make_current
    @delegatee = add_test_agent(@account)
    set_request_auth_headers(@agent)
  end

  before_all do
    @account.features.delegate_approvals.create unless @account.features_included?(:delegate_approvals)
  end

  def delegation_params
    {
      delegatee_id: @delegatee.id,
      start_date: Date.tomorrow.to_s,
      end_date: (Date.tomorrow + 7.days).to_s,
      notes: 'Out of office'
    }
  end

  context 'POST #create' do
    before { @agent.delegation&.destroy }

    it 'creates delegation successfully' do
      post :create, params: construct_params(user_id: @agent.id, user_delegation: delegation_params)[:params]
      assert_response(201)
      expect(@agent.reload.delegation).to be_present
      expect(@agent.delegation.delegatee_id).to eq(@delegatee.id)
    end

    it 'returns 400 for invalid params' do
      post :create, params: construct_params(user_id: @agent.id, user_delegation: { delegatee_id: nil })[:params]
      assert_response(400)
    end

    it 'returns 404 when delegatee_id does not exist' do
      post :create, params: construct_params(user_id: @agent.id, user_delegation: delegation_params.merge(delegatee_id: 999999))[:params]
      assert_response(404)
      expect(parsed_response['errors'].first['field']).to eq('delegatee_id')
    end

    it 'returns 400 when delegation already exists' do
      @agent.create_delegation(delegation_params.merge(user_id: @agent.id))
      post :create, params: construct_params(user_id: @agent.id, user_delegation: delegation_params)[:params]
      assert_response(400)
      expect(parsed_response['errors'].first['field']).to eq('delegation')
    end

    it 'returns 400 when start_date is in the past' do
      params = delegation_params.merge(start_date: (Time.zone.now - 1.day).iso8601)
      post :create, params: construct_params(user_id: @agent.id, user_delegation: params)[:params]
      assert_response(400)
      expect(parsed_response['errors'].first['field']).to eq('start_date')
    end

    it 'returns 400 when delegating to self' do
      params = delegation_params.merge(delegatee_id: @agent.id)
      post :create, params: construct_params(user_id: @agent.id, user_delegation: params)[:params]
      assert_response(400)
      expect(parsed_response['errors'].first['field']).to eq('user_id')
    end

    it 'returns 400 when end_date is less than 15 minutes after start_date' do
      start_time = Time.zone.now + 1.day
      params = delegation_params.merge(start_date: start_time.iso8601, end_date: (start_time + 10.minutes).iso8601)
      post :create, params: construct_params(user_id: @agent.id, user_delegation: params)[:params]
      assert_response(400)
      expect(parsed_response['errors'].first['field']).to eq('end_date')
    end

    it 'succeeds when end_date is 15 minutes or more after start_date' do
      start_time = Time.zone.now + 1.day
      params = delegation_params.merge(start_date: start_time.iso8601, end_date: (start_time + 15.minutes).iso8601)
      post :create, params: construct_params(user_id: @agent.id, user_delegation: params)[:params]
      assert_response(201)
    end

    it 'sanitizes notes' do
      params = delegation_params.merge(notes: 'sanitized notes')
      post :create, params: construct_params(user_id: @agent.id, user_delegation: params)[:params]
      assert_response(201)
      expect(@agent.reload.delegation.notes).to eq('sanitized notes')
    end

    it 'allows creating delegation for another agent with assume identity privilege' do
      other_agent = add_test_agent(@account)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(User).to receive(:can_assume?).and_return(true)
      post :create, params: construct_params(user_id: other_agent.id, user_delegation: delegation_params)[:params]
      assert_response(201)
    end

    it 'allows creating delegation for customer with assume identity privilege' do
      customer = add_new_user(@account)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(User).to receive(:can_assume?).and_return(true)
      post :create, params: construct_params(user_id: customer.id, user_delegation: delegation_params)[:params]
      assert_response(201)
    end

    it 'returns 400 for different user without assume identity privilege' do
      other_user = add_test_agent(@account)
      allow_any_instance_of(UserDelegator).to receive(:can_assume_identity?).and_return(false)
      post :create, params: construct_params(user_id: other_user.id, user_delegation: delegation_params)[:params]
      assert_response(400)
      expect(parsed_response['errors'].first['field']).to eq('user_id')
    end
  end

  context 'GET #show' do
    it 'returns 200 when delegation exists' do
      @agent.delegation&.destroy
      @agent.create_delegation(delegation_params.merge(user_id: @agent.id))
      get :show, params: construct_params(user_id: @agent.id)[:params]
      assert_response(200)
      expect(parsed_response['delegation']).to be_present
    end

    it 'returns 404 when user_id does not exist' do
      get :show, params: construct_params(user_id: 999999)[:params]
      assert_response(404)
      expect(parsed_response['errors'].first['field']).to eq('user_id')
    end

    it 'returns 404 when delegation does not exist' do
      @agent.delegation&.destroy
      get :show, params: construct_params(user_id: @agent.id)[:params]
      assert_response(404)
      expect(parsed_response['errors'].first['field']).to eq('delegation')
    end
  end

  context 'PUT #update' do
    before do
      @agent.delegation&.destroy
      @existing_start = Time.zone.now + 1.day
      @agent.create_delegation(delegation_params.merge(
        user_id: @agent.id,
        start_date: @existing_start.iso8601,
        end_date: (@existing_start + 1.day).iso8601
      ))
    end

    it 'updates delegation successfully' do
      new_end_date = (Date.tomorrow + 14.days).to_s
      put :update, params: construct_params(user_id: @agent.id, user_delegation: { end_date: new_end_date })[:params]
      assert_response(200)
      expect(@agent.reload.delegation.end_date.to_date.to_s).to eq(new_end_date)
    end

    it 'returns 400 when end_date is less than 15 minutes after existing start_date' do
      new_end = @existing_start + 10.minutes
      put :update, params: construct_params(user_id: @agent.id, user_delegation: { end_date: new_end.iso8601 })[:params]
      assert_response(400)
      expect(parsed_response['errors'].first['field']).to eq('end_date')
    end

    it 'succeeds when end_date is 15 minutes or more after existing start_date' do
      new_end = @existing_start + 15.minutes
      put :update, params: construct_params(user_id: @agent.id, user_delegation: { end_date: new_end.iso8601 })[:params]
      assert_response(200)
    end
  end

  context 'DELETE #destroy' do
    it 'destroys delegation successfully' do
      @agent.create_delegation(delegation_params.merge(user_id: @agent.id))
      delete :destroy, params: construct_params(user_id: @agent.id)[:params]
      assert_response(204)
      expect(@agent.reload.delegation).to be_nil
    end

    it 'returns 404 when user does not exist' do
      delete :destroy, params: construct_params(user_id: 999999)[:params]
      assert_response(404)
      expect(parsed_response['errors'].first['field']).to eq('user_id')
    end

    it 'returns 404 when delegation does not exist' do
      @agent.delegation&.destroy
      delete :destroy, params: construct_params(user_id: @agent.id)[:params]
      assert_response(404)
      expect(parsed_response['errors'].first['field']).to eq('delegation')
    end
  end

  context 'UserDelegator#effective_start_date' do
    it 'returns delegation start_date when start_date param is nil' do
      existing_start = Time.zone.now + 1.day
      @agent.create_delegation(delegation_params.merge(user_id: @agent.id, start_date: existing_start))
      delegator = UserDelegator.new(user_id: @agent.id, start_date: nil, action: :update, current_user: @agent)
      delegator.valid?
      expect(delegator.send(:effective_start_date)).to be_within(1.second).of(existing_start)
    end

    it 'returns nil when start_date param is nil and no delegation exists' do
      @agent.delegation&.destroy
      delegator = UserDelegator.new(user_id: @agent.id, start_date: nil, action: :create, current_user: @agent)
      delegator.valid?
      expect(delegator.send(:effective_start_date)).to be_nil
    end
  end
end
