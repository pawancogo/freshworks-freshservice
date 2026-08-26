# frozen_string_literal: true

require 'spec_helper'

describe Support::V2::ApprovalDelegationController do
  include APIAuthHelper

  setup :activate_authlogic

  before_all do
    @user = create_dummy_customer
  end

  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    log_in(@user)
    allow(controller).to receive(:current_user).and_return(@user)
  end

  describe 'GET show' do
    context 'when user has delegation' do
      before do
        @delegatee = create_dummy_customer
        @delegation = FactoryBot.create(:delegations, user_id: @user.id, delegatee_id: @delegatee.id)
        allow(@user).to receive(:delegation).and_return(@delegation)
        allow(DelegateApprovalBlueprint).to receive(:render_as_hash).with(@delegation, { root: :delegation })
        .and_return({ delegation: { id: @delegation.id, delegatee_id: @delegatee.id } })
      end

      it 'returns delegation details' do
        get :show, format: :json
        expect(response).to have_http_status(:ok)
        json_data = parse_json(response)
        expect(json_data).to have_key('delegation')
        expect(json_data['delegation']).to include('id' => @delegation.id)
      end
    end

    context 'when user has no delegation' do
      before do
        allow(@user).to receive(:delegation).and_return(nil)
      end

      it 'returns nil delegation' do
        get :show, format: :json
        expect(response).to have_http_status(:ok)
        json_data = parse_json(response)
        expect(json_data).to have_key('delegation')
        expect(json_data['delegation']).to be_nil
      end
    end
  end

  describe 'POST create' do
    before do
      @delegatee = create_dummy_customer
      @valid_params = {
        approval_delegation: {
          delegatee_id: @delegatee.id,
          start_date: Time.zone.today,
          end_date: Time.zone.today + 7.days,
          notes: 'Test delegation'
        }
      }
    end

    context 'with valid parameters' do
      before do
        @delegation = FactoryBot.build(:delegations,
          id: 40, # Fixed ID for stable testing
          user_id: @user.id,
          delegatee_id: @delegatee.id,
          start_date: Time.zone.now + 1.hour,
          end_date: Time.zone.now + 1.day,
          notes: 'Test delegation'
        )

        @delegator = double('delegator', valid?: true, as_hash: @valid_params[:approval_delegation])
        allow(ApprovalDelegateDelegator).to receive(:new).and_return(@delegator)
        allow(@user).to receive(:create_delegation).and_return(@delegation)
        allow(DelegateApprovalBlueprint).to receive(:render_as_hash).with(any_args)
        .and_return({ delegation: { id: @delegation.id, delegatee_id: @delegatee.id } })
      end

      it 'creates a new delegation' do
        post :create, params: @valid_params, format: :json
        expect(response).to have_http_status(:created)
        json_data = parse_json(response)
        expect(json_data).to have_key('delegation')
        expect(json_data['delegation']).to include('id' => @delegation.id)
      end
    end

    context 'when delegation already exists' do
      before do
        @delegatee = create_dummy_customer
        @existing_delegation = FactoryBot.build(:delegations,
          id: 'existing',
          user_id: @user.id,
          delegatee_id: @delegatee.id,
          start_date: Time.zone.now + 1.hour,
          end_date: Time.zone.now + 1.day
        )
        allow(@user).to receive(:delegation).and_return(@existing_delegation)
      end

      it 'returns conflict error' do
        post :create, params: @valid_params, format: :json
        expect(response).to have_http_status(:conflict)
        json_data = parse_json(response)
        expect(json_data).to include('code' => 'duplicate_value', 'message' => I18n.t('errors.messages.duplicate_value'))
      end
    end

    context 'with invalid parameters' do
      before do
        # Mock errors with a format that matches the controller's expectations
        error = double('error', attribute: :delegatee_id, message: 'is invalid')
        errors = double('errors')
        allow(errors).to receive(:each).and_yield(error)

        @delegator = double('delegator', valid?: false, errors: errors)
        allow(ApprovalDelegateDelegator).to receive(:new).and_return(@delegator)
      end

      it 'returns validation errors' do
        post :create, params: @valid_params, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        json_data = parse_json(response)
        expect(json_data).to have_key('description')
        expect(json_data).to have_key('errors')
      end
    end
  end

  describe 'PUT update' do
    before do
      @delegatee = create_dummy_customer
      @delegation = FactoryBot.build(:delegations, id: 'dummy', user_id: @user.id, delegatee_id: @delegatee.id, start_date: Time.zone.now.strftime('%d-%m-%Y %H:%M%P'), end_date: (Time.zone.now + 1.day).strftime('%d-%m-%Y %H:%M%P'), notes: Faker::Name.name)

      @valid_params = {
        approval_delegation: {
          delegatee_id: @delegatee.id,
          start_date: Time.zone.today,
          end_date: Time.zone.today + 14.days,
          notes: 'Updated delegation'
        }
      }
    end

    context 'when delegation exists' do
      context 'with valid parameters' do
        before do
          @delegator = double('delegator', valid?: true, as_hash: @valid_params[:approval_delegation])
          allow(ApprovalDelegateDelegator).to receive(:new).and_return(@delegator)
          allow(@user).to receive(:delegation).and_return(@delegation)
          allow(@delegation).to receive(:update).with(any_args).and_return(true)
          allow(DelegateApprovalBlueprint).to receive(:render_as_hash).with(@delegation, { root: :delegation }).and_return({ delegation: { id: @delegation.id, delegatee_id: @delegatee.id } })
        end

        it 'updates the delegation' do
          put :update, params: @valid_params, format: :json
          expect(response).to have_http_status(:ok)
          json_data = parse_json(response)
          expect(json_data).to have_key('delegation')
          expect(json_data['delegation']).to include('id' => @delegation.id)
        end
      end

      context 'with invalid parameters' do
        before do
          # Mock errors with a format that matches the controller's expectations
          error = double('error', attribute: :end_date, message: 'must be after start date')
          errors = double('errors')
          allow(errors).to receive(:each).and_yield(error)

          @delegator = double('delegator', valid?: false, errors: errors)
          allow(ApprovalDelegateDelegator).to receive(:new).and_return(@delegator)
        end

        it 'returns validation errors' do
          put :update, params: @valid_params, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
          json_data = parse_json(response)
          expect(json_data).to have_key('description')
          expect(json_data).to have_key('errors')
        end
      end

      context 'when update fails' do
        before do
          @delegator = double('delegator', valid?: true, as_hash: @valid_params[:approval_delegation])

          # Mock errors with a format that matches the controller's expectations
          error = double('error', attribute: :delegatee_id, message: 'is invalid')
          errors = double('errors')
          allow(errors).to receive(:each).and_yield(error)

          allow(ApprovalDelegateDelegator).to receive(:new).and_return(@delegator)
          allow(@user).to receive(:delegation).and_return(@delegation)
          allow(@delegation).to receive(:update).with(any_args).and_return(false)
          allow(@delegation).to receive(:errors).and_return(errors)
        end

        it 'returns update errors' do
          put :update, params: @valid_params, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
          json_data = parse_json(response)
          expect(json_data).to have_key('description')
          expect(json_data).to have_key('errors')
        end
      end
    end

    context 'when delegation does not exist' do
      before do
        @delegator = double('delegator', valid?: true, as_hash: @valid_params[:approval_delegation])
        allow(ApprovalDelegateDelegator).to receive(:new).and_return(@delegator)
        allow(@user).to receive(:delegation).and_return(nil)
      end

      it 'returns error for non-existent delegation' do
        put :update, params: @valid_params, format: :json
        expect(response).to have_http_status(:not_found)
        json_data = parse_json(response)
        expect(json_data['message']).to eq(I18n.t('errors.messages.item_not_found'))
      end
    end
  end

  describe 'DELETE destroy' do
    context 'when delegation exists' do
      context 'and is successfully destroyed' do
        before do
          @delegatee = create_dummy_customer
          @delegation = FactoryBot.build(:delegations, id: 'dummy', user_id: @user.id, delegatee_id: @delegatee.id, start_date: Time.zone.now.strftime('%d-%m-%Y %H:%M%P'), end_date: (Time.zone.now + 1.day).strftime('%d-%m-%Y %H:%M%P'), notes: Faker::Name.name)
          allow(@user).to receive(:delegation).and_return(@delegation)
          allow(@delegation).to receive(:destroy).and_return(true)
        end

        it 'destroys the delegation' do
          delete :destroy, format: :json
          expect(response).to have_http_status(:no_content)
        end
      end

      context 'and destroy fails' do
        before do
          # Mock errors with a format that matches the controller's expectations
          error = double('error', attribute: :base, message: 'Cannot be deleted')
          errors = double('errors')
          allow(errors).to receive(:each).and_yield(error)
          @delegatee = create_dummy_customer
          @delegation = FactoryBot.build(:delegations, id: 'dummy', user_id: @user.id, delegatee_id: @delegatee.id, start_date: Time.zone.now.strftime('%d-%m-%Y %H:%M%P'), end_date: (Time.zone.now + 1.day).strftime('%d-%m-%Y %H:%M%P'), notes: Faker::Name.name)
          allow(@user).to receive(:delegation).and_return(@delegation)
          allow(@delegation).to receive(:destroy).and_return(nil)
          allow(@delegation).to receive(:errors).and_return(errors)
        end

        it 'returns destroy errors' do
          delete :destroy, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
          json_data = parse_json(response)
          expect(json_data).to have_key('description')
          expect(json_data).to have_key('errors')
        end
      end
    end

    context 'when delegation does not exist' do
      before do
        allow(@user).to receive(:delegation).and_return(nil)
      end

      it 'returns error for non-existent delegation' do
        delete :destroy, format: :json
        expect(response).to have_http_status(:not_found)
        json_data = parse_json(response)
        expect(json_data['message']).to eq(I18n.t('errors.messages.item_not_found'))
      end
    end
  end

  describe 'Private methods' do
    describe '#format_validation_errors' do
      let(:controller) { described_class.new }

      it 'formats errors correctly' do
        error = double('error', attribute: :delegatee_id, message: 'is required')
        errors = double('errors')
        allow(errors).to receive(:each).and_yield(error)

        result = controller.send(:format_validation_errors, errors)

        expect(result).to have_key(:description)
        expect(result).to have_key(:errors)
        expect(result[:errors].first).to include(
          field: 'delegatee_id',
          message: 'is required',
          code: 'invalid_value'
        )
      end
    end

    describe '#set_delegation' do
      let(:controller) { described_class.new }

      it 'handles different actions with appropriate responses' do
        user = double('user')
        delegation = double('delegation')

        allow(controller).to receive(:current_user).and_return(user)

        # Test with existing delegation for each action
        allow(user).to receive(:delegation).and_return(delegation)

        # For create when delegation exists
        allow(controller).to receive(:action_name).and_return('create')
        expect(delegation).to receive(:present?).and_return(true)
        # Match the exact expected payload structure
        expect(controller).to receive(:render_response).with(
          { payload: { code: :duplicate_value, message: I18n.t('errors.messages.duplicate_value') },
            status: :conflict }
        ).and_return(nil)
        controller.send(:set_delegation)

        # Now test nil delegation for show/update/destroy
        allow(user).to receive(:delegation).and_return(nil)

        # For show with nil delegation
        allow(controller).to receive(:action_name).and_return('show')
        expect(controller).to receive(:render_response).with(
          { payload: { delegation: nil } }
        ).and_return(nil)
        controller.send(:set_delegation)

        # For update/destroy with nil delegation
        %w[update destroy].each do |action|
          allow(controller).to receive(:action_name).and_return(action)
          expect(controller).to receive(:render_response).with(
            { payload: { code: :item_not_found, message: I18n.t('errors.messages.item_not_found') },
              status: :not_found }
          ).and_return(nil)
          controller.send(:set_delegation)
        end
      end

      it 'handles non-matching action and delegation present for other actions' do
        user = double('user')
        delegation = double('delegation')

        allow(controller).to receive(:current_user).and_return(user)
        allow(user).to receive(:delegation).and_return(delegation)

        # Test non-matching action (case statement default branch)
        allow(controller).to receive(:action_name).and_return('non_matching_action')
        # No expectations on render_response - should just set @delegation and return
        controller.send(:set_delegation)
        # Should succeed without error and just set the delegation
        expect(controller.instance_variable_get(:@delegation)).to eq(delegation)

        # Test update/destroy/show with delegation present
        %w[update destroy show].each do |action|
          allow(controller).to receive(:action_name).and_return(action)
          # For these actions with delegation present, it should just set @delegation and continue
          controller.send(:set_delegation)
          # Should succeed without error and just set the delegation
          expect(controller.instance_variable_get(:@delegation)).to eq(delegation)
        end
      end
    end
  end
end
