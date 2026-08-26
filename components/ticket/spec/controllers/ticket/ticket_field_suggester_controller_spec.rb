# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('spec/support/account_helper.rb')

module Ticket
  RSpec.describe TicketFieldSuggesterController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include WebMock::API
    include(::AccountHelper)
    include(::Ticket::TicketsTestHelper)
    let(:nested_field) { double('NestedField', name: 'urgency', tfs_field_name: 'urgency') }  # Create a single nested field double
    let(:nested_fields) { [nested_field] }
    let(:field) { double('Field', tfs_field_name: 'priority', nested_fields: nested_fields, default?: false) }
    let(:current_fields) { %w[field1 field2] }
    before { setup }
    before(:each) do
      @global_ws = Workspace.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
      allow_any_instance_of(Subscription).to receive(:subscription_plan_id?).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:forest])
      @account.reload
      @account.subscription.reload
      @account.make_current

      @account.reset_feature_from_cache_variable
      @account.features.ml_tfs.create unless @account.features_included?(:ml_tfs)
      allow_any_instance_of(Account).to(receive(:auto_ticket_impact_switch_enabled?).and_return(false))
      api_response = all_fields_accuracy_response
      stub_request(:post, MlServiceConfig[:ml_tfs][:all_fields_insights_api]).to_return(status: 200, body: api_response.to_json, headers: ({ 'Content-Type' => 'application/json' }))
    end

    describe '#training_status' do
      it 'maps partially_insufficient_data to in_progress when TFS V2 ERM is enabled' do
        allow(Account.current).to receive(:mee_tfs_v2_erm?).and_return(true)
        allow(Config).to receive(:ml_tfs_config).and_return({
          fields: %w[priority],
          trained_data: [{ name: 'priority', training_issue: 'partially_insufficient_data' }]
        })

        expect(controller.send(:training_status, :priority)).to eq('in_progress')
      end
    end

    # HTTPServer takes a couple of seconds to start
    def all_fields_accuracy_response
      { 'category' => ({ 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76 }), 'group_id' => ({ 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55 }), 'sub_category' => ({ 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 33 }), 'item_category' => ({ 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 19 }) }
    end

    def insight_inspector_silder_tweak_api_response
      {
        current_confidence: 75,
        conf60: { inaccurate_perc: 32, coverage: 77 },
        conf90: { inaccurate_perc: 21, coverage: 45 },
        conf100: { inaccurate_perc: 23, coverage: 17 },
        conf70: { inaccurate_perc: 27, coverage: 69 },
        conf95: { inaccurate_perc: 21, coverage: 35 },
        conf65: { inaccurate_perc: 29, coverage: 73 },
        conf75: { inaccurate_perc: 24, coverage: 64 },
        conf55: { inaccurate_perc: 33, coverage: 81 },
        conf85: { inaccurate_perc: 20, coverage: 52 },
        conf50: { inaccurate_perc: 36, coverage: 86 },
        conf80: { inaccurate_perc: 20, coverage: 59 }
      }
    end

    it('add fields by save') do
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow(Config).to receive(:ml_tfs_config).and_return({ eligible_fields: %w(category group_id), threshold: 'high', enabled: true })
      post :save, construct_params({ fields: %w[group_id category], format: 'json' })
      response_data = JSON.parse(response.body).symbolize_keys
      expect(I18n.t('admin.ticket_field_suggester.status.success')).to(eq(response_data[:status]))
      expect(Config.ml_tfs_config[:fields]).to(eq(%w[group_id category]))
      expect(Config.ml_tfs_config[:threshold]).to(eq('high'))
    end

    it('disable by toggle tfs') do
      (allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
       allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
       fields_arr = %w[group_id category]
       @account.configs.ml_tfs = { eligible_fields: fields_arr, threshold: 'high', enabled: true }
       @account.save
       @account.reload
       patch(:toggle, format: 'json')
       response_data = JSON.parse(response.body).symbolize_keys
       expect(response_data[:msg]).to(eq(I18n.t('admin.ticket_field_suggester.deactivate')))
       @account.reset_feature_from_cache_variable
       expect(@account.configs.ml_tfs[:config][:enabled]).to(eq(false)))
    end

    it('enable by toggle tfs') do
      (allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
       allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
       fields_arr = %w[group_id category]
       allow(Config).to receive(:ml_tfs_config).and_return({ eligible_fields:fields_arr, threshold: 'high', enabled: false })
       @account.configs.ml_tfs = { eligible_fields: fields_arr, threshold: 'high', enabled: false }
       @account.reload
       patch(:toggle, format: 'json')
       response_data = JSON.parse(response.body).symbolize_keys
       expect(response_data[:status]).to(eq(true))
       expect(response_data[:msg]).to(eq(I18n.t('admin.ticket_field_suggester.activate')))
       @account.reset_feature_from_cache_variable
       expect(@account.configs.ml_tfs[:config][:enabled]).to(eq(true)))
    end

    it('throw error for invalid account enable tfs') do
      allow(Account).to receive(:current).and_return(@account)
      @account.features.ml_tfs.destroy
      allow(HashUtil).to(receive(:jwt_decode).and_return(account_id: (Integer)))
      get(:enable, format: 'json')

      @account.reset_feature_from_cache_variable
      expect(@account.features_included?(:ml_tfs)).to(eq(false))
      expect(response.status).to(eq(400))
      response_data = JSON.parse(response.body).symbolize_keys
      expect(response_data[:code]).to(eq('bad_request'))
      expect(response_data[:message]).to(eq('Bad Request'))
    end

    it('fetch fields with tfs enabled') do
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(false)
      fields_arr = %w[group_id category]
      allow(Config).to receive(:ml_tfs_config).and_return({ fields: fields_arr, eligible_fields: fields_arr, threshold: 'high', enabled: true })
      post :save, construct_params({ fields: fields_arr, format: 'json' })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = { 'tfs_enabled' => true, 'fields' => ([{ 'id' => 'group_id', 'name' => 'Group', 'checked' => true, 'disabled' => false, 'message' => '', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55, 'label' => 'Group', 'default_field' => true, 'training_status' => 'completed' }, { 'id' => 'category', 'name' => 'Category', 'checked' => true, 'disabled' => false, 'message' => '', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76, 'label' => 'Category', 'default_field' => true, 'training_status' => 'completed'}]) }
      # Checking the fields alone as we set all fields in hash in eligible fields.
      expect(expected['fields'].all? { |field| response_data['fields'].include?(field) }).to eq(true)
    end

    it('fetch fields with auto ticket impact switch enabled') do
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      allow_any_instance_of(Account).to(receive(:auto_ticket_impact_switch_enabled?).and_return(true))
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(false)
      fields_arr = %w[group_id category impact]
      allow(Config).to receive(:ml_tfs_config).and_return({ fields: fields_arr, eligible_fields: fields_arr, threshold: 'high', enabled: true })
      post :save, construct_params({ fields: fields_arr, format: 'json' })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = {
        'tfs_enabled' => true,
        'fields' => [
          { 'id' => 'group_id', 'name' => 'Group', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Group', 'default_field' => true, 'training_status' => 'completed', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55 },
          { 'id' => 'category', 'name' => 'Category', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Category', 'default_field' => true, 'training_status' => 'completed', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76 },
          { 'id' => 'sub_category', 'name' => 'Sub-Category', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Sub-Category', 'default_field' => true, 'training_status' => nil, 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 33 },
          { 'id' => 'item_category', 'name' => 'Item', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Item', 'default_field' => true, 'training_status' => nil, 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 19 },
          { 'id' => 'urgency', 'name' => 'Urgency', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Urgency', 'default_field' => true, 'training_status' => nil },
          { 'id' => 'priority', 'name' => 'Priority', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Priority', 'default_field' => true, 'training_status' => nil },
          { 'id' => 'impact', 'name' => 'Impact', 'checked' => true, 'disabled' => false, 'message' => 'Autofill for this field will be disabled for tickets with assets if Asset Impact is enabled in its Priority Matrix.', 'label' => 'Impact', 'default_field' => true, 'training_status' => 'completed'}
        ]
      }
      # Checking the fields alone as we set all fields in hash in eligible fields.
      expect(expected['fields'].all? do |field|
        response_data['fields'].any? { |response_field| field <= response_field }
      end).to eq(true)
    end

    it('fetch fields with auto ticket impact switch disabled') do
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(false)
      fields_arr = %w[group_id category impact]
      allow(Config).to receive(:ml_tfs_config).and_return({fields: fields_arr, eligible_fields: fields_arr, threshold: 'high', enabled: true })
      post :save, construct_params({ fields: fields_arr, format: 'json' })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = {
        'tfs_enabled' => true,
        'fields' => [
          { 'id' => 'group_id', 'name' => 'Group', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Group', 'default_field' => true, 'training_status' => 'completed', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55 },
          { 'id' => 'category', 'name' => 'Category', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Category', 'default_field' => true, 'training_status' => 'completed', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76 },
          { 'id' => 'sub_category', 'name' => 'Sub-Category', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Sub-Category', 'default_field' => true, 'training_status' => nil, 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 33 },
          { 'id' => 'item_category', 'name' => 'Item', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Item', 'default_field' => true, 'training_status' => nil, 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 19 },
          { 'id' => 'urgency', 'name' => 'Urgency', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Urgency', 'default_field' => true, 'training_status' => nil },
          { 'id' => 'priority', 'name' => 'Priority', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Priority', 'default_field' => true, 'training_status' => nil },
          { 'id' => 'impact', 'name' => 'Impact', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Impact', 'default_field' => true, 'training_status' => 'completed' }
        ]
      }
      # Checking the fields alone as we set all fields in hash in eligible fields.
      expect(expected['fields'].all? do |field|
        response_data['fields'].any? { |response_field| field <= response_field }
      end).to eq(true)
    end

    it('fetch fields with tfs disabled') do
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(false)
      fields_arr = %w[group_id category]
      allow(Config).to receive(:ml_tfs_config).and_return({ eligible_fields: fields_arr, threshold: 'high', enabled: false })
      post :save, construct_params({ fields: fields_arr, format: 'json' })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = { 'tfs_enabled' => false, 'fields' => ([{ 'id' => 'group_id', 'name' => 'Group', 'checked' => true, 'disabled' => false, 'message' => '', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55, 'label' => 'Group', 'default_field' => true, 'training_status' => 'completed' }, { 'id' => 'category', 'name' => 'Category', 'checked' => true, 'disabled' => false, 'message' => '', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76, 'label' => 'Category', 'default_field' => true, 'training_status' => 'completed' }]) }
      # Checking the fields alone as we set all fields in hash in eligible fields.
      expect(expected['fields'].all? { |field| response_data['fields'].include?(field) }).to eq(true)
    end

    it('fetch fields for priority urgency impact with priority matrix enabled') do
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(true))
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(PriorityMatrix).to(receive(:enabled?).and_return(true))
      allow_any_instance_of(Account).to(receive(:mee_tfs_custom_fields?)).and_return(false)
      fields_arr = %w[group_id category priority urgency impact]
      allow(Config).to receive(:ml_tfs_config).and_return({ eligible_fields: fields_arr, threshold: 'high', enabled: true })
      post :save, construct_params({ fields: fields_arr, format: 'json' })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = 'Autofill for this field will be disabled for workspaces that use a Priority Matrix.'
      expect(response_data['fields'].find { |field| field['id'] == 'priority' }['message']).to(eq(expected))
    end

    it('disable toggle for ticket') do
      @ticket = create_ticket
      ticket_hash = @ticket.ml_tfs_attributes
      ticket_hash[:toggle_prediction] = true
      @ticket.schema_less_ticket.save(validate: false)
      post :toggle_for_ticket, construct_params({ display_id: @ticket.display_id, state: true, format: 'json' })
      @ticket.reload
      ticket_hash = @ticket.ml_tfs_attributes
      expect(ticket_hash[:toggle_prediction]).to(be_nil)
      expect(response.status).to(eq(200))
    end

    it('enable toggle for ticket') do
      @ticket = create_ticket
      ticket_hash = @ticket.ml_tfs_attributes
      ticket_hash.delete(:toggle_prediction)
      @ticket.schema_less_ticket.save(validate: false)
      @ticket.reload
      post :toggle_for_ticket, construct_params({ display_id: @ticket.display_id, state: true, format: 'json' })
      @ticket.reload
      ticket_hash = @ticket.ml_tfs_attributes
      expect(ticket_hash[:toggle_prediction]).to(eq(true))
      expect(response.status).to(eq(200))
    end

    it('fetch fields for priority urgency impact without forest plan') do
      fields_arr = %w[group_id category priority urgency impact]
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(false)
      @account.configs.ml_tfs = { eligible_fields: fields_arr, threshold: 'high', enabled: true }
      @account.save
      @account.reload
      allow_any_instance_of(Subscription).to(receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:blossom]))
      post :save, construct_params({ fields: fields_arr, format: 'json' })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = { 'tfs_enabled' => true, 'fields' => ([{ 'id' => 'group_id', 'name' => 'Group', 'checked' => true, 'disabled' => false, 'message' => '', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55, 'label' => 'Group', 'default_field' => true, 'training_status' => 'completed' }, { 'id' => 'category', 'name' => 'Category', 'checked' => true, 'disabled' => false, 'message' => '', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76, 'label' => 'Category', 'default_field' => true, 'training_status' => 'completed' }]) }
      # Checking the fields alone as we set all fields in hash in eligible fields.
      expect(expected['fields'].all? { |field| response_data['fields'].include?(field) }).to eq(true)
    end

    it('fetch fields if config is nil') do
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      @account.configs.ml_tfs = nil
      @account.reload
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = { 'tfs_enabled' => false, 'fields' => ([]) }
      expect(response_data).to(eq(expected))
    end

    it('throw error change field status with field not present in eligible fileds') do
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      fields_arr = %w[group_id category]
      allow(Config).to receive(:ml_tfs_config).and_return({ eligible_fields: fields_arr, threshold: 'high', enabled: true })
      put :change_field_status, construct_params({ field: 'random_field', checked: false, format: 'json' })
      JSON.parse(response.body).symbolize_keys
      expect(response.status).to(eq(400))
    end

    it('change field status to disable') do
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(false)
      # Initial Config setup
      initial_fields = %w[group_id category]
      updated_fields = %w[category] # Simulate change_field_status removing 'group_id'

      allow(Config).to receive(:ml_tfs_config) do
        # Conditionally return different data depending on the context
        if @called_from_change_field_status
          { fields: initial_fields, eligible_fields: initial_fields, threshold: 'high', enabled: true }
        else
          { fields: updated_fields, eligible_fields: initial_fields, threshold: 'high', enabled: true }
        end
      end

      # Simulate change_field_status behavior
      @called_from_change_field_status = true
      put :change_field_status, construct_params({ field: 'group_id', checked: false, format: 'json' })

      # Simulate fetch_fields behavior
      @called_from_change_field_status = false
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = { 'tfs_enabled' => true, 'fields' => ([{ 'id' => 'group_id', 'name' => 'Group', 'checked' => false, 'disabled' => false, 'message' => '', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55, 'label' => 'Group', 'default_field' => true, 'training_status' => nil }, { 'id' => 'category', 'name' => 'Category', 'checked' => true, 'disabled' => false, 'message' => '', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76, 'label' => 'Category', 'default_field' => true, 'training_status' => 'completed' }]) }
      # Checking the fields alone as we set all fields in hash in eligible fields.
      expect(expected['fields'].all? { |field| response_data['fields'].include?(field) }).to eq(true)
    end

    it('change field status to enable') do
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(false)
      initial_fields = %w[]
      updated_fields = %w[group_id] # Simulate change_field_status removing 'group_id'

      allow(Config).to receive(:ml_tfs_config) do
        # Conditionally return different data depending on the context
        if @called_from_change_field_status
          { fields: initial_fields, eligible_fields: initial_fields, threshold: 'high', enabled: true }
        else
          { fields: updated_fields, eligible_fields: initial_fields, threshold: 'high', enabled: true }
        end
      end
      @called_from_change_field_status = true
      put :change_field_status, construct_params({ field: 'group_id', checked: true, format: 'json' })
      @called_from_change_field_status = false
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = { 'tfs_enabled' => true, 'fields' => ([{ 'id' => 'group_id', 'name' => 'Group', 'checked' => true, 'disabled' => false, 'message' => '', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55, 'label' => 'Group', 'default_field' => true, 'training_status' => 'completed' }, { 'id' => 'category', 'name' => 'Category', 'checked' => false, 'disabled' => false, 'message' => '', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76, 'label' => 'Category', 'default_field' => true, 'training_status' => nil }]) }
      # Checking the fields alone as we set all fields in hash in eligible fields.
      expect(expected['fields'].all? { |field| response_data['fields'].include?(field) }).to eq(true)
    end

    it('change field status failed') do
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(false)
      mock_config = double('MockConfig')
      allow(mock_config).to receive(:[]).with(:enabled).and_return(true)
      allow(mock_config).to receive(:merge).with(hash_including(:fields)).and_return(false)
      allow_any_instance_of(described_class).to receive(:fields_to_enable).and_return([])
      allow(Config).to receive(:ml_tfs_config).and_return(mock_config)
      allow(Config).to receive(:ml_tfs=).with(anything).and_return(false)
      put :change_field_status, construct_params({ field: 'group_id', checked: true, format: 'json' })
      expect(response.status).to(eq(204))
    end

    it('fetch fields with all fields accuracy') do
      fields_arr = %w[group_id category]
      allow_any_instance_of(Subscription).to(receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:forestfeb2018]))
      allow(Config).to receive(:ml_tfs_config).and_return({ eligible_fields: fields_arr, threshold: 'high', enabled: true })
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(false)
      post :save, construct_params({ fields: fields_arr, format: 'json' })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = { 'tfs_enabled' => true, 'fields' => ([{ 'id' => 'group_id', 'name' => 'Group', 'checked' => true, 'disabled' => false, 'message' => '', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55, 'label' => 'Group', 'default_field' => true, 'training_status' => 'completed' }, { 'id' => 'category', 'name' => 'Category', 'checked' => true, 'disabled' => false, 'message' => '', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76, 'label' => 'Category', 'default_field' => true, 'training_status' => 'completed' }]) }
      assert_response(200)
      # Checking the fields alone as we set all fields in hash in eligible fields.
      expect(expected['fields'].all? { |field| response_data['fields'].include?(field) }).to eq(true)
    end

    it('fetch fields with tfs v2 enabled with training statuses') do
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(true)
      trained_data = [
        { name: 'priority', model_trained: true, training_issue: nil },
        { name: 'urgency', model_trained: false, training_issue: 'insufficient_data' },
        { name: 'impact', model_trained: true, training_issue: nil },
        { name: 'group_id', model_trained: false, training_issue: 'insufficient_data' },
        { name: 'category', model_trained: true, training_issue: nil },
        { name: 'sub_category', model_trained: false, training_issue: 'misc_error' },
        { name: 'item_category', model_trained: false, training_issue: 'high_dropdown_values' }
      ].map(&:with_indifferent_access)
      enabled_fields_arr = %w[group_id category]
      allow(Config).to receive(:ml_tfs_config).and_return({ fields: enabled_fields_arr,  trained_data: trained_data, threshold: 'high', enabled: true })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = {
        'tfs_enabled' => true,
        'fields' => [
          { 'id' => 'group_id', 'name' => 'Group', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Group', 'default_field' => true, 'training_status' => 'in_progress', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55 },
          { 'id' => 'category', 'name' => 'Category', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Category', 'default_field' => true, 'training_status' => 'completed', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76 },
          { 'id' => 'sub_category', 'name' => 'Sub-Category', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Sub-Category', 'default_field' => true, 'training_status' => 'in_progress', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 33 },
          { 'id' => 'item_category', 'name' => 'Item', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Item', 'default_field' => true, 'training_status' => 'failed', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 19 },
          { 'id' => 'urgency', 'name' => 'Urgency', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Urgency', 'default_field' => true, 'training_status' => 'in_progress' },
          { 'id' => 'priority', 'name' => 'Priority', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Priority', 'default_field' => true, 'training_status' => 'completed' },
          { 'id' => 'impact', 'name' => 'Impact', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Impact', 'default_field' => true, 'training_status' => 'completed' }
        ]
      }
      # Sort fields by `id` or any consistent attribute
      response_data['fields'] = response_data['fields'].sort_by { |field| field['id'] }
      expected['fields'] = expected['fields'].sort_by { |field| field['id'] }

      expect(response_data).to eq(expected)
    end

    it('fetch only default fields with mee_tfs_custom_fields disabled') do
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      allow_any_instance_of(Account).to(receive(:mee_tfs_custom_fields?)).and_return(false)
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(true)
      trained_data = [
        { name: 'priority', model_trained: true, training_issue: nil },
        { name: 'urgency', model_trained: false, training_issue: 'insufficient_data' },
        { name: 'impact', model_trained: true, training_issue: nil },
        { name: 'group_id', model_trained: false, training_issue: 'insufficient_data' },
        { name: 'category', model_trained: true, training_issue: nil },
        { name: 'sub_category', model_trained: false, training_issue: 'misc_error' },
        { name: 'item_category', model_trained: false, training_issue: 'high_dropdown_values' },
        { name: 'custom_field1', model_trained: false, training_issue: 'insufficient_data' }
      ].map(&:with_indifferent_access)
      enabled_fields_arr = %w[group_id category custom_field1]
      allow(Config).to receive(:ml_tfs_config).and_return({ fields: enabled_fields_arr,  trained_data: trained_data, threshold: 'high', enabled: true })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = {
        'tfs_enabled' => true,
        'fields' => [
          { 'id' => 'group_id', 'name' => 'Group', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Group', 'default_field' => true, 'training_status' => 'in_progress', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55 },
          { 'id' => 'category', 'name' => 'Category', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Category', 'default_field' => true, 'training_status' => 'completed', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76 },
          { 'id' => 'sub_category', 'name' => 'Sub-Category', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Sub-Category', 'default_field' => true, 'training_status' => 'in_progress', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 33 },
          { 'id' => 'item_category', 'name' => 'Item', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Item', 'default_field' => true, 'training_status' => 'failed', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 19 },
          { 'id' => 'urgency', 'name' => 'Urgency', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Urgency', 'default_field' => true, 'training_status' => 'in_progress' },
          { 'id' => 'priority', 'name' => 'Priority', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Priority', 'default_field' => true, 'training_status' => 'completed' },
          { 'id' => 'impact', 'name' => 'Impact', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Impact', 'default_field' => true, 'training_status' => 'completed' }
        ]
      }
      # Sort fields by `id` or any consistent attribute
      response_data['fields'] = response_data['fields'].sort_by { |field| field['id'] }
      expected['fields'] = expected['fields'].sort_by { |field| field['id'] }

      expect(response_data).to eq(expected)
    end

    it('get training_status of enabled fields in TFS V1 as completed if TFS V2 backend flag is not enabled') do
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(false)
      enabled_fields_arr = %w[group_id category]
      allow(Config).to receive(:ml_tfs_config).and_return({ fields: enabled_fields_arr, threshold: 'high', enabled: true })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = {
        'tfs_enabled' => true,
        'fields' => [
          { 'id' => 'group_id', 'name' => 'Group', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Group', 'default_field' => true, 'training_status' => 'completed', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55 },
          { 'id' => 'category', 'name' => 'Category', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Category', 'default_field' => true, 'training_status' => 'completed', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76 },
          { 'id' => 'sub_category', 'name' => 'Sub-Category', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Sub-Category', 'default_field' => true, 'training_status' => nil, 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 33 },
          { 'id' => 'item_category', 'name' => 'Item', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Item', 'default_field' => true, 'training_status' => nil, 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 19 },
          { 'id' => 'urgency', 'name' => 'Urgency', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Urgency', 'default_field' => true, 'training_status' => nil },
          { 'id' => 'priority', 'name' => 'Priority', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Priority', 'default_field' => true, 'training_status' => nil },
          { 'id' => 'impact', 'name' => 'Impact', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Impact', 'default_field' => true, 'training_status' => nil }
        ]
      }
      # Sort fields by `id` or any consistent attribute
      response_data['fields'] = response_data['fields'].sort_by { |field| field['id'] }
      expected['fields'] = expected['fields'].sort_by { |field| field['id'] }

      expect(response_data).to eq(expected)
    end

    it('fetch custom fields in disabled and enabled state with training status as nil') do
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_custom_fields?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      BaseRedis.set_key(Redis::RedisKeys::TFS_CUSTOM_FIELD_LIMIT, '25')
      # Mocking custom dropdown fields
      mock_custom_dropdown_fields = [
        OpenStruct.new(name: 'custom_dropdown1_1', field_options: { 'section' => false }, field_type: 'custom_dropdown', tfs_field_name: 'custom_dropdown1', translated_label_in_portal: 'Custom Dropdown 1', default?: false),
        OpenStruct.new(name: 'custom_dropdown2_1', field_options: { 'section' => false }, field_type: 'custom_dropdown', tfs_field_name: 'custom_dropdown2', translated_label_in_portal: 'Custom Dropdown 2', default?: false),
        OpenStruct.new(name: 'nested_field1_1', field_options: { 'section' => false }, field_type: 'nested_field', tfs_field_name: 'nested_field1', translated_label_in_portal: 'Nested Field 1', default?: false),
        OpenStruct.new(name: 'nested_field2_1', field_options: { 'section' => false }, field_type: 'nested_field', tfs_field_name: 'nested_field2', translated_label_in_portal: 'Nested Field 2', default?: false)
      ]

      ticket_fields = [
        OpenStruct.new(name: 'group', tfs_field_name: 'group', translated_label_in_portal: 'Group', default?: true),
        OpenStruct.new(name: 'category', tfs_field_name: 'category', translated_label_in_portal: 'Category', default?: true),
        OpenStruct.new(name: 'urgency', tfs_field_name: 'urgency', translated_label_in_portal: 'Urgency', default?: true),
        OpenStruct.new(name: 'priority', tfs_field_name: 'priority', translated_label_in_portal: 'Priority', default?: true),
        OpenStruct.new(name: 'impact', tfs_field_name: 'impact', translated_label_in_portal: 'Impact', default?: true)
      ]

      nested_ticket_fields = [
        OpenStruct.new(name: 'sub_category', tfs_field_name: 'sub_category', translated_label_in_portal: 'Sub-Category', default?: true),
        OpenStruct.new(name: 'item_category', tfs_field_name: 'item_category', translated_label_in_portal: 'Item', default?: true)
      ]

      ticket_fields_mock = double('TicketFieldsRelation')

      allow(ticket_fields_mock).to receive(:where).with(name: %i[group category sub_category item_category urgency priority impact]).and_return(ticket_fields)

      allow(ticket_fields_mock).to receive(:index_by).and_return(
        ticket_fields.index_by(&:api_name)
        )

      nested_ticket_fields_double = double('NestedTicketFields')
      allow_any_instance_of(Account).to receive(:nested_ticket_fields).and_return(nested_ticket_fields_double)
      allow(nested_ticket_fields_double).to receive(:joins).and_return(nested_ticket_fields)
      allow(nested_ticket_fields).to receive(:where).and_return(nested_ticket_fields)

      mock_custom_dropdown_fields.each do |field|
        allow(field).to receive(:tfs_field_name).and_return(field.tfs_field_name)
      end

      allow_any_instance_of(Account).to receive(:nested_ticket_fields).and_return(nested_ticket_fields_double)
      allow_any_instance_of(Account).to receive(:workspaces_from_cache_by_display_ids).and_return(
        Workspace::PRIMARY_WORKSPACE_DISPLAY_ID => OpenStruct.new(
          all_ticket_fields_from_cache: mock_custom_dropdown_fields
          )
        )

      # Stubbing the method chain
      allow_any_instance_of(Account).to receive_message_chain(
        :workspaces_from_cache_by_display_ids,
        :[],
        :all_ticket_fields_from_cache
        ).and_return(mock_custom_dropdown_fields)
      trained_data = [
        { name: 'priority', model_trained: true, training_issue: nil },
        { name: 'urgency', model_trained: false, training_issue: 'insufficient_data' },
        { name: 'impact', model_trained: true, training_issue: nil },
        { name: 'group_id', model_trained: false, training_issue: 'insufficient_data' },
        { name: 'category', model_trained: true, training_issue: nil },
        { name: 'sub_category', model_trained: false, training_issue: 'misc_error' },
        { name: 'item_category', model_trained: false, training_issue: 'high_dropdown_values' }
      ]
      eligible_fields_arr = %w[group_id category urgency sub_category item_category priority impact custom_dropdown1 custom_dropdown2 nested_field1 nested_field2]
      enabled_fields_arr = %w[group_id category urgency custom_dropdown1 nested_field1]
      allow(Config).to receive(:ml_tfs_config).and_return({ fields: enabled_fields_arr, trained_data: trained_data, eligible_fields: eligible_fields_arr, threshold: 'high', enabled: true })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = {
        'tfs_enabled' => true,
        'custom_fields_limit' => 25,
        'fields' => [
          { 'id' => 'group_id', 'name' => 'Group', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Group', 'default_field' => true, 'training_status' => 'in_progress', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55 },
          { 'id' => 'category', 'name' => 'Category', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Category', 'default_field' => true, 'training_status' => 'completed', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76 },
          { 'id' => 'sub_category', 'name' => 'Sub-Category', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Sub-Category', 'default_field' => true, 'training_status' => 'in_progress', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 33 },
          { 'id' => 'item_category', 'name' => 'Item', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Item', 'default_field' => true, 'training_status' => 'failed', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 19 },
          { 'id' => 'urgency', 'name' => 'Urgency', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Urgency', 'default_field' => true, 'training_status' => 'in_progress' },
          { 'id' => 'priority', 'name' => 'Priority', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Priority', 'default_field' => true, 'training_status' => 'completed' },
          { 'id' => 'impact', 'name' => 'Impact', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Impact', 'default_field' => true, 'training_status' => 'completed' },
          { 'id' => 'custom_dropdown1', 'name' => 'Custom Dropdown 1', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Custom Dropdown 1', 'default_field' => false, 'training_status' => nil },
          { 'id' => 'custom_dropdown2', 'name' => 'Custom Dropdown 2', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Custom Dropdown 2', 'default_field' => false, 'training_status' => nil },
          { 'id' => 'nested_field1', 'name' => 'Nested Field 1', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Nested Field 1', 'default_field' => false, 'training_status' => nil },
          { 'id' => 'nested_field2', 'name' => 'Nested Field 2', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Nested Field 2', 'default_field' => false, 'training_status' => nil }
        ]
      }
      # Sort fields by `id` or any consistent attribute
      response_data['fields'] = response_data['fields'].sort_by { |field| field['id'] }
      expected['fields'] = expected['fields'].sort_by { |field| field['id'] }

      expect(response_data).to eq(expected)
    end

    it('fetch fields with tfs v2 and custom fields enabled with training statuses for single workspace') do
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_custom_fields?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      BaseRedis.set_key(Redis::RedisKeys::TFS_CUSTOM_FIELD_LIMIT, '25')
      # Mocking custom dropdown fields
      mock_custom_dropdown_fields = [
        OpenStruct.new(name: 'custom_dropdown1_1', field_options: { 'section' => false }, field_type: 'custom_dropdown', tfs_field_name: 'custom_dropdown1', translated_label_in_portal: 'Custom Dropdown 1', default?: false),
        OpenStruct.new(name: 'custom_dropdown2_1', field_options: { 'section' => true }, field_type: 'custom_dropdown', tfs_field_name: 'custom_dropdown2', translated_label_in_portal: 'Custom Dropdown 2', default?: false),
        OpenStruct.new(name: 'nested_field1_1', field_options: { 'section' => false }, field_type: 'nested_field', tfs_field_name: 'nested_field1', translated_label_in_portal: 'Nested Field 1', default?: false),
        OpenStruct.new(name: 'nested_field2_1', field_options: { 'section' => true }, field_type: 'nested_field', tfs_field_name: 'nested_field2', translated_label_in_portal: 'Nested Field 2', default?: false)
      ]

      ticket_fields = [
        OpenStruct.new(name: 'group', tfs_field_name: 'group', translated_label_in_portal: 'Group', default?: true),
        OpenStruct.new(name: 'category', tfs_field_name: 'category', translated_label_in_portal: 'Category', default?: true),
        OpenStruct.new(name: 'urgency', tfs_field_name: 'urgency', translated_label_in_portal: 'Urgency', default?: true),
        OpenStruct.new(name: 'priority', tfs_field_name: 'priority', translated_label_in_portal: 'Priority', default?: true),
        OpenStruct.new(name: 'impact', tfs_field_name: 'impact', translated_label_in_portal: 'Impact', default?: true)
      ]

      nested_ticket_fields = [
        OpenStruct.new(name: 'sub_category', tfs_field_name: 'sub_category', translated_label_in_portal: 'Sub-Category', default?: true),
        OpenStruct.new(name: 'item_category', tfs_field_name: 'item_category', translated_label_in_portal: 'Item', default?: true)
      ]

      ticket_fields_mock = double('TicketFieldsRelation')

      allow(ticket_fields_mock).to receive(:where).with(name: %i[group category sub_category item_category urgency priority impact]).and_return(ticket_fields)

      allow(ticket_fields_mock).to receive(:index_by).and_return(
        ticket_fields.index_by(&:api_name)
        )

      nested_ticket_fields_double = double('NestedTicketFields')
      allow_any_instance_of(Account).to receive(:nested_ticket_fields).and_return(nested_ticket_fields_double)
      allow(nested_ticket_fields_double).to receive(:joins).and_return(nested_ticket_fields)
      allow(nested_ticket_fields).to receive(:where).and_return(nested_ticket_fields)

      mock_custom_dropdown_fields.each do |field|
        allow(field).to receive(:tfs_field_name).and_return(field.tfs_field_name)
      end

      allow_any_instance_of(Account).to receive(:nested_ticket_fields).and_return(nested_ticket_fields_double)
      allow_any_instance_of(Account).to receive(:workspaces_from_cache_by_display_ids).and_return(
        Workspace::PRIMARY_WORKSPACE_DISPLAY_ID => OpenStruct.new(
          all_ticket_fields_from_cache: mock_custom_dropdown_fields
          )
        )

      # Stubbing the method chain
      allow_any_instance_of(Account).to receive_message_chain(
        :workspaces_from_cache_by_display_ids,
        :[],
        :all_ticket_fields_from_cache
        ).and_return(mock_custom_dropdown_fields)
      trained_data = [
        { name: 'priority', model_trained: true, training_issue: nil },
        { name: 'urgency', model_trained: false, training_issue: 'insufficient_data' },
        { name: 'impact', model_trained: true, training_issue: nil },
        { name: 'group_id', model_trained: false, training_issue: 'insufficient_data' },
        { name: 'category', model_trained: true, training_issue: nil },
        { name: 'sub_category', model_trained: false, training_issue: 'misc_error' },
        { name: 'item_category', model_trained: false, training_issue: 'high_dropdown_values' },
        { name: 'custom_dropdown1', model_trained: true, training_issue: nil },
        { name: 'custom_dropdown2', model_trained: false, training_issue: 'insufficient_data' },
        { name: 'nested_field1', model_trained: true, training_issue: nil },
        { name: 'nested_field2', model_trained: false, training_issue: 'insufficient_data' }
      ]
      eligible_fields_arr = %w[group_id category urgency sub_category item_category priority impact custom_dropdown1 nested_field1]
      enabled_fields_arr = %w[group_id category urgency custom_dropdown1 nested_field1]
      allow(Config).to receive(:ml_tfs_config).and_return({ fields: enabled_fields_arr, trained_data: trained_data, eligible_fields: eligible_fields_arr, threshold: 'high', enabled: true })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = {
        'tfs_enabled' => true,
        'custom_fields_limit' => 25,
        'fields' => [
          { 'id' => 'group_id', 'name' => 'Group', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Group', 'default_field' => true, 'training_status' => 'in_progress', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55 },
          { 'id' => 'category', 'name' => 'Category', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Category', 'default_field' => true, 'training_status' => 'completed', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76 },
          { 'id' => 'sub_category', 'name' => 'Sub-Category', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Sub-Category', 'default_field' => true, 'training_status' => 'in_progress', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 33 },
          { 'id' => 'item_category', 'name' => 'Item', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Item', 'default_field' => true, 'training_status' => 'failed', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 19 },
          { 'id' => 'urgency', 'name' => 'Urgency', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Urgency', 'default_field' => true, 'training_status' => 'in_progress' },
          { 'id' => 'priority', 'name' => 'Priority', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Priority', 'default_field' => true, 'training_status' => 'completed' },
          { 'id' => 'impact', 'name' => 'Impact', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Impact', 'default_field' => true, 'training_status' => 'completed' },
          { 'id' => 'custom_dropdown1', 'name' => 'Custom Dropdown 1', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Custom Dropdown 1', 'default_field' => false, 'training_status' => 'completed' },
          { 'id' => 'nested_field1', 'name' => 'Nested Field 1', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Nested Field 1', 'default_field' => false, 'training_status' => 'completed' }
        ]
      }
      response_data['fields'] = response_data['fields'].sort_by { |field| field['id'] }
      expected['fields'] = expected['fields'].sort_by { |field| field['id'] }

      expect(response_data).to eq(expected)
    end

    it('fetch fields with tfs v2 and custom fields enabled with training statuses for multi workspace') do
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:multi_workspace_mode?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_custom_fields?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:mee_tfs_v2_erm?)).and_return(true)
      allow_any_instance_of(Account).to receive(:global_workspace_from_cache).and_return(@global_ws)
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      BaseRedis.set_key(Redis::RedisKeys::TFS_CUSTOM_FIELD_LIMIT, '25')
      # Mocking custom dropdown fields
      mock_custom_dropdown_fields = [
        OpenStruct.new(name: 'custom_dropdown1_1', field_options: { 'section' => false }, field_type: 'custom_dropdown', tfs_field_name: 'custom_dropdown1', translated_label_in_portal: 'Custom Dropdown 1', default?: false),
        OpenStruct.new(name: 'custom_dropdown2_1', field_options: { 'section' => true }, field_type: 'custom_dropdown', tfs_field_name: 'custom_dropdown2', translated_label_in_portal: 'Custom Dropdown 2', default?: false),
        OpenStruct.new(name: 'nested_field1_1', field_options: { 'section' => false }, field_type: 'nested_field', tfs_field_name: 'nested_field1', translated_label_in_portal: 'Nested Field 1', default?: false),
        OpenStruct.new(name: 'nested_field2_1', field_options: { 'section' => true }, field_type: 'nested_field', tfs_field_name: 'nested_field2', translated_label_in_portal: 'Nested Field 2', default?: false)
      ]

      ticket_fields = [
        OpenStruct.new(name: 'group', tfs_field_name: 'group', translated_label_in_portal: 'Group', default?: true),
        OpenStruct.new(name: 'category', tfs_field_name: 'category', translated_label_in_portal: 'Category', default?: true),
        OpenStruct.new(name: 'urgency', tfs_field_name: 'urgency', translated_label_in_portal: 'Urgency', default?: true),
        OpenStruct.new(name: 'priority', tfs_field_name: 'priority', translated_label_in_portal: 'Priority', default?: true),
        OpenStruct.new(name: 'impact', tfs_field_name: 'impact', translated_label_in_portal: 'Impact', default?: true)
      ]

      nested_ticket_fields = [
        OpenStruct.new(name: 'sub_category', tfs_field_name: 'sub_category', translated_label_in_portal: 'Sub-Category', default?: true),
        OpenStruct.new(name: 'item_category', tfs_field_name: 'item_category', translated_label_in_portal: 'Item', default?: true)
      ]

      ticket_fields_mock = double('TicketFieldsRelation')

      allow(ticket_fields_mock).to receive(:where).with(name: %i[group category sub_category item_category urgency priority impact]).and_return(ticket_fields)

      allow(ticket_fields_mock).to receive(:index_by).and_return(
        ticket_fields.index_by(&:api_name)
        )

      nested_ticket_fields_double = double('NestedTicketFields')
      allow_any_instance_of(Account).to receive(:nested_ticket_fields).and_return(nested_ticket_fields_double)
      allow(nested_ticket_fields_double).to receive(:joins).and_return(nested_ticket_fields)
      allow(nested_ticket_fields).to receive(:where).and_return(nested_ticket_fields)

      mock_custom_dropdown_fields.each do |field|
        allow(field).to receive(:tfs_field_name).and_return(field.tfs_field_name)
      end

      allow_any_instance_of(Account).to receive(:nested_ticket_fields).and_return(nested_ticket_fields_double)

      # Stubbing the method chain
      allow_any_instance_of(Account).to receive_message_chain(
        :global_workspace_from_cache,
        :all_ticket_fields_from_cache
        ).and_return(mock_custom_dropdown_fields)
      trained_data = [
        { name: 'priority', model_trained: true, training_issue: nil },
        { name: 'urgency', model_trained: false, training_issue: 'insufficient_data' },
        { name: 'impact', model_trained: true, training_issue: nil },
        { name: 'group_id', model_trained: false, training_issue: 'insufficient_data' },
        { name: 'category', model_trained: true, training_issue: nil },
        { name: 'sub_category', model_trained: false, training_issue: 'misc_error' },
        { name: 'item_category', model_trained: false, training_issue: 'high_dropdown_values' },
        { name: 'custom_dropdown1', model_trained: true, training_issue: nil },
        { name: 'custom_dropdown2', model_trained: false, training_issue: 'insufficient_data' },
        { name: 'nested_field1', model_trained: true, training_issue: nil },
        { name: 'nested_field2', model_trained: false, training_issue: 'insufficient_data' }
      ]
      eligible_fields_arr = %w[group_id category urgency sub_category item_category priority impact custom_dropdown1 nested_field1]
      enabled_fields_arr = %w[group_id category urgency custom_dropdown1 nested_field1]
      allow(Config).to receive(:ml_tfs_config).and_return({ fields: enabled_fields_arr, trained_data: trained_data, eligible_fields: eligible_fields_arr, threshold: 'high', enabled: true })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)
      expected = {
        'tfs_enabled' => true,
        'custom_fields_limit' => 25,
        'fields' => [
          { 'id' => 'group_id', 'name' => 'Group', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Group', 'default_field' => true, 'training_status' => 'in_progress', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 55 },
          { 'id' => 'category', 'name' => 'Category', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Category', 'default_field' => true, 'training_status' => 'completed', 'current_confidence' => 75, 'prediction_accuracy' => nil, 'feedback_accuracy' => 76 },
          { 'id' => 'sub_category', 'name' => 'Sub-Category', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Sub-Category', 'default_field' => true, 'training_status' => 'in_progress', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 33 },
          { 'id' => 'item_category', 'name' => 'Item', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Item', 'default_field' => true, 'training_status' => 'failed', 'current_confidence' => 80, 'prediction_accuracy' => nil, 'feedback_accuracy' => 19 },
          { 'id' => 'urgency', 'name' => 'Urgency', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Urgency', 'default_field' => true, 'training_status' => 'in_progress' },
          { 'id' => 'priority', 'name' => 'Priority', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Priority', 'default_field' => true, 'training_status' => 'completed' },
          { 'id' => 'impact', 'name' => 'Impact', 'checked' => false, 'disabled' => false, 'message' => '', 'label' => 'Impact', 'default_field' => true, 'training_status' => 'completed' },
          { 'id' => 'custom_dropdown1', 'name' => 'Custom Dropdown 1', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Custom Dropdown 1', 'default_field' => false, 'training_status' => 'completed' },
          { 'id' => 'nested_field1', 'name' => 'Nested Field 1', 'checked' => true, 'disabled' => false, 'message' => '', 'label' => 'Nested Field 1', 'default_field' => false, 'training_status' => 'completed' }
        ]
      }
      response_data['fields'] = response_data['fields'].sort_by { |field| field['id'] }
      expected['fields'] = expected['fields'].sort_by { |field| field['id'] }

      expect(response_data).to eq(expected)
    end

    context 'when params are invalid' do
      it 'renders invalid_params response if field is not eligible' do
        eligible_fields_arr = %w[priority impact urgency]
        enabled_fields_arr = %w[priority impact]
        allow(Config).to receive(:ml_tfs_config).and_return({ fields: enabled_fields_arr, eligible_fields: eligible_fields_arr, threshold: 'high', enabled: true })
        put :change_field_status, params: { field: 'non_eligible_field', checked: true }
        expect(response.status).to eq(400)
        expect(JSON.parse(response.body)['status']).to eq('Error Invalid Fields/Threshold values sent')
      end
    end

    it 'responds with bad_request' do
      allow(Config).to receive(:ml_tfs_config).and_return({ enabled: false })

      post :change_field_status, params: { field: 'priority', checked: true }, format: :json

      expect(response).to have_http_status(:bad_request)
    end

    it 'renders error status' do
      allow(Config).to receive(:ml_tfs_config).and_return({ enabled: true, fields: [] })
      allow_any_instance_of(described_class).to receive(:all_fields_by_name).and_return({})

      # Simulate fields_to_enable causing a failure
      allow_any_instance_of(described_class).to receive(:fields_to_enable).and_return(nil)

      # Simulate Config.ml_tfs= returning false
      allow(Config).to receive(:ml_tfs=).and_return(false)

      post :change_field_status, params: { field: 'priority', checked: true }, format: :json

      expect(response).to have_http_status(:bad_request)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['status']).to eq(I18n.t('admin.ticket_field_suggester.invalid_params'))
    end

    it 'renders success status when Config.ml_tfs assignment succeeds' do
      # Mock Config.ml_tfs_config
      allow(Config).to receive(:ml_tfs_config).and_return({
        enabled: true,
        fields: %w[group category],
        eligible_fields: %w[group category priority],
      })

      # Mock all_fields_by_name
      allow_any_instance_of(described_class).to receive(:all_fields_by_name).and_return({
        'priority' => OpenStruct.new(
          tfs_field_name: 'priority',
          nested_fields: []
          )
      })

      # Stub Config.ml_tfs assignment
      allow(Config).to receive(:ml_tfs=).and_return(true)

      # Simulate the request
      post :change_field_status, params: { field: 'priority', checked: true }, format: :json

      # Assertions
      expect(response).to have_http_status(:ok)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['status']).to eq(I18n.t('admin.ticket_field_suggester.status.success'))
    end

    it 'calls TicketFieldSuggesterHelper when tfs_unification? and ml_tfs save succeeds' do
      field_row = OpenStruct.new(
        id: 42,
        name: 'priority',
        field_type: 'default_priority',
        nested_ticket_fields: []
      )
      # Controller passes nested_fields: field.nested_ticket_fields.presence — [].presence is nil
      allow(Config).to receive(:ml_tfs_config).and_return({
        enabled: true,
        fields: %w[group category],
        eligible_fields: %w[group category priority]
      })
      allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(true)
      allow_any_instance_of(described_class).to receive(:all_fields_by_name).and_return({
        'priority' => field_row
      })
      allow(Config).to receive(:ml_tfs=).and_return(true)
      expect_any_instance_of(Freddy::Central::TicketFieldSuggesterHelper).to receive(:push_tfs_field_update_event).with(
        id: 42,
        name: 'priority',
        field_type: 'default_priority',
        enabled: true,
        nested_fields: nil
      )

      post :change_field_status, params: { field: 'priority', checked: true }, format: :json

      expect(response).to have_http_status(:ok)
    end

    context 'when mee_tfs_v2_ui_erm is enabled' do
      before do
        allow(Account.current).to receive(:mee_tfs_v2_ui_erm?).and_return(true)
        # Mock Config.ml_tfs_config
        allow(Config).to receive(:ml_tfs_config).and_return({ fields: current_fields })
        # Mock all_fields_by_name to return the desired field
        allow_any_instance_of(described_class).to receive(:all_fields_by_name).and_return({ 'priority' => field })
        allow_any_instance_of(described_class).to receive(:params).and_return({ field: 'priority', checked: true })
        # allow(nested_fields).to receive(:tfs_field_name).and_return(nested_fields.map(&:name))
      end

      it 'returns tfs_field_name and nested fields' do
        controller = described_class.new
        result = controller.send(:fields_to_enable)
        expect(result).to match_array(%w[priority urgency field1 field2])
      end
    end

    context 'when mee_tfs_v2_ui_erm is disabled' do
      before do
        allow(Account.current).to receive(:mee_tfs_v2_ui_erm?).and_return(false)
        # Mock Config.ml_tfs_config
        allow(Config).to receive(:ml_tfs_config).and_return({ fields: current_fields })
        # Mock all_fields_by_name to return the desired field
        allow_any_instance_of(described_class).to receive(:all_fields_by_name).and_return({ 'priority' => field })
        allow_any_instance_of(described_class).to receive(:params).and_return({ field: 'priority', checked: true })
        allow(nested_fields).to receive(:pluck).with(:name).and_return(nested_fields.map(&:name))
      end

      it 'returns only tfs_field_name' do
        controller = described_class.new
        result = controller.send(:fields_to_enable)
        expect(result).to match_array(%w[priority field1 field2])
      end
    end

    describe '#default_eligible_fields' do
      it 'queries TFS_DEFAULT_FIELD_NAMES when tfs_unification? is true' do
        allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(true)
        ticket_fields_relation = double('TicketFieldsRelation')
        allow_any_instance_of(Account).to receive(:ticket_fields).and_return(ticket_fields_relation)
        allow(ticket_fields_relation).to receive(:where)
          .with(name: Freddy::CopilotConstants::TFS_DEFAULT_FIELD_NAMES)
          .and_return(ticket_fields_relation)

        controller = described_class.new
        result = controller.send(:default_eligible_fields)

        expect(result).to eq(ticket_fields_relation)
      end
    end

    describe '#push_tfs_field_update_event' do
      it 'returns early without calling helper when field is not found in all_fields_by_name' do
        allow_any_instance_of(described_class).to receive(:all_fields_by_name).and_return({})
        allow_any_instance_of(described_class).to receive(:params).and_return({ field: 'nonexistent' })
        helper = instance_double(Freddy::Central::TicketFieldSuggesterHelper)
        allow(Freddy::Central::TicketFieldSuggesterHelper).to receive(:new).and_return(helper)
        allow(helper).to receive(:push_tfs_field_update_event)

        controller = described_class.new
        controller.send(:push_tfs_field_update_event)

        expect(helper).not_to have_received(:push_tfs_field_update_event)
      end

      it 'passes nested_ticket_fields to helper when field has nested fields' do
        nested = double('NestedField', id: 9, name: 'sub_category', level: 2, ticket_field_id: 5)
        field_row = OpenStruct.new(
          id: 5, name: 'category', field_type: 'default_category',
          nested_ticket_fields: [nested]
        )
        allow_any_instance_of(described_class).to receive(:all_fields_by_name).and_return({ 'category' => field_row })
        allow_any_instance_of(described_class).to receive(:params).and_return({ field: 'category', checked: true })
        helper = instance_double(Freddy::Central::TicketFieldSuggesterHelper)
        allow(Freddy::Central::TicketFieldSuggesterHelper).to receive(:new).and_return(helper)
        allow(helper).to receive(:push_tfs_field_update_event)

        controller = described_class.new
        controller.send(:push_tfs_field_update_event)

        expect(helper).to have_received(:push_tfs_field_update_event).with(
          id: 5,
          name: 'category',
          field_type: 'default_category',
          enabled: true,
          nested_fields: [nested]
        )
      end

      it 'passes nil nested_fields when nested_ticket_fields is nil' do
        field_row = OpenStruct.new(id: 3, name: 'priority', field_type: 'default_priority', nested_ticket_fields: nil)
        allow_any_instance_of(described_class).to receive(:all_fields_by_name).and_return({ 'priority' => field_row })
        allow_any_instance_of(described_class).to receive(:params).and_return({ field: 'priority', checked: false })
        helper = instance_double(Freddy::Central::TicketFieldSuggesterHelper)
        allow(Freddy::Central::TicketFieldSuggesterHelper).to receive(:new).and_return(helper)
        allow(helper).to receive(:push_tfs_field_update_event)

        controller = described_class.new
        controller.send(:push_tfs_field_update_event)

        expect(helper).to have_received(:push_tfs_field_update_event).with(
          id: 3,
          name: 'priority',
          field_type: 'default_priority',
          enabled: false,
          nested_fields: nil
        )
      end
    end

    it('fetch accuracy for all confidence thresholds') do
      allow_any_instance_of(Subscription).to(receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:forestfeb2018]))
      api_response = insight_inspector_silder_tweak_api_response
      stub_request(:post, MlServiceConfig[:ml_tfs][:insight_inspector_silder_tweak_api]).to_return(status: 200, body: api_response.to_json, headers: ({ 'Content-Type' => 'application/json' }))
      get(:fetch_accuracy_for_all_confidence_thresholds, format: 'json', field: 'category'.to_json)
      response_data = response.body
      assert_response(200)
      expect(response_data).to(eq(api_response.to_json))
    end

    it('update confidence for field') do
      allow_any_instance_of(Subscription).to(receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:forestfeb2018]))
      stub_request(:post, MlServiceConfig[:ml_tfs][:insight_feedback_api]).to_return(status: 200, headers: ({ 'Content-Type' => 'application/json' }))
      patch(:update_confidence_for_field, format: 'json', field: 'category'.to_json, confidence: 75)
      assert_response(200)
    end

    it('fetch accuracy for all confidence without feature') do
      allow_any_instance_of(SubscriptionPlan).to(receive(:name).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS[:estatefeb2018]))
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      @account.features.ml_tfs.destroy
      get(:fetch_accuracy_for_all_confidence_thresholds, format: 'json', field: 'category'.to_json)
      assert_response(403)
      @account.features.ml_tfs.create
    end

    it('update confidence for field without feature') do
      allow_any_instance_of(SubscriptionPlan).to(receive(:name).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS[:estatefeb2018]))
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      @account.features.ml_tfs.destroy
      stub_request(:post, MlServiceConfig[:ml_tfs][:insight_feedback_api]).to_return(status: 200, headers: ({ 'Content-Type' => 'application/json' }))
      patch(:update_confidence_for_field, format: 'json', field: 'category'.to_json, confidence: 75)
      assert_response(403)
      @account.features.ml_tfs.create
    end

    it('fetch fields with all fields accuracy 500') do
      fields_arr = %w[group_id category]
      allow_any_instance_of(Subscription).to(receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:forestfeb2018]))
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      @account.configs.ml_tfs = { eligible_fields: fields_arr, threshold: 'high', enabled: true }
      @account.reload
      stub_request(:post, MlServiceConfig[:ml_tfs][:all_fields_insights_api]).to_return(status: 500, body: { code: 'internal_error', message: "We're sorry, but something went wrong." }.to_json, headers: ({ 'Content-Type' => 'application/json' }))
      post :save, construct_params({ fields: fields_arr, format: 'json' })
      get(:fetch_fields, format: 'json')
      assert_response(200)
    end

    it('fetch accuracy for all confidence thresholds 500') do
      allow_any_instance_of(Subscription).to(receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:forestfeb2018]))
      stub_request(:post, MlServiceConfig[:ml_tfs][:insight_inspector_silder_tweak_api]).to_return(status: 500, body: { code: 'internal_error', message: "We're sorry, but something went wrong." }.to_json, headers: ({ 'Content-Type' => 'application/json' }))
      get(:fetch_accuracy_for_all_confidence_thresholds, format: 'json', field: 'category'.to_json)
      assert_response(500)
    end

    it('update confidence for field 500') do
      allow_any_instance_of(Subscription).to(receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:forestfeb2018]))
      stub_request(:post, MlServiceConfig[:ml_tfs][:insight_feedback_api]).to_return(status: 500, body: { code: 'internal_error', message: "We're sorry, but something went wrong." }.to_json, headers: ({ 'Content-Type' => 'application/json' }))
      patch(:update_confidence_for_field, format: 'json', field: 'category'.to_json, confidence: 75)
      assert_response(500)
    end

    it('fetch fields for priority urgency impact with label') do
      changed_label = Faker::Name.name
      fields_arr = %w[group_id category priority urgency impact]
      allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?)).and_return(true)
      allow_any_instance_of(Account).to(receive(:priority_matrix_feature_enabled?).and_return(false))
      allow(Config).to(receive(:ml_tfs_config).and_return({ eligible_fields: fields_arr, threshold: 'high', enabled: true }))

      ticket_fields = [
        OpenStruct.new(name: 'group', tfs_field_name: 'group', translated_label_in_portal: 'Group', default?: true),
        OpenStruct.new(name: 'category', tfs_field_name: 'category', translated_label_in_portal: 'Category', default?: true),
        OpenStruct.new(name: 'urgency', tfs_field_name: 'urgency', translated_label_in_portal: 'Urgency', default?: true),
        OpenStruct.new(name: 'priority', tfs_field_name: 'priority', translated_label_in_portal: changed_label, default?: true), # Apply changed_label here
        OpenStruct.new(name: 'impact', tfs_field_name: 'impact', translated_label_in_portal: 'Impact', default?: true)
      ]

      # Mock ActiveRecord Relation for ticket_fields
      ticket_fields_mock = double('TicketFieldsRelation')
      allow(ticket_fields_mock).to receive(:where).with(name: %i[group category sub_category item_category urgency priority impact]).and_return(ticket_fields)

      # Mock Account's ticket_fields to return the relation
      allow_any_instance_of(Account).to receive(:ticket_fields).and_return(ticket_fields_mock)

      # Mock index_by for all_fields_by_name
      allow(ticket_fields_mock).to receive(:index_by).and_return(ticket_fields.index_by(&:tfs_field_name))

      post :save, construct_params({ fields: fields_arr, format: 'json' })
      get(:fetch_fields, format: 'json')
      response_data = JSON.parse(response.body)

      expect(response_data['fields'].find { |field| field['id'] == 'priority' }['label']).to(eq(changed_label))
    end
    after { nil }
  end
end
