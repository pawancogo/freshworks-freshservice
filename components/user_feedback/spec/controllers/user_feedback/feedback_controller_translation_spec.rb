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

    def translation_feedback_params(options = {})
      meta = {
        parent_context_id: options[:parent_context_id] || @parent_ticket.display_id,
        context_id: options[:context_id] || @parent_ticket.display_id,
        parent_context_type: options[:parent_context_type] || 'ticket',
        selected_feedback: options[:selected_feedback] || 'Mistranslated words,Change in tone',
        additional_feedback: options[:additional_feedback] || 'The tone was too formal.'
      }.merge(options[:metadata] || {})
      params({ feature_type: Feedback.feature_types[:translation], sentiment: 'negative', metadata: meta })
    end

    describe '#create' do
      context 'translation feedback (create)' do
        # Stub on any Account instance: current_account may be a different in-memory
        # object than @account (Account.fetch_by_id creates new instances per call).
        before do
          allow_any_instance_of(Account).to receive(:ai_copilot_translation_ux_improvements?).and_return(true)
        end

        it 'translation feedback: validates parent_context_type, creates, allows another from same user',
           :aggregate_failures do
          post :create, params: construct_params(params({
            feature_type: Feedback.feature_types[:translation],
            sentiment: 'negative',
            metadata: {
              parent_context_id: @parent_ticket.display_id,
              context_id: @parent_ticket.display_id,
              selected_feedback: 'Mistranslated words,Change in tone',
              additional_feedback: 'The tone was too formal.'
            }
          }))[:params]
          assert_response 400
          err = JSON.parse(response.body)['errors'].first
          expect(err['field']).to eq('parent_context_type')
          expect(err['message']).to eq('This field cannot be empty')

          post :create, params: construct_params(translation_feedback_params)[:params]
          expect(response).to have_http_status(:created)
          expect(JSON.parse(response.body)['feedback_id']).to be_present

          post :create, params: construct_params(translation_feedback_params)[:params]
          expect(response).to have_http_status(:created)
          expect(JSON.parse(response.body)['feedback_id']).to be_present
        end

        context 'when ai_copilot_translation_ux_improvements is disabled' do
          before do
            allow_any_instance_of(Account).to receive(:ai_copilot_translation_ux_improvements?).and_return(false)
          end

          it 'returns forbidden' do
            post :create, params: construct_params(translation_feedback_params)[:params]
            expect(response).to have_http_status(:forbidden)
          end
        end

        it 'check_translation_feedback_flag skips 403 for non-translation; allows when translation + feature ON' do
          expect(controller).not_to receive(:render_request_error)

          controller.instance_variable_set(
            :@item,
            Feedback.new(
              account_id: @account.id,
              user_id: @user.id,
              parent_context_id: @parent_ticket.display_id,
              context_id: @child_ticket.display_id,
              feature_type: :similar_ticket_suggestion,
              sentiment: :negative
            )
          )
          controller.send(:check_translation_feedback_flag)

          allow(controller).to receive(:current_account).and_return(@account)
          allow(@account).to receive(:ai_copilot_translation_ux_improvements?).and_return(true)
          controller.instance_variable_set(
            :@item,
            FeedbackFactory.build(
              feature_type: Feedback.feature_types[:translation],
              sentiment: 'negative',
              account_id: @account.id,
              user_id: @user.id,
              parent_context_id: @parent_ticket.display_id,
              context_id: @parent_ticket.display_id,
              parent_context_type: 'ticket',
              selected_feedback: 'x',
              additional_feedback: 'y'
            )
          )
          controller.send(:check_translation_feedback_flag)
        end
      end
    end
  end
end
