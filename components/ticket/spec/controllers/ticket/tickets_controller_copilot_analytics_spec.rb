# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include JsonPattern
  include TicketHelper
  include TestCaseMethods
  include ControllerTestHelper
  include Ticket::TicketsTestHelper
  include Ticket::TicketsPrivateApiHelper
  include GroupHelper
  include WorkspaceHelper
  include UsersHelper
  include RolesHelper
  include ConfigHelper

  before { setup }

  def wrap_cname(params)
    { ticket: params }
  end

  describe '#update' do
    context 'Private Api Resolution Summary copilot analytics' do
      it 'should send copilot analytics when response_suggested are present' do
        stub_private_api
        allow_any_instance_of(WorkspacePrivilege).to receive(:analytics_role_update).and_return(nil)
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
        allow(controller).to receive(:private_ember_update_api?).and_return(true)
        allow(controller).to receive(:ember_or_native_mobile_update?).and_return(true)
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        @agent.make_current

        expect(Freddy::CopilotReportsGenerate).to receive(:new).with(
          params: hash_including(
            action: 'suggested_response_accepted',
            context_type: 'ticket_resolution_notes',
            ticket_id: test_tkt.display_id,
            user_id: @agent.id
          )
        ).and_return(double(call: nil))

        copilot_metrics_instance = instance_double(Copilot::Metrics, call: nil)
        allow(Copilot::Metrics).to receive(:new).and_return(copilot_metrics_instance)

        put :update, construct_params({ id: test_tkt.display_id }, { resolution_notes: '<div>Resolution Notes</div>', response_suggested: true })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not send copilot analytics when response_suggested is blank' do
        stub_private_api
        allow_any_instance_of(WorkspacePrivilege).to receive(:analytics_role_update).and_return(nil)
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
        allow(controller).to receive(:private_ember_update_api?).and_return(true)
        allow(controller).to receive(:ember_or_native_mobile_update?).and_return(true)
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })

        expect(Freddy::CopilotReportsGenerate).not_to receive(:new)

        put :update, construct_params({ id: test_tkt.display_id }, { resolution_notes: '<div>Resolution Notes</div>', response_suggested: nil })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not send copilot analytics when user does not have copilot abilities' do
        stub_private_api
        allow_any_instance_of(WorkspacePrivilege).to receive(:report_role_change?).and_return(false)
        allow_any_instance_of(WorkspacePrivilege).to receive(:freddy_insights_privilege_changed?).and_return(false)
        allow_any_instance_of(WorkspacePrivilege).to receive(:analytics_role_update)
        allow(SidekiqWorker).to receive(:enqueue)
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(false)
        allow(controller).to receive(:private_ember_update_api?).and_return(true)
        allow(controller).to receive(:ember_or_native_mobile_update?).and_return(true)
        test_tkt = create_ticket({ status: 1, source: 2, responder_id: @agent.id })
        @agent.make_current

        expect(Freddy::CopilotReportsGenerate).not_to receive(:new)

        put :update, construct_params({ id: test_tkt.display_id }, { resolution_notes: '<div>Resolution Notes</div>', response_suggested: true })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
    end
  end

  describe '#field_suggestion copilot analytics' do

    it 'should log copilot metrics in send_tfs_suggestion_logs' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      @agent.make_current
      test_ticket = create_ticket
      test_ticket.show_ml_tfs = true
      predicted_fields = { 'group_id' => '2' }
      test_ticket.ml_tfs_attributes[:fields] = predicted_fields
      test_ticket.save

      allow(controller).to receive(:log_copilot_metrics).and_call_original
      allow(Freddy::GenerativeAi::PushToCentral).to receive(:new).and_return(double(call: nil))
      copilot_metrics_instance = instance_double(Copilot::Metrics, call: nil)
      allow(Copilot::Metrics).to receive(:new).and_return(copilot_metrics_instance)

      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 200

      expect(controller).to have_received(:log_copilot_metrics).with(
        event_type: Freddy::CopilotConstants::TFS_ACTIONS[:SUGGESTION_AVAILABLE],
        context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:TICKET_FIELD_SUGGESTER],
        ticket_ids: test_ticket.display_id,
        extra_params: { initiated_by: User.current.id }
      )
    ensure
      @account.features.ml_tfs.create.destroy
    end

    it 'should send suggestion_available action to central and copilot log when field suggestions are present' do
      @account.features.ml_tfs.create
      Account.current.enable_mee_log_metrics_to_copilot_log!
      allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      @agent.make_current
      test_ticket = create_ticket
      test_ticket.show_ml_tfs = true
      predicted_fields = {'group_id' => '2'}
      test_ticket.ml_tfs_attributes[:fields] = predicted_fields
      test_ticket.save

      expect(Freddy::GenerativeAi::PushToCentral).to receive(:new).with(
        model_properties: hash_including(
          id: User.current.id,
          feature_type: 'Ticket Field Suggester',
          action: 'suggestion_available',
          module_id: test_ticket.id,
          module_name: 'Ticket',
          copilot_usage_workspace: test_ticket.workspace_id
        )
      ).and_return(double(call: nil))

      copilot_metrics_instance = instance_double(Copilot::Metrics, call: nil)
      allow(Copilot::Metrics).to receive(:new).and_return(copilot_metrics_instance)

      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 200

      expect(Copilot::Metrics).to have_received(:new).with(hash_including(type: 'ticket_field_suggester', event_type: 'suggestion_available'))
    ensure
      @account.features.ml_tfs.create.destroy
      Account.current.clear_mee_log_metrics_to_copilot_log!
    end

    it 'should not send central event or copilot log when field suggestions are empty' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return(nil)
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_ticket = create_ticket
      test_ticket.show_ml_tfs = true
      test_ticket.ml_tfs_attributes = { fields: {} }
      test_ticket.save

      expect(Freddy::GenerativeAi::PushToCentral).not_to receive(:new)
      expect(Copilot::Metrics).not_to receive(:new)

      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 200
    ensure
      @account.features.ml_tfs.create.destroy
    end

    it 'returns access denied when tfs is not enabled' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_migration_enterprise_addon?).and_return(false)
      @agent.make_current
      test_ticket = create_ticket

      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 403
    ensure
      @account.features.ml_tfs.create.destroy
    end

    it 'returns access denied when copilot addons are absent' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
      allow_any_instance_of(Account).to receive(:freddy_migration_enterprise_addon?).and_return(false)
      @agent.make_current
      test_ticket = create_ticket

      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 403
    ensure
      @account.features.ml_tfs.create.destroy
    end

    it 'validates category fields in suggestions when category keys are present' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Config).to receive(:ml_tfs_config).and_return(
        {
          fields: %w[category sub_category item_category urgency priority impact group_id],
          eligible_fields: %w[category sub_category item_category urgency priority impact group_id],
          threshold: 'high',
          enabled: true
        }
      )
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:tfs_predict?).and_return(false)
      @agent.make_current
      test_ticket = create_ticket
      test_ticket.show_ml_tfs = true
      category_field_choices = current_account.shared_picklist_value_from_cache
      predicted_fields = {
        'category' => category_field_choices.first[:value],
        'sub_category' => category_field_choices.first[:nested_options].first[:value],
        'item_category' => category_field_choices.first[:nested_options].first[:nested_options].first[:value]
      }
      test_ticket.ml_tfs_attributes = { 'show_predicted' => true, 'fields' => predicted_fields }
      test_ticket.save

      expect(controller).to receive(:validate_suggested_category_fields).and_call_original

      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 200
      body = JSON.parse(response.body)
      expect(body['fields']).to include(predicted_fields)
    ensure
      @account.features.ml_tfs.create.destroy
    end
  end

  # Branch coverage: spec/lib/freddy/tfs/ticket_field_suggestions_spec.rb
  describe '#field_suggestion TFS predict path' do
    let(:success) { Freddy::CopilotConstants::TFS_TRAINING_PAYLOAD_STATUS[:success] }
    let(:ml_tfs_field_list) { %w(category sub_category item_category urgency priority impact group_id) }
    let(:ml_tfs_config_for_unified) do
      {
        fields: ml_tfs_field_list,
        eligible_fields: ml_tfs_field_list,
        trained_data: ml_tfs_field_list.map { |name| { 'name' => name, 'status' => success, 'model_trained' => true } },
        threshold: 'high',
        enabled: true
      }
    end

    before do
      allow(Config).to receive(:ml_tfs_config).and_return(ml_tfs_config_for_unified)
    end

    it 'returns predict output filtered to enabled fields' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:tfs_predict?).and_return(true)
      @agent.make_current
      test_ticket = create_ticket
      test_ticket.show_ml_tfs = true
      test_ticket.ml_tfs_attributes[:fields] = { 'group_id' => '1' }
      test_ticket.save

      predict_instance = instance_double(Freddy::Tfs::Predict, call: { 'priority' => '2', 'urgency' => '1' })
      expect(Freddy::Tfs::Predict).to receive(:new).with(
        ticket: an_instance_of(Helpdesk::Ticket),
        account: @account
      ).and_return(predict_instance)

      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 200
      body = JSON.parse(response.body)
      expect(body['fields']['priority']).to eq('2')
      expect(body['fields']['urgency']).to eq('1')
      expect(body['fields']['group_id']).to be_nil
      expect(body['show_predicted']).to be true
    ensure
      @account.features.ml_tfs.create.destroy
    end

    it 'validates category fields on tfs predict path' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:tfs_predict?).and_return(true)
      @agent.make_current
      test_ticket = create_ticket
      test_ticket.show_ml_tfs = true
      test_ticket.ml_tfs_attributes[:fields] = {}
      test_ticket.save

      category_field_choices = current_account.shared_picklist_value_from_cache
      predicted_fields = {
        'category' => category_field_choices.first[:value],
        'sub_category' => category_field_choices.first[:nested_options].first[:value],
        'item_category' => category_field_choices.first[:nested_options].first[:nested_options].first[:value]
      }
      suggestions = { show_predicted: true, fields: predicted_fields }
      allow(Freddy::Tfs::TicketFieldSuggestions).to receive(:new).and_return(
        instance_double(Freddy::Tfs::TicketFieldSuggestions, call: suggestions)
      )

      expect(controller).to receive(:validate_suggested_category_fields).and_call_original

      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 200
      body = JSON.parse(response.body)
      expect(body['fields']).to include(predicted_fields)
    ensure
      @account.features.ml_tfs.create.destroy
    end

    it 'uses cached ml_tfs_attributes when tfs_predict? is false' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:tfs_predict?).and_return(false)
      @agent.make_current
      test_ticket = create_ticket
      test_ticket.show_ml_tfs = true
      test_ticket.ml_tfs_attributes[:fields] = { 'group_id' => '99' }
      test_ticket.save

      expect(Freddy::Tfs::TicketFieldSuggestions).not_to receive(:new)
      expect(Freddy::Tfs::Predict).not_to receive(:new)

      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 200
      body = JSON.parse(response.body)
      expect(body['fields']['group_id']).to eq('99')
    ensure
      @account.features.ml_tfs.create.destroy
    end

    it 'falls back to enabled fields when trained_data is blank and cache is complete' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:tfs_predict?).and_return(true)
      allow(Config).to receive(:ml_tfs_config).and_return(
        {
          fields: %w[priority],
          eligible_fields: %w[priority],
          threshold: 'high',
          enabled: true
        }
      )
      @agent.make_current
      test_ticket = create_ticket
      test_ticket.show_ml_tfs = true
      test_ticket.ml_tfs_attributes[:fields] = { 'priority' => '1' }
      test_ticket.save

      expect(Freddy::Tfs::Predict).not_to receive(:new)

      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 200
      body = JSON.parse(response.body)
      expect(body['fields']).to eq('priority' => '1')
    ensure
      @account.features.ml_tfs.create.destroy
    end

    it 'returns all enabled fields from cache regardless of trained_data' do
      @account.features.ml_tfs.create
      allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:tfs_predict?).and_return(true)
      allow(Config).to receive(:ml_tfs_config).and_return(
        {
          fields: %w[priority urgency],
          eligible_fields: %w[priority urgency],
          trained_data: [{ 'name' => 'priority', 'status' => success, 'model_trained' => true }],
          threshold: 'high',
          enabled: true
        }
      )
      @agent.make_current
      test_ticket = create_ticket
      test_ticket.show_ml_tfs = true
      test_ticket.ml_tfs_attributes[:fields] = { 'priority' => '2', 'urgency' => '1' }
      test_ticket.save

      expect(Freddy::Tfs::Predict).not_to receive(:new)

      get :field_suggestion, controller_params(id: test_ticket.display_id)
      assert_response 200
      body = JSON.parse(response.body)
      expect(body['fields']).to eq('priority' => '2', 'urgency' => '1')
    ensure
      @account.features.ml_tfs.create.destroy
    end
  end

  context 'Ticket Summary copilot analytics' do
    it 'should send copilot analytics and user has copilot abilities' do
      stub_private_api
      allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
      allow(controller).to receive(:ember_or_native_mobile_update?).and_return(true)
      allow(controller).to receive(:private_ember_update_api?).and_return(true)
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      test_tkt = create_ticket({status: 2})
      @agent.make_current

      expect(Freddy::CopilotReportsGenerate).to receive(:new).with(
        params: hash_including(
          action: 'ticket_summary_updated_manually',
          context_type: 'ticket_summary',
          ticket_id: test_tkt.display_id,
          user_id: @agent.id
        )
      ).and_return(double(call: nil))

      expect(Freddy::CopilotReportsGenerate).to receive(:new).with(
        params: hash_including(
          action: 'suggested_summary_accepted',
          context_type: 'ticket_summary',
          ticket_id: test_tkt.display_id,
          user_id: @agent.id
        )
      ).and_return(double(call: nil))

      copilot_metrics_instance = instance_double(Copilot::Metrics, call: nil)
      allow(Copilot::Metrics).to receive(:new).and_return(copilot_metrics_instance)

      put :update, construct_params({id: test_tkt.display_id, summary: 'Test ticket summary'})
      expect(response.status).to eq(200)
    end


    it 'should not send copilot analytics when user does not have copilot abilities' do
      stub_private_api
      allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(false)
      allow(controller).to receive(:ember_or_native_mobile_update?).and_return(true)
      allow(controller).to receive(:private_ember_update_api?).and_return(true)
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      test_tkt = create_ticket({status: 2})

      expect(Freddy::CopilotReportsGenerate).not_to receive(:new)

      put :update, construct_params({id: test_tkt.display_id, summary: 'Test ticket summary'})
      expect(response.status).to eq(200)
    end

    it 'should send copilot analytics for empty summary (TICKET_SUMMARY_DELETED)' do
      stub_private_api
      allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
      allow(controller).to receive(:ember_or_native_mobile_update?).and_return(true)
      allow(controller).to receive(:private_ember_update_api?).and_return(true)
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      test_tkt = create_ticket({status: 2})
      test_tkt.update_ticket_attributes({summary: 'Existing summary'})
      @agent.make_current

      expect(Freddy::CopilotReportsGenerate).to receive(:new).with(
        params: hash_including(
          action: Freddy::CopilotConstants::SUMMARY_ACTIONS[:TICKET_SUMMARY_DELETED],
          context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:TICKET_SUMMARY],
          ticket_id: test_tkt.display_id,
          user_id: @agent.id
        )
      ).and_return(double(call: nil))

      copilot_metrics_instance = instance_double(Copilot::Metrics, call: nil)
      allow(Copilot::Metrics).to receive(:new).and_return(copilot_metrics_instance)

      put :update, construct_params({id: test_tkt.display_id, summary: ''})
      expect(response.status).to eq(200)
    end
  end
end
