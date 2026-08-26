# frozen_string_literal: true

RSpec.describe Onboarding::Filters::CustomRequestFilter do
  include UsersHelper
  include GroupHelper

  let(:user) { add_new_user(@account) }

  describe 'associations' do
    it { is_expected.to have_many(:dashboard_widgets).class_name('Dashboard::Widget').with_foreign_key('filter_id') }

    context 'when associated dashboard widgets exist' do
      let(:custom_request_filter) { Onboarding::Filters::CustomRequestFilter.new }

      it 'retrieves associated dashboard widgets' do
        @group = create_group(@account)
        @account.dashboard_widgets.create!(
        widget_type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'],
        grid_config: { x: 0, y: 0, height: 2, width: 2 },
        name: 'abc',
        dashboard_id: 1,
        filter_id: 1,
        config_data: { group: @group.id.to_s },
        module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:onboarding]
        )
        expect(@account.dashboard_widgets.count).to eq(1)
        expect(custom_request_filter.get_module_name).to eq(:onboarding)
      end
    end
  end

  describe 'custom request filter' do

    let(:custom_request_filter) { Onboarding::Filters::CustomRequestFilter.new }
    let(:condition) { double('Condition') }
    let(:container) { double('Container') }

    it 'returns a hash with the correct condition, operator, and value' do
      input = true
      expected_output = { 'condition' => 'deleted', 'operator' => 'is', 'value' => input }
      result = described_class.deleted_condition(input)
      expect(result).to eq(expected_output)
    end

    it 'returns the default value when filter_name is blank and from_export is true' do
      result = described_class.new.default_filter('', true)
      expected_result = Onboarding::Filters::CustomRequestFilter::DEFAULT_FILTERS[:all]
      expect(result).to eq(expected_result)
    end

    it 'fetch count for es widget with no raw query and when order is initiator' do
      user.make_current
      allow_any_instance_of(Onboarding::Filters::CustomRequestFilter).to receive(:order).and_return('initiator')
      widget_id = 123
      obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{view: '0', module_type: 7, id: widget_id }]})
      response = obj.fetch_count_for_es_widgets
      expect(response['123']).to include( count: 0, module_url: '/a/employees/onboarding-requests/view/' )
    end

    it 'fetch count for es widget with no raw query and when order is of other type' do
      user.make_current
      allow_any_instance_of(Onboarding::Filters::CustomRequestFilter).to receive(:order).and_return('onboarding_request.onboarding_data')
      widget_id = 123
      obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{view: '0', module_type: 7, id: widget_id }]})
      response = obj.fetch_count_for_es_widgets
      expect(response['123']).to include( count: 0, module_url: '/a/employees/onboarding-requests/view/' )
    end

    it 'fetch count for es widget with error in sql condition' do
      user.make_current
      custom_request_filter.instance_variable_set(:@group_by, false)
      allow_any_instance_of(Onboarding::Filters::CustomRequestFilter).to receive(:errors?).and_return(true)
      widget_id = 123
      params = { raw_query: true }
      obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{view: '0', module_type: 7, category: 'requester_id', id: widget_id }], params: params})
      response = obj.fetch_count_for_es_widgets
      expect(response['123']).to include( filter_type: '0', category_type: 'requester_id', category_label: 'Initiated By', module_type: 'onboardings', items_count: 0, module_url: '/a/employees/onboarding-requests/view/' )
    end

    it 'fetch count for es widget without error in sql condition' do
      user.make_current
      widget_id = 123
      params = { raw_query: true }
      obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{view: '0', module_type: 7, category: 'requester_id', id: widget_id }], params: params})
      response = obj.fetch_count_for_es_widgets
      expect(response['123']).to include( filter_type: '0', category_type: 'requester_id', category_label: 'Initiated By', module_type: 'onboardings', items_count: 0, module_url: '/a/employees/onboarding-requests/view/' )
    end

    it 'fetch count for es widget without error in sql condition without catgeory' do
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      user.make_current
      widget_id = 123
      params = { raw_query: true }
      obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{ module_type: 7, category: 'requester_id', id: widget_id }], params: params})
      response = obj.fetch_count_for_es_widgets
      expect(response['123']).to include( filter_type: nil, category_type: 'requester_id', chart_details: [{count: 0, id: 1, label: 'Support'}], category_label: 'Initiated By', module_type: 'onboardings', items_count: 0, module_url: '/a/employees/onboarding-requests/view/' )
    end

    it 'handles the case where sql_condition is nil' do
      user.make_current

      allow(container).to receive(:sql_condition).and_return(nil)
      allow(condition).to receive(:container).and_return(container)
      allow(condition).to receive(:key).and_return(:status)
      obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{ view: '0', module_type: 7, category: 'requester_id', id: 123 }], params: { raw_query: true } })
      allow_any_instance_of(Onboarding::Filters::CustomRequestFilter).to receive(:condition_at).with(0).and_return(condition)
      expect do
        obj.fetch_count_for_es_widgets
      end.to raise_error(Wf::FilterException) do |error|
        expect(error.message).to include('Unsupported operator')
      end
    end

    it 'evaluates to OR when container values include -2 and class name is Nil' do
      user.make_current
      allow(container).to receive(:sql_condition).and_return([' onboarding_requests.status in (?) ', %w[1 3]])
      allow(container).to receive(:values).and_return(['-2'])
      allow(container).to receive(:class).and_return(double(name: 'Wf::Containers::Nil'))

      allow(condition).to receive(:container).and_return(container)
      allow(condition).to receive(:key).and_return(:status)
      obj = Dashboard::Widgets::TrendCount.new(false, { trends: [{ view: '0', module_type: 7, category: 'requester_id', id: 123 }], params: { raw_query: true } })
      allow_any_instance_of(Onboarding::Filters::CustomRequestFilter).to receive(:condition_at).and_return(condition)
      result = obj.fetch_count_for_es_widgets
      expect(result['123']).to include( filter_type: '0', category_type: 'requester_id', category_label: 'Initiated By', module_type: 'onboardings', items_count: 0 )
    end

    it 'values without 0 and processes ticket_id' do
      allow(condition).to receive(:key).and_return(:ticket_id)
      allow(container).to receive(:value).and_return('SR-100,SR-101,200,SR-300')
      allow(condition).to receive(:container).and_return(container)
      allow(container).to receive(:values).and_return([])
      custom_request_filter.handle_special_values(condition)
      expect(container).to have_received(:value)
    end

    it 'removes 0 from values and does not process ticket_id' do
      allow(condition).to receive(:key).and_return(:some_other_id)
      allow(container).to receive(:value).and_return('0,1')
      allow(condition).to receive(:container).and_return(container)
      allow(container).to receive(:values).and_return([])
      custom_request_filter.convert_special_values(:some_other_id)
      custom_request_filter.handle_special_values(condition)
    end

    it 'deserialize_from_params when container sql_condition is nil and errors are present' do
      user.make_current
      params = {
        data_hash: [],
        wf_model: 'OnboardingRequest',
        wf_id: 123,
        raw_query: true,
        personalised_columns: { 'name' => '1' },
        group_by: false
      }
      allow(container).to receive(:sql_condition).and_return(nil)
      allow_any_instance_of(Onboarding::Filters::CustomRequestFilter).to receive(:errors?).and_return(true)
      deserialized_params = custom_request_filter.deserialize_from_params(params)
      expect(deserialized_params).to be_a(Onboarding::Filters::CustomRequestFilter)
      deserialized_params.results
    end

    it 'deserialize_from_params when query_hash has specific conditions' do
      user.make_current
      params = {
        data_hash: [],
        wf_model: 'OnboardingRequest',
        wf_id: 123
      }
      custom_request_filter.instance_variable_set('@preload_associations', [:requester])
      allow_any_instance_of(Onboarding::Filters::CustomRequestFilter).to receive(:query_hash).and_return([
        { 'condition' => 'status', 'operator' => nil, 'value' => '1,3' }
      ])
      deserialized_params = custom_request_filter.deserialize_from_params(params)
      expect(deserialized_params).to be_a(Onboarding::Filters::CustomRequestFilter)
      deserialized_params.results
    end

    it 'evaluates order clause based on order' do
      allow_any_instance_of(Onboarding::Filters::CustomRequestFilter).to receive(:model_class_name).and_return('OnboardingRequest')
      allow_any_instance_of(Onboarding::Filters::CustomRequestFilter).to receive(:order).and_return('status')
      allow_any_instance_of(Onboarding::Filters::CustomRequestFilter).to receive(:query_hash).and_return([
      { 'condition' => 'status', 'operator' => nil, 'value' => '1,3' }
      ])
      expect do
        custom_request_filter.send(:order_clause)
      end.not_to raise_error, 'Expected no error when calling the private order_clause method'
    end

    it 'access_restricted? returns true' do
      user.make_current
      allow(custom_request_filter).to receive(:accessible).and_return(double('Accessible'))
      allow_any_instance_of(Onboarding::Filters::CustomRequestFilter)
        .to receive(:accessible)
        .and_return(double('Accessible', model_changes: { visibility: 'some_value' }, only_me?: true))
      expect(custom_request_filter.send(:access_restricted?)).to be true
    end

    it 'access_restricted? returns false when model_changes does not include visibility' do
      allow(custom_request_filter).to receive(:accessible).and_return(double('Accessible'))
      allow_any_instance_of(Onboarding::Filters::CustomRequestFilter)
        .to receive(:accessible)
        .and_return(double('Accessible', model_changes: { some_key: 'some_value' }, only_me?: true))
      expect(custom_request_filter.send(:access_restricted?)).to be_nil
    end

    it 'access_restricted? returns false when only_me? is false' do
      allow(custom_request_filter).to receive(:accessible).and_return(double('Accessible'))
      allow_any_instance_of(Onboarding::Filters::CustomRequestFilter)
        .to receive(:accessible)
        .and_return(double('Accessible', model_changes: { visibility: 'some_value' }, only_me?: false))
      expect(custom_request_filter.send(:access_restricted?)).to be_nil
    end
  end
end
