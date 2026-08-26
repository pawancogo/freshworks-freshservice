# frozen_string_literal: true
require_relative '../../spec_helper'

module UserFeedback
  RSpec.describe FreddyFeedbackController, type: :controller, v2_controller: true do
    routes { Engine.routes }
    setup :activate_authlogic

    before(:each) { login_admin }

    before do
      setup
      stub_private_api
      @user = add_test_agent(@account).make_current
    end

    def params(options = {})
      {
        'sentiment': options[:sentiment] || 'positive',
        'prompt_io_trace_id': '1232',
        'feedback_type': options[:feedback_type] || 'reply_generator_feedback'
      }
    end

    describe '#create' do
      context 'when positive feedback is given' do
        it 'returns success status' do
          post :create, params: params({})
          expect(response).to have_http_status(:created)
        end
      end

      context 'when negative feedback is given' do
        it 'returns success status' do
          post :create, params: params({sentiment: 'negative'}).merge({selected_feedback: 'poorly_formatted, others', additional_feedback: 'This should have been done better'})
          expect(response).to have_http_status(:created)
        end
      end

      context 'when mandatory params are missed' do
        it 'throws error message' do
          post :create, params: params.except(:sentiment)
          json_response = JSON.parse(response.body)
          assert_response 400
          expect(json_response['status']).to eq('failure')
          expect(json_response['message']).to eq(I18n.t('validation.missing_required_data'))
        end
      end

      describe '#sentiment' do
        context 'when valid sentiment is sent' do
          it 'creates a new feedback and returns success status' do
            post :create, params: params
            expect(response).to have_http_status(:created)
          end
        end

        context 'when invalid sentiment is sent' do
          it 'throws error message' do
            post :create, params: params({sentiment: Faker::Lorem.characters(number: 221)})
            json_response = JSON.parse(response.body)
            assert_response 400
            expect(json_response['status']).to eq('failure')
            expect(json_response['message']).to eq(I18n.t('validation.invalid_sentiment'))
          end
        end

        context 'when sentiment is not sent' do
          it 'throws error message' do
            post :create, params: params.except(:sentiment)
            json_response = JSON.parse(response.body)
            assert_response 400
            expect(json_response['status']).to eq('failure')
            expect(json_response['message']).to eq(I18n.t('validation.missing_required_data'))
          end
        end
      end

      describe '#feedback_type' do
        context 'when valid feedback_type is sent' do
          it 'creates a new feedback and returns success status' do
            post :create, params: params
            expect(response).to have_http_status(:created)
            json_response = JSON.parse(response.body)
            expect(json_response['message']).to be_present
          end
        end

        context 'when similar_ticket_summary_feedback is sent' do
          it 'returns success status for positive sentiment' do
            post :create, params: params({ feedback_type: 'similar_ticket_summary_feedback' })
            expect(response).to have_http_status(:created)
          end

          it 'accepts negative feedback with UI-aligned reason ids' do
            post :create, params: params({ sentiment: 'negative', feedback_type: 'similar_ticket_summary_feedback' }).merge(
              selected_feedback: 'outdated, factually_incorrect, wrong_source'
            )
            expect(response).to have_http_status(:created)
          end

          it 'accepts others with additional_feedback' do
            post :create, params: params({ sentiment: 'negative', feedback_type: 'similar_ticket_summary_feedback' }).merge(
              selected_feedback: 'others',
              additional_feedback: 'More detail here'
            )
            expect(response).to have_http_status(:created)
          end

          it 'rejects unknown selected_feedback tokens' do
            post :create, params: params({ sentiment: 'negative', feedback_type: 'similar_ticket_summary_feedback' }).merge(
              selected_feedback: 'not_a_valid_feedback_reason'
            )
            json_response = JSON.parse(response.body)
            assert_response 400
            expect(json_response['message']).to eq(I18n.t('validation.invalid_selected_feedback'))
          end
        end

        context 'when feedback_type is not sent' do
          it 'throws error message' do
            post :create, params: params.except(:feedback_type)
            json_response = JSON.parse(response.body)
            assert_response 400
            expect(json_response['status']).to eq('failure')
            expect(json_response['message']).to eq(I18n.t('validation.missing_required_data'))
          end
        end

        context 'when invalid feedback_type is sent' do
          it 'throws error message' do
            post :create, params: params({feedback_type: Faker::Lorem.characters(number: 221)})
            json_response = JSON.parse(response.body)
            assert_response 400
            expect(json_response['status']).to eq('failure')
            expect(json_response['message']).to eq(I18n.t('validation.invalid_feedback_type'))
          end
        end
      end

      describe '#module_fields' do
        it 'creates a new feedback with module fields' do
          post :create, params: params.merge({ module_name: 'Ticket', module_id: 123 })
          expect(response).to have_http_status(:created)
        end
      end

      describe '#invalid cases' do

        context 'when negative feedback is given but reason is not selected' do
          it 'returns error message' do
            post :create, params: params({sentiment: 'negative'}).merge({additional_feedback: 'This should have been done better'})
            json_response = JSON.parse(response.body)
            assert_response 400
            expect(json_response['status']).to eq('failure')
            expect(json_response['message']).to eq(I18n.t('validation.missing_selected_feedback'))
          end
        end

        context 'when negative feedback is given but reason is not valid' do
          it 'returns error message' do
            post :create, params: params({sentiment: 'negative'}).merge({selected_feedback: 'poorly_formattable'})
            json_response = JSON.parse(response.body)
            assert_response 400
            expect(json_response['status']).to eq('failure')
            expect(json_response['message']).to eq(I18n.t('validation.invalid_selected_feedback'))
          end
        end

        context 'when negative feedback is given but selected reason-others without giving the additional feedback' do
          it 'returns error message' do
            post :create, params: params({sentiment: 'negative'}).merge({selected_feedback: 'others'})
            json_response = JSON.parse(response.body)
            assert_response 400
            expect(json_response['status']).to eq('failure')
            expect(json_response['message']).to eq(I18n.t('validation.missing_additional_feedback'))
          end
        end

        context 'when negative feedback is given but given the additional feedback with out selecting others' do
          it 'returns error message' do
            post :create, params: params({sentiment: 'negative'}).merge({selected_feedback: 'poorly_formatted', additional_feedback: 'This should have been done better'})
            json_response = JSON.parse(response.body)
            assert_response 400
            expect(json_response['status']).to eq('failure')
            expect(json_response['message']).to eq(I18n.t('validation.missing_other_field'))
          end
        end

      end
    end
  end
end
