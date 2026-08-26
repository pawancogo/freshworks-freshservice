# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe Dashboard::Widgets::TrendCount do
  include UsersHelper
  include Itil::ApprovalsMicroserviceHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper

  let(:user) { add_new_user(@account) }
  let(:change) { create_change }

  before do
    @account.reload
  end

  describe 'Pending Approvals Dashboard widget' do
    context 'Approvals Microservice Cases' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        Thread.current[:http_user_agent] = 'test user agent'
        user.make_current
      end

      def client_type
        Approvals::V1::Private::Client
      end

      def service_name
        :Private
      end

      def rpc_name
        :ApprovalsCountByScope
      end

      it 'Should render pending approvals count details for ticket and change module' do
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object({ count: 1 }, client_output_class))
        widget_id = 123
        obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{ id: widget_id }] })
        allow(BaseRedis).to receive(:sorted_key_exists).with(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, @account.id).and_return(false)
        response = obj.fetch_approval_details
        expect(response[widget_id.to_s][:count]).to eq(1)
      end

      it 'Should render pending approvals count details for ticket module' do
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object({ count: 1 }, client_output_class))
        widget_id = 123
        obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{ id: widget_id }] })
        allow(BaseRedis).to receive(:sorted_key_exists).with(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, @account.id).and_return(true)
        response = obj.fetch_approval_details
        expect(response[widget_id.to_s][:count]).to eq(1)
      end

      it 'Should render pending approvals count details for ticket and change module when PIR feature flag is true' do
        allow(User.current).to receive(:id).and_return(user.id)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object({ count: 1 }, client_output_class))
        widget_id = 123
        obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{ id: widget_id }] })
        allow(BaseRedis).to receive(:sorted_key_exists).with(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, @account.id).and_return(false)
        response = obj.fetch_approval_details
        expect(response[widget_id.to_s][:count]).to eq(1)
      end

      it 'Should render pending approvals count details for ticket module when PIR feature flag is true' do
        allow(User.current).to receive(:id).and_return(user.id)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object({ count: 1 }, client_output_class))
        widget_id = 123
        obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{ id: widget_id }] })
        allow(BaseRedis).to receive(:sorted_key_exists).with(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, @account.id).and_return(true)
        response = obj.fetch_approval_details
        expect(response[widget_id.to_s][:count]).to eq(1)
      end

      it 'Should render pending approvals when user id is nil' do
        allow(User).to receive(:current).and_return(nil)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object({ count: 1 }, client_output_class))
        widget_id = 123
        obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{ id: widget_id }] })
        allow(BaseRedis).to receive(:sorted_key_exists).with(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, @account.id).and_return(false)
        response = obj.fetch_approval_details
        expect(response[widget_id.to_s][:count]).to eq(1)
      end

      it 'Should render pending approvals count details even when there is an error in microservice' do
        error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Account not found', { 'error_attribute' => 'Account not found' })
        GrpcMock.stub_request(rpc_endpoint).to_raise(error)
        widget_id = 123
        obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{ id: widget_id }] })
        allow(BaseRedis).to receive(:sorted_key_exists).with(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, @account.id).and_return(false)
        response = obj.fetch_approval_details
        expect(response[widget_id.to_s]).to eq(0)
      end
    end

    context 'Approvals Monolith Cases' do
      it 'Should render pending approvals count details for ticket and change module' do
        user.make_current
        create_approval(approvable: change, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        widget_id = 123
        obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{ id: widget_id }] })
        allow(BaseRedis).to receive(:sorted_key_exists).with(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, @account.id).and_return(false)
        response = obj.fetch_approval_details
        expect(response[widget_id.to_s][:count]).to eq(1)
      end

      it 'Should render pending approvals count details for ticket module' do
        user.make_current
        create_approval(approvable: change, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        widget_id = 123
        obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{ id: widget_id }] })
        allow(BaseRedis).to receive(:sorted_key_exists).with(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, @account.id).and_return(true)
        response = obj.fetch_approval_details
        expect(response[widget_id.to_s][:count]).to eq(0)
      end
    end
  end

  describe '#build_ticket_action_hash' do
    include Dashboard::BoardTestHelper
    include TicketFiltersTestHelper

    before do
      user.make_current
    end

    context 'when action_hash is an Array (default filter)' do
      it 'creates filter_params with data_hash key' do
        filter_type = 'unresolved'
        is_barchart = false
        data_val = {}

        obj = Dashboard::Widgets::TrendCount.new(false, { trends: [] })

        allow(obj).to receive(:default_filter?).with(filter_type).and_return(true)
        allow(obj).to receive(:default_filter_data).with(filter_type).and_return([
          { 'condition' => 'status', 'operator' => 'is', 'value' => 2 }
        ])

        mock_scoper = double('DefaultScoper')
        allow(obj).to receive(:default_scoper).and_return(mock_scoper)

        expect(mock_scoper).to receive(:filter_records).with(
          hash_including(params: hash_including(:data_hash))
        ).and_return(double('Relation', count: 5))

        result = obj.send(:build_ticket_action_hash, filter_type, is_barchart, data_val)

        expect(result).to be_an(Array)
        expect(data_val[:unresolved]).to eq(5)
      end
    end

    context 'when action_hash is NOT an Array (custom filter)' do
      it 'creates filter_params with advanced_data_hash key' do
        # Set up custom filter scenario
        custom_filter_id = 123
        filter_type = custom_filter_id.to_s
        is_barchart = false
        data_val = {}

        obj = Dashboard::Widgets::TrendCount.new(false, { trends: [] })

        allow(obj).to receive(:default_filter?).with(filter_type).and_return(false)
        allow(obj).to receive(:custom_filter_data).with(custom_filter_id).and_return({
          'query' => '(status:2)',
          'workspaceId' => nil
        })

        mock_scoper = double('DefaultScoper')
        allow(obj).to receive(:default_scoper).and_return(mock_scoper)

        expect(mock_scoper).to receive(:filter_records).with(
          hash_including(params: hash_including(:advanced_data_hash))
        ).and_return(double('Relation', count: 10))

        result = obj.send(:build_ticket_action_hash, filter_type, is_barchart, data_val)

        expect(result).to be_a(Hash)
        expect(data_val[:"#{custom_filter_id}"]).to eq(10)
      end
    end
  end

  describe 'TrendCountMethods journey filter helpers' do
    let(:trend_count) { Dashboard::Widgets::TrendCount.new(false, { trends: [] }) }

    before do
      @account.reload
      @account.make_current
      user.make_current
    end

    describe '#custom_journey_filter_data' do
      it 'returns [] when no saved filter matches the id' do
        expect(trend_count.send(:custom_journey_filter_data, -1)).to eq([])
      end

      it 'returns normalized data_hash from the saved journey request filter' do
        journey_filter = @account.custom_journey_request_filters.build(
          user: user,
          name: 'Trend coverage journey filter',
          visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], user_id: user.id }
        )
        journey_filter.query_hash = [
          {
            'condition' => 'placeholder_condition',
            'operator' => 'is_in',
            'options' => { 'column_name' => 'condition_from_options' },
            'value' => '["a","b"]'
          },
          {
            'condition' => 'assignee_id',
            'operator' => 'is_in',
            'value' => [{ 'id' => '10' }, { 'id' => '20' }]
          }
        ]
        journey_filter.save!

        result = trend_count.send(:custom_journey_filter_data, journey_filter.id)

        expect(result[0]['condition']).to eq('condition_from_options')
        expect(result[0]['value']).to eq(%w[a b])
        expect(result[1]['condition']).to eq('assignee_id')
        expect(result[1]['value']).to eq(%w[10 20])
      end
    end

    describe '#custom_journey_activity_filter_data' do
      it 'returns [] when no saved filter matches the id' do
        expect(trend_count.send(:custom_journey_activity_filter_data, -1)).to eq([])
      end

      it 'returns normalized data_hash from the saved journey activity filter' do
        activity_filter = ListView::Models::BaseFilter.new(Dashboard::Constants::JOURNEY_ACTIVITY_TYPE)
        activity_filter.account = @account
        activity_filter.user = user
        activity_filter.name = 'Trend coverage activity filter'
        activity_filter.visibility = { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] }
        activity_filter.query_hash = [
          {
            'condition' => 'placeholder_condition',
            'operator' => 'is_in',
            'options' => { 'column_name' => 'activity_column' },
            'value' => '[1,2]'
          }
        ]
        activity_filter.save!

        result = trend_count.send(:custom_journey_activity_filter_data, activity_filter.id)

        expect(result[0]['condition']).to eq('activity_column')
        expect(result[0]['value']).to eq([1, 2])
      end
    end

    describe '#handle_journey_filter_data' do
      it 'mutates filter rows in place (condition, JSON string values, id array values)' do
        filter_data = [
          {
            'condition' => 'old',
            'operator' => 'is_in',
            'options' => { 'column_name' => 'from_options' },
            'value' => '["x"]'
          },
          {
            'condition' => 'owner_id',
            'operator' => 'is_in',
            'value' => [{ 'id' => '3' }]
          }
        ]

        trend_count.send(:handle_journey_filter_data, filter_data)

        expect(filter_data[0]['condition']).to eq('from_options')
        expect(filter_data[0]['value']).to eq(['x'])
        expect(filter_data[1]['value']).to eq(['3'])
      end
    end
  end

  describe 'TrendCountMethods when itsm_task_search? is true' do
    let(:trend_count) { Dashboard::Widgets::TrendCount.new(false, { trends: [] }) }

    before do
      user.make_current
    end

    describe '#filtered_doc_for_category_widget' do
      it 'returns empty hash when itsm_task_search? is true and module is task (get_dropdown_fields is skipped)' do
        allow(Account.current).to receive(:itsm_task_search?).and_return(true)

        filter_type = 'open'
        module_name = 'task'
        module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[:task]
        options = { group_by: 'group', workspace_id: Workspace.current.display_id }
        action_hash = [{ 'condition' => 'status', 'operator' => 'is', 'value' => 1 }]
        data_val = {}

        result = trend_count.send(:filtered_doc_for_category_widget, filter_type, module_name, module_type, options, action_hash, data_val)
        expect(result).to eq({})
      end
    end
  end

  describe 'Dashboard::Widgets::Base (#access?, #onb_ofb_feature_inaccessible?)' do
    # Lightweight Base subclass with fetch_views defined (Base#initialize calls it).
    let(:widget_base) do
      klass = Class.new(Dashboard::Widgets::Base) do
        def fetch_views; end
      end
      klass.new(nil, view_type: 'private')
    end

    before do
      @account.reload
      @account.make_current
      user.make_current
    end

    it 'returns true for a non-ITIL module when feature gates do not apply (continues past line 120)' do
      expect(widget_base.send(:access?, :ticket, 'ticket')).to eq(true)
    end

    it 'returns false from onb_ofb_feature_inaccessible? for modules that are not onboarding/offboarding gated' do
      expect(widget_base.send(:onb_ofb_feature_inaccessible?, :ticket)).to eq(false)
    end

    it 'evaluates ITIL module access via itil_modules and view_* privilege when not feature-inaccessible' do
      allow(Account.current).to receive(:features_included?).with(:itil_modules).and_return(true)
      allow(User.current).to receive(:privilege?).with(:view_changes).and_return(true)

      expect(widget_base.send(:access?, :change, 'change')).to eq(true)
    end

    context 'when onboarding module is gated by employee onboarding feature' do
      it 'returns false from access? and true from onb_ofb_feature_inaccessible? when employee onboarding is off' do
        had_onboarding = Account.current.features_included?(:employee_onboarding)
        Account.current.features.employee_onboarding.destroy if had_onboarding
        Account.current.reload.make_current

        expect(widget_base.send(:access?, :onboarding, 'onboarding')).to eq(false)
        expect(widget_base.send(:onb_ofb_feature_inaccessible?, :onboarding)).to eq(true)
      ensure
        if had_onboarding
          Account.current.reload.features.employee_onboarding.create unless Account.current.features_included?(:employee_onboarding)
        end
        Account.current.reload.make_current
      end
    end

    context 'when offboarding module is gated by offboarding feature' do
      it 'returns false from access? and true from onb_ofb_feature_inaccessible? when offboarding is off' do
        had_offboarding = Account.current.features_included?(:offboarding)
        Account.current.features.offboarding.destroy if had_offboarding
        Account.current.reload.make_current

        expect(widget_base.send(:access?, :offboarding, 'offboarding')).to eq(false)
        expect(widget_base.send(:onb_ofb_feature_inaccessible?, :offboarding)).to eq(true)
      ensure
        if had_offboarding
          Account.current.reload.features.offboarding.create unless Account.current.features_included?(:offboarding)
        end
        Account.current.reload.make_current
      end
    end
  end
end
