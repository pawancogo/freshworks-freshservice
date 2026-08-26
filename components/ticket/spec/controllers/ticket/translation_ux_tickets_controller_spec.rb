# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative '../../../../offboarding/spec/offboarding_helper'
require_relative '../../../../document_generator/spec/document_generator_helper.rb'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/product_helper.rb')

unless $ticket_controller_spec_itil_overrides_mock_prepended
  $ticket_controller_spec_itil_overrides_mock_prepended = true
  module TicketsController1SpecItilOverridesMockScope
    def create_new_account(*args, **kwargs)
      RSpec::Mocks.with_temporary_scope { super(*args, **kwargs) }
    end
  end
  ItilOverrides.prepend(TicketsController1SpecItilOverridesMockScope)
end

RSpec.describe Ticket::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include JsonPattern
  include TicketHelper
  include TestCaseMethods
  include ConversationsTestHelper
  include ControllerTestHelper
  include EmployeeOnboardingHelper
  include OffboardingHelper
  include Ticket::TicketsTestHelper
  include Ticket::TicketFieldsTestHelper
  include Ticket::TicketFieldsSpecHelper
  include Ticket::TicketsPrivateApiHelper
  include GroupHelper
  include WorkspaceHelper
  include ClientHelper
  include UsersHelper
  include RolesHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Cmdb::CmdbTestHelper
  include Ticket::RequestedItemsTestHelper
  include Cmdb::ProductHelper
  include SurveysHelper
  include WorkspacesHelper
  include AutomationsHelper
  include WorkloadHelper
  include AccountHelper
  include Ticket::ChangeAssociationHelper
  include Redis::RedisKeys
  include Ticket::ArchivalHelper
  include Itil::ModulesAssociationHelper
  include Itil::ItilModuleHelper
  include ConfigHelper
  include Itil::ApprovalsMicroserviceHelper
  include AttachmentHelper
  include Catalog::ItemHelper
  include ::DepartmentsTestHelper
  include Itil::BoLegoHelper
  include DocumentGeneratorHelper

  before { setup }

  def wrap_cname(params)
    { ticket: params }
  end

  describe '#Ticket actions' do
    before_all do
      @account.features.priority_matrix.destroy
    end

    describe '#detected_language' do
      before do
        stub_private_api
        allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2).and_return(true)
        allow_any_instance_of(Account).to receive(:ai_copilot_translation_ux_improvements?).and_return(true)
      end

      it 'should return 403 when ai_copilot_translation_ux_improvements is disabled' do
        allow_any_instance_of(Account).to receive(:ai_copilot_translation_ux_improvements?).and_return(false)
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        put :detected_language, construct_params({ id: test_tkt.display_id, from_language: 'en' }, { from_language: 'en' })
        expect(response).to have_http_status(403)
        expect(response.body).to match_json_expression(request_error_pattern(:require_feature, feature: :ai_copilot_translation_ux_improvements))
      ensure
        test_tkt&.destroy
      end

      it 'should return 403 when agent lacks edit_ticket_properties' do
        role = create_role({ name: Faker::Name.name, privilege_list: %w[manage_tickets], modules_scope: { 'tickets_scope' => '2' } })
        limited_agent = add_agent(@account, active: 1, role_ids: [role.id])
        login_as(limited_agent)
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: limited_agent.id })
        put :detected_language, construct_params({ id: test_tkt.display_id, from_language: 'en' }, { from_language: 'en' })
        expect(response).to have_http_status(403)
        expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
      ensure
        test_tkt&.destroy
      end

      it 'should return 400 when from_language is not a supported locale' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        put :detected_language, construct_params({ id: test_tkt.display_id, from_language: '__not_a_locale__' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(response.body).to match_json_expression(request_error_pattern(:invalid_language))
      ensure
        test_tkt&.destroy
      end

      it 'should return 400 when from_language is absent and ticket has no resolvable language' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        test_tkt.reload
        sl = test_tkt.schema_less_ticket
        sl.detected_languages_change = {}
        sl.save!

        put :detected_language, construct_params({ id: test_tkt.display_id }, {})
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(response.body).to match_json_expression(request_error_pattern(:invalid_language))
      ensure
        test_tkt&.destroy
      end

      it 'should return 200 and persist detected_languages_change when from_language is under ticket (wrapped params)' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        test_tkt.reload

        put :detected_language, construct_params({ id: test_tkt.display_id, from_language: 'en' }, { from_language: 'en' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }

        body = JSON.parse(response.body)
        expect(body['current_lang']).to eq('en')
        expect(body['previous_lang']).to be_nil
        expect(body['changed_by']).to eq(@agent.id)
        expect(body['changed_at']).to be_present

        sl = test_tkt.reload.schema_less_ticket
        change = sl.detected_languages_change
        expect(change).to be_a(Hash)
        ticket_change = change[:ticket] || change['ticket']
        expect(ticket_change['current_lang'] || ticket_change[:current_lang]).to eq('en')
      ensure
        test_tkt&.destroy
      end

      it 'should return 200 when from_language is passed at root params' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        test_tkt.reload

        put :detected_language, construct_params({ id: test_tkt.display_id, from_language: 'fr' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        body = JSON.parse(response.body)
        expect(body['current_lang']).to eq('fr')
      ensure
        test_tkt&.destroy
      end

      it 'should return 200 when from_language is only under ticket with string key (nested JSON-style)' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        test_tkt.reload

        put :detected_language, construct_params({ id: test_tkt.display_id }, { 'from_language' => 'it' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        body = JSON.parse(response.body)
        expect(body['current_lang']).to eq('it')
      ensure
        test_tkt&.destroy
      end

      it 'surfaces central sync failure (render_500 re-raises in test env)' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        test_tkt.reload
        err = StandardError.new('central sync failed')
        allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2).and_raise(err)

        # ApiApplicationController#render_500 calls `fail e` when Rails.env.test? — exception propagates.
        expect do
          put :detected_language, construct_params({ id: test_tkt.display_id, from_language: 'en' }, { from_language: 'en' })
        end.to raise_error(StandardError, 'central sync failed')
      ensure
        test_tkt&.destroy
      end

      it 'should return previous_lang from ticket language when updating detected language' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        test_tkt.reload
        sl = test_tkt.schema_less_ticket
        sl.detected_languages = (sl.detected_languages || {}).merge('ticket' => 'de')
        sl.save!

        put :detected_language, construct_params({ id: test_tkt.display_id, from_language: 'en' }, { from_language: 'en' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        body = JSON.parse(response.body)
        expect(body['previous_lang']).to eq('de')
        expect(body['current_lang']).to eq('en')
      ensure
        test_tkt&.destroy
      end
    end

    describe '#user_preferences' do
      # Group around runs inside config :v2_controller and clears :raise so nested params + extract work.
      around do |example|
        previous = ActionController::Parameters.action_on_unpermitted_parameters
        ActionController::Parameters.action_on_unpermitted_parameters = nil
        example.run
      ensure
        ActionController::Parameters.action_on_unpermitted_parameters = previous
      end

      before do
        stub_private_api
        allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2).and_return(true)
        allow_any_instance_of(Account).to receive(:ai_copilot_translation_ux_improvements?).and_return(true)
        allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:with_lock).and_yield
      end

      it 'returns 403 when ai_copilot_translation_ux_improvements is disabled' do
        allow_any_instance_of(Account).to receive(:ai_copilot_translation_ux_improvements?).and_return(false)
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        put :user_preferences, construct_params({ id: test_tkt.display_id, reply_translation_toggle_disabled: true })
        expect(response).to have_http_status(403)
        expect(response.body).to match_json_expression(request_error_pattern(:require_feature, feature: :ai_copilot_translation_ux_improvements))
      ensure
        test_tkt&.destroy
      end

      it 'returns 403 when agent lacks edit_ticket_properties' do
        role = create_role({ name: Faker::Name.name, privilege_list: %w[manage_tickets], modules_scope: { 'tickets_scope' => '2' } })
        limited_agent = add_agent(@account, active: 1, role_ids: [role.id])
        login_as(limited_agent)
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: limited_agent.id })
        put :user_preferences, construct_params({ id: test_tkt.display_id, reply_translation_toggle_disabled: true })
        expect(response).to have_http_status(403)
        expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
      ensure
        test_tkt&.destroy
      end

      it 'returns 400 when toggle param is missing' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        put :user_preferences, construct_params({ id: test_tkt.display_id }, {})
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(response.body).to match_json_expression(request_error_pattern(:invalid_field))
      ensure
        test_tkt&.destroy
      end

      it 'returns 200 and reflects reply_translation_toggle_disabled in payload' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        test_tkt.reload

        put :user_preferences, construct_params({ id: test_tkt.display_id, reply_translation_toggle_disabled: true })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        body = JSON.parse(response.body)
        expect(body.dig('ticket_user_preferences', 'reply_translation_toggle_disabled')).to eq(true)

        put :user_preferences, construct_params({ id: test_tkt.display_id, reply_translation_toggle_disabled: 0 })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        body = JSON.parse(response.body)
        expect(body.dig('ticket_user_preferences', 'reply_translation_toggle_disabled')).to eq(false)
      ensure
        test_tkt&.destroy
      end

      it 'returns 200 when toggle is nested under ticket_user_preferences inside ticket' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        test_tkt.reload

        put :user_preferences, construct_params(
          { id: test_tkt.display_id },
          { ticket_user_preferences: { reply_translation_toggle_disabled: true } }
        )
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        body = JSON.parse(response.body)
        expect(body.dig('ticket_user_preferences', 'reply_translation_toggle_disabled')).to eq(true)
      ensure
        test_tkt&.destroy
      end

      it 'returns 200 when ticket_user_preferences is at root params (unwrapped)' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        test_tkt.reload

        put :user_preferences, construct_params(
          {
            id: test_tkt.display_id,
            ticket_user_preferences: { reply_translation_toggle_disabled: true }
          }
        )
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        body = JSON.parse(response.body)
        expect(body.dig('ticket_user_preferences', 'reply_translation_toggle_disabled')).to eq(true)
      ensure
        test_tkt&.destroy
      end

      it 'surfaces central sync failure (render_500 re-raises in test env)' do
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        test_tkt.reload
        err = StandardError.new('central sync failed')
        allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2).and_raise(err)

        expect do
          put :user_preferences, construct_params({ id: test_tkt.display_id, reply_translation_toggle_disabled: true })
        end.to raise_error(StandardError, 'central sync failed')
      ensure
        test_tkt&.destroy
      end
    end
  end
end
