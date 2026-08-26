# frozen_string_literal: true
require_relative '../../spec_helper'

module UserFeedback
  RSpec.describe FeedbackController, type: :controller, v2_controller: true do
    routes { Engine.routes }
    include TicketHelper
    setup :activate_authlogic

    before(:each) { login_admin }

    before do
      setup
      stub_private_api
      @user = add_test_agent(@account).make_current
      @parent_ticket = create_ticket
      @child_ticket = create_ticket
      @skill = account.skills.create(intent: 'issue', entities: 'macbook, window, laptop')
      allow(SkillCore::Services::PublicInterface).to receive(:skill_exists?).and_return(true)
    end

    def params(options = {})
      {}.tap do |hash|
        hash['sentiment'] = options[:sentiment] || 'negative'
        hash['feature_type'] = options[:feature_type] || 0
        hash['metadata'] = options[:metadata] || metadata(options)
      end
    end

    def metadata(options = {})
      metadata_hash = {
        'parent_context_id': options[:parent_context_id] || @parent_ticket.display_id,
        'context_id': options[:context_id] || @child_ticket.display_id
      }
      metadata_hash['parent_context_type'] = options[:parent_context_type] if options[:parent_context_type]
      metadata_hash
    end

    describe '#create' do

      context 'when valid params are given' do
        it 'creates a new STS feedback and returns success status' do
          post :create, params: construct_params(params({}))[:params]
          expect(response).to have_http_status(:success)
          json_response = JSON.parse(response.body)
          expect(json_response['feedback_id']).to be_present
        end

        it 'creates a new skill feedback and returns success status' do
          post :create, params: construct_params(params({feature_type: 1, metadata: { parent_context_id: @parent_ticket.display_id, context_id: @skill.id, parent_context_type: 'ticket' }}))[:params]
          expect(response).to have_http_status(:success)
          json_response = JSON.parse(response.body)
          expect(json_response['feedback_id']).to be_present
        end
      end

      context 'when duplicate feedback exists' do
        it 'throws error when user tries to give feedback to ticket where another user already gave feedback' do
          Feedback.new({feature_type: 0, sentiment: 'positive', account_id: @account.id, user_id: 1000, parent_context_id: @parent_ticket.display_id, context_id: @child_ticket.display_id}).save!
          post :create, params: construct_params(params({feature_type: 0, sentiment: 'positive', metadata: { parent_context_id: @parent_ticket.display_id, context_id: @child_ticket.display_id}}))[:params]
          assert_response 400
          json_response = JSON.parse(response.body)
          expect(json_response['errors'][0]['field']).to eq('feedback')
          expect(json_response['errors'][0]['message']).to eq(I18n.t('validation.duplicate_feedback'))
        end

        it 'allows different users to give feedback to the same skill' do
          Feedback.new({feature_type: 1, sentiment: 'positive', account_id: @account.id, user_id: @account.users.find_by(id: 5).id, parent_context_id: @parent_ticket.display_id, context_id: @skill.id}).save!

          post :create, params: construct_params(params({feature_type: 1, sentiment: 'positive', metadata: {parent_context_id: @parent_ticket.display_id, context_id: @skill.id, parent_context_type: 'ticket'}}))[:params]
          expect(response).to have_http_status(:success)
          json_response = JSON.parse(response.body)
          expect(json_response['feedback_id']).to be_present
        end

        it 'throws error when current user tries to give duplicate feedback to skill' do
          Feedback.new({feature_type: 1, sentiment: 'positive', account_id: @account.id, user_id: @agent.id, parent_context_id: @parent_ticket.display_id, context_id: @skill.id}).save!

          post :create, params: construct_params(params({feature_type: 1, sentiment: 'positive', metadata: {parent_context_id: @parent_ticket.display_id, context_id: @skill.id, parent_context_type: 'ticket'}}))[:params]
          assert_response 400
          json_response = JSON.parse(response.body)
          expect(json_response['errors'][0]['field']).to eq('feedback')
          expect(json_response['errors'][0]['message']).to eq(I18n.t('validation.duplicate_feedback'))
        end

        it 'throws error when current user tries to give feedback to ticket where they already gave feedback' do
          Feedback.new({feature_type: 0, sentiment: 'positive', account_id: @account.id, user_id: @agent.id, parent_context_id: @parent_ticket.display_id, context_id: @child_ticket.display_id}).save!

          post :create, params: construct_params(params({feature_type: 0, sentiment: 'positive', metadata: {parent_context_id: @parent_ticket.display_id, context_id: @child_ticket.display_id}}))[:params]
          assert_response 400
          json_response = JSON.parse(response.body)
          expect(json_response['errors'][0]['field']).to eq('feedback')
          expect(json_response['errors'][0]['message']).to eq(I18n.t('validation.duplicate_feedback'))
        end
      end

      context 'when required fields are missing' do
        it 'throws error when sentiment is missing' do
          post :create, params: construct_params(params({}).except('sentiment'))[:params]
          assert_response 400
          json_response = JSON.parse(response.body)
          expect(json_response['errors'][0]['field']).to eq('sentiment')
          expect(json_response['errors'][0]['message']).to eq('This field cannot be empty')
        end

        it 'throws error when feature_type is missing' do
          post :create, params: construct_params(params({}).except('feature_type'))[:params]
          assert_response 400
          json_response = JSON.parse(response.body)
          expect(json_response['errors'][0]['field']).to eq('feature_type')
          expect(json_response['errors'][0]['message']).to eq('This field cannot be empty')
        end

        it 'throws error when metadata is missing' do
          post :create, params: construct_params(params({}).except('metadata'))[:params]
          assert_response 400
          json_response = JSON.parse(response.body)
          expect(json_response['errors'][0]['field']).to eq('parent_context_id')
          expect(json_response['errors'][0]['message']).to eq('This field cannot be empty')
        end

        context 'when metadata fields are missing' do
          it 'throws error when parent_context_id is missing from metadata' do
            post :create, params: construct_params(params({metadata: { context_id: @child_ticket.display_id }}))[:params]
            assert_response 400
            json_response = JSON.parse(response.body)
            expect(json_response['errors'][0]['field']).to eq('parent_context_id')
            expect(json_response['errors'][0]['message']).to eq('This field cannot be empty')
          end

          it 'throws error when context_id is missing from metadata' do
            post :create, params: construct_params(params({metadata: { parent_context_id: @parent_ticket.display_id }}))[:params]
            assert_response 400
            json_response = JSON.parse(response.body)
            expect(json_response['errors'][0]['field']).to eq('context_id')
            expect(json_response['errors'][0]['message']).to eq('This field cannot be empty')
          end
        end

        context 'when skill feedback specific fields are missing' do
          it 'throws error when parent_context_type is missing for skill feedback' do
            post :create, params: construct_params(params({feature_type: 1, metadata: { parent_context_id: @parent_ticket.display_id, context_id: @skill.id }}))[:params]
            assert_response 400
            json_response = JSON.parse(response.body)
            expect(json_response['errors'][0]['field']).to eq('parent_context_type')
            expect(json_response['errors'][0]['message']).to eq('This field cannot be empty')
          end
        end
      end

      context 'when invalid values are sent' do
        context 'for sentiment' do
          it 'throws error for invalid sentiment' do
            post :create, params: construct_params(params({sentiment: '2'}))[:params]
            assert_response 400
            json_response = JSON.parse(response.body)
            expect(json_response['errors'][0]['field']).to eq('sentiment')
            expect(json_response['errors'][0]['message']).to eq(I18n.t('validation.invalid_sentiment'))
          end
        end

        context 'for feature_type' do
          [
            { value: Faker::Lorem.characters(number: 221), message: 'The value provided is of type String.It should be of type Integer' },
            { value: 100, message: I18n.t('validation.invalid_feature_type') },
            { value: -1, message: 'It should be of type Integer' }
          ].each do |test_case|
            it "throws error for #{test_case[:value].class.name.downcase} feature_type: #{test_case[:value]}" do
              post :create, params: construct_params(params({feature_type: test_case[:value]}))[:params]
              assert_response 400
              json_response = JSON.parse(response.body)
              expect(json_response['errors'][0]['field']).to eq('feature_type')
              expect(json_response['errors'][0]['message']).to eq(test_case[:message])
            end
          end
        end

        context 'for parent_context_id' do
          [
            { value: 'invalid_string', message: 'The value provided is of type String.It should be of type Positive Integer' },
            { value: -1, message: 'It should be of type Positive Integer' },
            { value: 0, message: 'It should be of type Positive Integer' }
          ].each do |test_case|
            it "throws error for #{test_case[:value]}" do
              test_params = params({metadata: { parent_context_id: test_case[:value], context_id: @child_ticket.display_id }})
              post :create, params: construct_params(test_params)[:params]
              assert_response 400
              json_response = JSON.parse(response.body)
              expect(json_response['errors'][0]['field']).to eq('parent_context_id')
              expect(json_response['errors'][0]['message']).to eq(test_case[:message])
            end
          end
        end

        context 'for context_id' do
          [
            { value: 'invalid_string', message: 'The value provided is of type String.It should be of type Positive Integer' },
            { value: -1, message: 'It should be of type Positive Integer' },
            { value: 0, message: 'It should be of type Positive Integer' }
          ].each do |test_case|
            it "throws error for #{test_case[:value]}" do
              test_params = params({metadata: { parent_context_id: @parent_ticket.display_id, context_id: test_case[:value] }})
              post :create, params: construct_params(test_params)[:params]
              assert_response 400
              json_response = JSON.parse(response.body)
              expect(json_response['errors'][0]['field']).to eq('context_id')
              expect(json_response['errors'][0]['message']).to eq(test_case[:message])
            end
          end
        end

      end

      context 'when business logic validation fails' do
        it 'throws error for invalid ticket context' do
          post :create, params: construct_params(params({metadata: {parent_context_id: @parent_ticket.display_id, context_id: 1000}}))[:params]
          assert_response 400
          json_response = JSON.parse(response.body)
          expect(json_response['errors'][0]['field']).to eq('context_id')
          expect(json_response['errors'][0]['message']).to eq('Invalid ticket')
        end

        it 'throws error for invalid skill context' do
          allow(SkillCore::Services::PublicInterface).to receive(:skill_exists?).and_return(false)
          post :create, params: construct_params(params({feature_type: 1, metadata: { parent_context_id: @parent_ticket.display_id, context_id: 1000, parent_context_type: 'ticket' }}))[:params]
          assert_response 400
          json_response = JSON.parse(response.body)
          expect(json_response['errors'][0]['field']).to eq('context_id')
          expect(json_response['errors'][0]['message']).to eq('Invalid skill')
        end

        it 'throws error when item save fails' do
          allow_any_instance_of(Feedback).to receive(:save!).and_return(false)
          post :create, params: construct_params(params({}))[:params]
          assert_response 400
          json_response = JSON.parse(response.body)
          expect(json_response['status']).to eq('failure')
          expect(json_response['message']).to eq(I18n.t('validation.unsuccessful_feedback'))
        end
      end
    end

    describe '#show' do
      let(:valid_params) { { context_id: @child_ticket.display_id, parent_context_id: @parent_ticket.display_id, feature_type: 0 } }
      let(:expected_keys) { %w[id sentiment context_id parent_context_id feature_type] }

      before do
        @feedback = Feedback.new({account_id: @account.id, user_id: @user.id, context_id: @child_ticket.display_id, parent_context_id: @parent_ticket.display_id, feature_type: 0, sentiment: 1})
        @feedback.save!
      end

      context 'when valid params are given' do
        it 'returns feedback details for similar tickets' do
          get :show, params: construct_params(valid_params)[:params]
          expect(response).to have_http_status(:success)
          json_response = JSON.parse(response.body)
          expect(json_response.first.keys).to eq(expected_keys)
        end

        it 'returns feedback details for skills' do
          skill_feedback = Feedback.new({account_id: @account.id, user_id: @user.id, context_id: @skill.id, parent_context_id: @parent_ticket.display_id, feature_type: 1, sentiment: 1})
          skill_feedback.save!

          get :show, params: construct_params({ context_id: @skill.id, parent_context_id: @parent_ticket.display_id, feature_type: 1, user_id: @user.id })[:params]
          expect(response).to have_http_status(:success)
          json_response = JSON.parse(response.body)
          expect(json_response.first.keys).to eq(expected_keys)
        end
      end

      context 'when 0 feedback is present' do
        it 'returns empty array' do
          get :show, params: construct_params({ context_id: @child_ticket.display_id, parent_context_id: @parent_ticket.display_id, feature_type: 1, user_id: @user.id })[:params]
          expect(response).to have_http_status(:success)
          json_response = JSON.parse(response.body)
          expect(json_response).to eq([])
        end
      end

      context 'when required params are not given' do
        it 'returns error message for missing feature_type' do
          get :show, params: construct_params({ parent_context_id: @parent_ticket.display_id })[:params]
          assert_response 400
          json_response = JSON.parse(response.body)
          expect(json_response['errors'][0]['field']).to eq('feature_type')
          expect(json_response['errors'][0]['message']).to eq('This field cannot be empty')
        end

        it 'returns error message for missing user_id when feature_type is skill_suggestion' do
          get :show, params: construct_params({ context_id: @skill.id, parent_context_id: @parent_ticket.display_id, feature_type: 1 })[:params]
          assert_response 400
          json_response = JSON.parse(response.body)
          expect(json_response['errors'][0]['field']).to eq('user_id')
          expect(json_response['errors'][0]['message']).to eq('This field cannot be empty')
        end
      end

      context 'when string parameters are sent (show context allows strings)' do
        it 'accepts valid string parameters and converts to integers' do
          get :show, params: construct_params({context_id: @child_ticket.display_id, parent_context_id: @parent_ticket.display_id, feature_type: 0})[:params]
          expect(response).to have_http_status(:success)
          json_response = JSON.parse(response.body)
          expect(json_response.first['feature_type']).to eq(0)
          expect(json_response.first['parent_context_id']).to eq(@parent_ticket.display_id)
          expect(json_response.first['context_id']).to eq(@child_ticket.display_id)
        end

        context 'when invalid string values are sent' do
          [
            { field: 'feature_type', value: 'invalid', message: 'It should be of type Integer' },
            { field: 'parent_context_id', value: 'invalid', message: 'It should be of type Positive Integer' },
          ].each do |test_case|
            it "rejects invalid string #{test_case[:field]}" do
              params = valid_params.merge(test_case[:field] => test_case[:value])
              get :show, params: construct_params(params)[:params]
              assert_response 400
              json_response = JSON.parse(response.body)
              expect(json_response['errors'][0]['field']).to eq(test_case[:field])
              expect(json_response['errors'][0]['message']).to eq(test_case[:message])
            end
          end
        end
      end

      it 'does nothing when metadata key does not exist' do
        allow(controller).to receive(:cname).and_return(:feedback)

        controller.params[:feedback] = { 'sentiment' => 'negative' }
        controller.send(:merge_metadata)
        expect(controller.params[:feedback].to_h).to eq({ 'sentiment' => 'negative' })
      end

      context 'when invalid numeric values are sent' do
        [
          { field: 'feature_type', value: -1, message: 'It should be of type Integer' },
          { field: 'parent_context_id', value: -1, message: 'It should be of type Positive Integer' },
          { field: 'parent_context_id', value: 0, message: 'It should be of type Positive Integer' },
        ].each do |test_case|
          it "rejects #{test_case[:value]} for #{test_case[:field]}" do
            params = valid_params.merge(test_case[:field] => test_case[:value])
            get :show, params: construct_params(params)[:params]
            assert_response 400
            json_response = JSON.parse(response.body)
            expect(json_response['errors'][0]['field']).to eq(test_case[:field])
            expect(json_response['errors'][0]['message']).to eq(test_case[:message])
          end
        end
      end
    end
  end
end
