# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ApprovalDelegationController, type: :controller, v2_controller: true do
  include ControllerTestHelper

  before { setup }

  describe 'GET #show' do
    it 'should return 200 when user has a delegation' do
      user = @account.users.first
      delegatee = add_test_agent(@account)

      allow(controller).to receive(:current_user).and_return(user)
      allow(user).to receive(:delegation).and_return(FactoryBot.create(:delegations, user_id: user.id, delegatee_id: delegatee.id))
      allow(DelegateApprovalBlueprint).to receive(:render).and_return({})

      get :show, format: 'json'

      expect(response).to have_http_status(:ok)
    end

    it 'should return 200 with null delegation when user has no delegation' do
      user = @account.users.first
      allow(controller).to receive(:current_user).and_return(user)

      get :show, format: 'json'

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq({'delegation' => nil})
    end
  end

  describe 'POST #create' do
    let(:delegation_params) do
      {
        delegatee_id: add_test_agent(@account).id,
        start_date: Time.zone.now + 1.hour,
        end_date: Time.zone.now + 1.day,
        notes: 'Test delegation notes'
      }
    end

    it 'should return 201 when delegation is created successfully' do
      user = @account.users.first
      allow(controller).to receive(:current_user).and_return(user)
      allow_any_instance_of(ApprovalDelegateDelegator).to receive(:valid?).and_return(true)
      allow_any_instance_of(ApprovalDelegateDelegator).to receive(:as_hash).and_return(delegation_params)
      allow(DelegateApprovalBlueprint).to receive(:render).and_return({})

      post :create, format: 'json', params: { approval_delegation: delegation_params }

      expect(response).to have_http_status(:created)
    end

    context 'when delegation already exists' do
      it 'should return 409 conflict' do
        user = @account.users.first
        delegatee = add_test_agent(@account)
        existing_delegation = FactoryBot.create(:delegations, user_id: user.id, delegatee_id: delegatee.id)

        allow(controller).to receive(:current_user).and_return(user)
        allow(user).to receive(:delegation).and_return(existing_delegation)

        post :create, format: 'json', params: { approval_delegation: delegation_params }

        expect(response).to have_http_status(:conflict)
        expect(JSON.parse(response.body)['message']).to eq(I18n.t('errors.messages.duplicate_value'))
      end
    end

    it 'should return 422 when validation fails' do
      user = @account.users.first
      allow(controller).to receive(:current_user).and_return(user)

      # Create errors object with meaningful errors
      errors = ActiveModel::Errors.new(Object.new)
      errors.add(:delegatee_id, :blank)

      # Mock the delegator with proper behavior
      allow_any_instance_of(ApprovalDelegateDelegator).to receive(:valid?).and_return(false)
      allow_any_instance_of(ApprovalDelegateDelegator).to receive(:errors).and_return(errors)
      allow_any_instance_of(ApprovalDelegateDelegator).to receive(:error_options).and_return({})

      post :create, params: { approval_delegation: { delegatee_id: nil } }, format: :json

      expect(response).to have_http_status(422)
    end
  end

  describe 'PUT #update' do
    let(:delegation_params) do
      {
        start_date: Time.zone.now + 1.hour,
        end_date: Time.zone.now + 1.day,
        notes: 'Updated delegation notes'
      }
    end

    it 'should return 200 when delegation is updated successfully' do
      user = @account.users.first
      delegatee = add_test_agent(@account)
      delegation = FactoryBot.create(:delegations, user_id: user.id, delegatee_id: delegatee.id)

      allow(controller).to receive(:current_user).and_return(user)
      # Mock the user's delegation relationship
      allow(user).to receive(:delegation).and_return(delegation)
      allow_any_instance_of(ApprovalDelegateDelegator).to receive(:valid?).and_return(true)
      allow_any_instance_of(ApprovalDelegateDelegator).to receive(:as_hash).and_return(delegation_params)
      allow(DelegateApprovalBlueprint).to receive(:render).and_return({})

      put :update, format: 'json', params: { approval_delegation: delegation_params }

      expect(response).to have_http_status(:ok)
    end

    it 'should return 422 when validation fails' do
      user = @account.users.first
      delegatee = add_test_agent(@account)
      delegation = FactoryBot.create(:delegations, user_id: user.id, delegatee_id: delegatee.id)

      allow(controller).to receive(:current_user).and_return(user)
      # Mock delegation to pass the set_delegation check
      allow(user).to receive(:delegation).and_return(delegation)

      # Create errors object with meaningful errors
      errors = ActiveModel::Errors.new(Object.new)
      errors.add(:delegatee_id, :blank)

      # Mock the delegator with proper behavior
      allow_any_instance_of(ApprovalDelegateDelegator).to receive(:valid?).and_return(false)
      allow_any_instance_of(ApprovalDelegateDelegator).to receive(:errors).and_return(errors)
      allow_any_instance_of(ApprovalDelegateDelegator).to receive(:error_options).and_return({})

      put :update, params: { approval_delegation: { delegatee_id: nil } }, format: :json

      expect(response).to have_http_status(422)
    end

    it 'should return 422 when update fails' do
      user = @account.users.first
      delegatee = add_test_agent(@account)
      delegation = FactoryBot.create(:delegations, user_id: user.id, delegatee_id: delegatee.id)

      # Create a proper ActiveModel::Errors object
      error_object = Object.new
      errors = ActiveModel::Errors.new(error_object)
      errors.add(:base, :update_failed)

      allow(controller).to receive(:current_user).and_return(user)
      # Mock the user's delegation relationship
      allow(user).to receive(:delegation).and_return(delegation)
      # Mock update to return false (failure)
      allow(delegation).to receive(:update).and_return(false)
      allow(delegation).to receive(:errors).and_return(errors)
      allow_any_instance_of(ApprovalDelegateDelegator).to receive(:valid?).and_return(true)
      allow_any_instance_of(ApprovalDelegateDelegator).to receive(:as_hash).and_return(delegation_params)

      put :update, format: 'json', params: { approval_delegation: delegation_params }

      expect(response).to have_http_status(:unprocessable_entity)
    end

    context 'when delegation does not exist' do
      it 'should return 404 not found' do
        user = @account.users.first
        allow_any_instance_of(ApprovalDelegateDelegator).to receive(:valid?).and_return(true)
        allow_any_instance_of(ApprovalDelegateDelegator).to receive(:as_hash).and_return(delegation_params)
        allow(controller).to receive(:current_user).and_return(user)
        allow(user).to receive(:delegation).and_return(nil)

        put :update, format: 'json', params: { approval_delegation: delegation_params }

        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)['message']).to eq(I18n.t('errors.messages.item_not_found'))
      end
    end
  end

  describe 'DELETE #destroy' do
    it 'should return 204 when delegation is destroyed successfully' do
      user = @account.users.first
      delegatee = add_test_agent(@account)
      delegation = FactoryBot.create(:delegations, user_id: user.id, delegatee_id: delegatee.id)

      allow(controller).to receive(:current_user).and_return(user)
      # Mock the user's delegation relationship
      allow(user).to receive(:delegation).and_return(delegation)
      # Mock destroy to return true (success)
      allow(delegation).to receive(:destroy).and_return(true)

      delete :destroy, format: 'json'

      expect(response).to have_http_status(:no_content)
    end

    it 'should return 422 when destroy fails' do
      user = @account.users.first
      delegatee = add_test_agent(@account)
      delegation = FactoryBot.create(:delegations, user_id: user.id, delegatee_id: delegatee.id)

      # Create a proper ActiveModel::Errors object
      error_object = Object.new
      errors = ActiveModel::Errors.new(error_object)
      errors.add(:base, :destroy_failed)

      allow(controller).to receive(:current_user).and_return(user)
      # Mock the user's delegation relationship
      allow(user).to receive(:delegation).and_return(delegation)
      # Mock destroy to return false (failure)
      allow(delegation).to receive(:destroy).and_return(false)
      allow(delegation).to receive(:errors).and_return(errors)

      delete :destroy, format: 'json'

      expect(response).to have_http_status(:unprocessable_entity)
    end

    context 'when delegation does not exist' do
      it 'should return 404 not found' do
        user = @account.users.first
        allow(controller).to receive(:current_user).and_return(user)
        allow(user).to receive(:delegation).and_return(nil)

        delete :destroy, format: 'json'

        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)['message']).to eq(I18n.t('errors.messages.item_not_found'))
      end
    end
  end

  describe 'Private methods' do
    describe '#set_delegation' do
      it 'handles actions as expected for create/update/destroy/show' do
        # This test specifically ensures the case action_name statement has full coverage
        controller = described_class.new
        user = @account.users.first
        delegatee = add_test_agent(@account)
        delegation = FactoryBot.create(:delegations, user_id: user.id, delegatee_id: delegatee.id)

        allow(controller).to receive(:current_user).and_return(user)
        allow(user).to receive(:delegation).and_return(delegation)

        # Test all action branches
        %w[show create update destroy].each do |action|
          allow(controller).to receive(:action_name).and_return(action)
          # Just calling the method is sufficient for coverage
          controller.send(:set_delegation)
        end

        allow(user).to receive(:delegation).and_return(nil)
        %w[show update destroy].each do |action|
          allow(controller).to receive(:action_name).and_return(action)
          # Expect appropriate response methods to be called
          case action
          when 'show'
            expect(controller).to receive(:render_data).with({delegation: nil}).and_return(nil)
          when 'update', 'destroy'
            expect(controller).to receive(:render_request_error).with(:item_not_found, :not_found).and_return(nil)
          end
          controller.send(:set_delegation)
        end
      end
    end
  end
end
