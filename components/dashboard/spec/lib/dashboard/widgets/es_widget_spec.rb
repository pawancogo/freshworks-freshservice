# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe Dashboard::Widgets::EsWidget do
  include ApiV2Helper
  include Dashboard::Constants
  include GroupHelper
  include WorkspaceHelper
  include Dashboard::BoardTestHelper
  include Ticket::TicketFieldsTestHelper
  include TicketFiltersTestHelper
  include Itil::ChangeHelper
  include Itil::BoLegoHelper

  before do
    @account.reload
    @agent.make_current
    common_setup
  end

  def common_setup
    @account.add_feature(:custom_dashboard)
    @account.features.team_dashboard.create
    @account.dashboards.destroy_all
    @agent.groups << create_group(@account)
  end

  def update_dashboard_list(dashboard_object)
    (dashboard_list << dashboard_object)
  end

  def dashboard_list
    @dashboard_list ||= []
  end

  describe 'fetch_label' do
    it('should fetch label for tickets module with ticket_filters_v2 enabled') do
      dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["leaderboard"], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], filter_id: nil }])
      default_opts = { module_name: 'ticket', unassigned_fields: %w(custom_dropdown custom_lookup nested_field default_category default_department), unassigned_label: 'No Dropdown' }
      field_options = [1, 2, 3, 4, 'custom_dropdown'] # Dummy first 4 values
      label = described_class.new(dashboard.db_record).send(:fetch_label, -1, field_options, default_opts)
      expect(label).to eq('No Dropdown')
    end

    it('should fetch label for changes module with change_filters_v2 enabled') do
      dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["leaderboard"], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], filter_id: nil }])
      default_opts = { module_name: 'change', unassigned_fields: %w(custom_dropdown custom_lookup nested_field default_category default_department), unassigned_label: 'No Dropdown' }
      field_options = [1, 2, 3, 4, 'custom_dropdown'] # Dummy first 4 values
      label = described_class.new(dashboard.db_record).send(:fetch_label, -1, field_options, default_opts)
      expect(label).to eq('No Dropdown')
    end

    it('should fetch label for problems module') do
      dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["leaderboard"], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], filter_id: nil }])
      default_opts = { module_name: 'problem', unassigned_fields: %w(custom_dropdown custom_lookup nested_field default_category default_department), unassigned_label: 'No Dropdown' }
      field_options = [1, 2, {}, 4, 'custom_dropdown'] # Dummy values
      label = described_class.new(dashboard.db_record).send(:fetch_label, -1, field_options, default_opts)
      expect(label).to eq(nil)
    end
  end

  context 'Checking task url when ember_task_list_view is removed' do
    before(:each) do
      @module_name = 'task'
      @filter_id = set_filter_visibility(@account, @agent, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], Group.all.first.id)
      @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[@module_name.to_sym], filter_id: @filter_id }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[@module_name.to_sym], filter_id: rand(10) }], 1)
    end

    it 'should return the task view url irrespective of feature' do
      allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
      allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
      es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
      trend = { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[@module_name.to_sym], filter_id: '' }
      res = es_widget_instance.send(:parse_module_url, trend)
      expect(res).to eq('/a/tasks/view/')
    end

    it 'should return url via trendCount object' do
      trend_id = rand(10).to_s
      trend_count_instance = Dashboard::Widgets::TrendCount.new(
        @dashboard.widgets,
        trends: [{ id: trend_id, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[@module_name.to_sym], category: nil, sub_filter_id: nil }]
      )
      res = trend_count_instance.fetch_count_for_es_widgets
      expect(res[trend_id][:module_url]).to eq('/a/tasks/view/')
    end
  end

  describe 'Checking change url' do
    before do
      extend ItilFieldsHelper
      User.first.make_current
    end

    before_all do
      @module_name = 'change'
      @filter_id = set_filter_visibility(@account, @agent, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], Group.all.first.id)
      @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[@module_name.to_sym], filter_id: @filter_id }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[@module_name.to_sym], filter_id: rand(10) }], 1)
    end

    it 'should fetch the dropdown values' do
      trend_id = rand(10).to_s
      dropdown_field = create_custom_field('change', { field_type: 'custom_dropdown', workspace_id: @workspace_id})
      trend_count_instance = Dashboard::Widgets::TrendCount.new(
        @dashboard.widgets,
        trends: [{ view: 1, id: trend_id, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:change], category: dropdown_field.name, sub_filter_id: nil }]
      )
      res = trend_count_instance.fetch_count_for_es_widgets
      expect(res[trend_id][:category_type]).to eql(dropdown_field.name)
    end

    context 'when custom lookup field is present' do
      it 'should return change view url with default datasource' do
        trend_id = rand(10).to_s
        lookup_field = create_change_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] })
        trend_count_instance = Dashboard::Widgets::TrendCount.new(
          @dashboard.widgets,
          trends: [{ view: 1, id: trend_id, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:change], category: lookup_field.name, sub_filter_id: nil }]
        )
        res = trend_count_instance.fetch_count_for_es_widgets
        expect(res[trend_id][:module_url]).to eq('/itil/changes/view/')
      end

      it 'should return change view url with default datasource' do
        trend_id = rand(10).to_s
        test_bo, local_entity = create_test_bo.first
        lookup_field = create_change_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
        allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
        trend_count_instance = Dashboard::Widgets::TrendCount.new(
          @dashboard.widgets,
          trends: [{ view: 1, id: trend_id, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:change], category: lookup_field.name, sub_filter_id: nil }]
        )
        res = trend_count_instance.fetch_count_for_es_widgets
        expect(res[trend_id][:module_url]).to eq('/itil/changes/view/')
      end
    end
  end

  context 'Testing the ES widget parse_agg_results method' do
    before(:each) do
      @module_name = 'change'
      @filter_id = set_filter_visibility(@account, @agent, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], Group.all.first.id)
      @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[@module_name.to_sym], filter_id: @filter_id }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[@module_name.to_sym], filter_id: rand(10) }], 1)
      lookup_field = create_change_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] })
      @chn_count = 10
      @trend_id = rand(10).to_s

      allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return([{ 'group_by_field' => [nil, nil, {"#{@chn_count }" => 'dummy'}, nil, 'custom_lookup'] }])
      allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([{ id: @dashboard.id, view: 1, module_type: @dashboard.widgets.first.module_type, category: "#{lookup_field.name}" }])
      allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to receive(:fetch_count).and_return({ 'results' => [{ 'value' => "10_20_30", 'count' => "#{@chn_count }"}], 'total' => 2 })

      # Initializing the EsWidget with the required data
      @es_widget_instance = Dashboard::Widgets::EsWidget.new(
        @dashboard,
        trends: [{ id: @trend_id, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], category: nil, sub_filter_id: nil }]
      )
      allow(@es_widget_instance).to receive(:warning_privilege?).and_return(false)
      first_widget = @dashboard.widgets.first
      allow(@es_widget_instance).to receive(:default_scorecards).and_return(
        [{ id: @dashboard.id, view: first_widget.filter_id || first_widget.config_data[:filter_id],
           module_type: first_widget.module_type, category: first_widget.config_data[:category] }]
      )
    end

    it 'returns the dashboard widget when the custom lookup is not present' do
      allow(Itil::LookupMultiselectCommonMethods).to receive(:lookup_feature_enabled?).and_return(false)
      expected_result = {
        @dashboard.id => { 'module_url' => '/a/changes/view/', 'count' => @chn_count }
      }

      mock_result = double('TrendCountResult')
      allow(mock_result).to receive(:as_json).and_return(expected_result)

      mock_trend_count = instance_double(Dashboard::Widgets::TrendCount)
      allow(Dashboard::Widgets::TrendCount).to receive(:new).and_return(mock_trend_count)
      allow(mock_trend_count).to receive(:fetch_count_for_es_widgets).and_return(mock_result)

      res = @es_widget_instance.send(:fetch_count)
      expect(res.length).to be >= 1
      expect(res.key?(@dashboard.id)).to be_truthy
      expect(res[@dashboard.id][:module_url]).to eq('/a/changes/view/')
    end

    it 'logs and handles SearchService timeout error specifically' do
      allow(Itil::LookupMultiselectCommonMethods).to receive(:lookup_feature_enabled?).and_return(false)

      allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to receive(:fetch_count).and_raise(
        SearchService::Errors::RequestTimedOutException.new('Search service timeout')
      )

      expected_result = {
        @dashboard.id => { 'module_url' => '/a/changes/view/', 'count' => @chn_count }
      }
      mock_result = double('TrendCountResult')
      allow(mock_result).to receive(:as_json).and_return(expected_result)
      mock_trend_count = instance_double(Dashboard::Widgets::TrendCount)
      allow(Dashboard::Widgets::TrendCount).to receive(:new).and_return(mock_trend_count)
      allow(mock_trend_count).to receive(:fetch_count_for_es_widgets).and_return(mock_result)

      expect(Rails.logger).to receive(:info).with(
        "Es read request timed out for account id #{@account.id} and user_id #{@agent.id}"
      )

      expect(@es_widget_instance).to receive(:handle_search_error).and_call_original

      res = @es_widget_instance.send(:fetch_count)
      expect(res).to eq(expected_result)
    end

    context 'returns the dashboard widget when the custom lookup is present' do
      it 'should test lookup surce when feature is enabled' do
        test_bo, local_entity = create_test_bo.first
        lookup_field = create_change_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })

        allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return([{ 'group_by_field' => [nil, nil, {"#{@chn_count}" => 'dummy'}, nil, 'custom_lookup'] }])
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([{ id: @dashboard.id, view: 1, module_type: @dashboard.widgets.first.module_type, category: "#{lookup_field.name}" }])
        allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to receive(:fetch_count).and_return({ 'results' => [{ 'value' => "10_20_30", 'count' => "#{@chn_count}"}], 'total' => 2 })

        # Initializing a new EsWidget with BO Lookup enabled
        es_widget_instance = Dashboard::Widgets::EsWidget.new(
          @dashboard,
          trends: [{ id: @trend_id, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], category: nil, sub_filter_id: nil }]
        )
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:warning_privilege?).and_return(false)
        first_widget = @dashboard.widgets.first
        allow(es_widget_instance).to receive(:default_scorecards).and_return(
          [{ id: @dashboard.id, view: first_widget.filter_id || first_widget.config_data[:filter_id],
             module_type: first_widget.module_type, category: first_widget.config_data[:category] }]
        )

        expected_result = {
          @dashboard.id => { 'field_type' => 'custom_lookup', 'count' => @chn_count }
        }

        mock_result = double('TrendCountResult')
        allow(mock_result).to receive(:as_json).and_return(expected_result)
        mock_trend_count = instance_double(Dashboard::Widgets::TrendCount)
        allow(Dashboard::Widgets::TrendCount).to receive(:new).and_return(mock_trend_count)
        allow(mock_trend_count).to receive(:fetch_count_for_es_widgets).and_return(mock_result)
        res = es_widget_instance.send(:fetch_count)
        expect(res.length).to be >= 1
        expect(res.key?(@dashboard.id)).to be_truthy
        # Result may have symbol keys (parse_search_count_result) or string keys (handle_search_error + as_json)
        field_type = res[@dashboard.id][:field_type] || res[@dashboard.id]['field_type']
        expect(field_type).to eq('custom_lookup')
      end
    end
  end

  describe '#unassigned_lookup_choices' do
    before(:each) do
      @module_name = 'ticket'
      @filter_id = set_filter_visibility(@account, @agent, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], Group.all.first.id)
      @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[@module_name.to_sym], filter_id: @filter_id }], 1)
      allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
      allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
      @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)

      @form_field = double('TicketField', name: "lf_location_#{@account.id}", data_source: 'all_contacts')
      @es_widget_instance.instance_variable_set(:@form_field, @form_field)
    end

    context 'when supplementary unassigned count is present' do
      it 'removes sentinel and ES missing bucket, keeps only the injected bucket' do
        result = {
          'total' => 70,
          'results' => [
            { 'value' => "lf_location_::$::_@$@$-1@$@$", 'count' => 37 },
            { 'value' => 'lf_location_5', 'count' => 3 },
            { 'value' => '-1', 'count' => 3 },
            { 'value' => '-1', 'count' => 20, 'lookup_unassigned_value' => true }
          ]
        }

        @es_widget_instance.send(:unassigned_lookup_choices, result)

        expect(result['results'].size).to eq(2)
        expect(result['results'].any? { |r| r['value'] == "lf_location_::$::_@$@$-1@$@$" }).to be false
        expect(result['results'].none? { |r| r['value'] == '-1' && !r['lookup_unassigned_value'] }).to be true
        injected = result['results'].detect { |r| r['lookup_unassigned_value'] }
        expect(injected['count']).to eq(20)
      end
    end

    context 'when supplementary unassigned count is not present' do
      it 'returns nil and leaves result unchanged when sentinel exists without injected bucket' do
        result = {
          'total' => 70,
          'results' => [
            { 'value' => "lf_location_::$::_@$@$-1@$@$", 'count' => 37 },
            { 'value' => 'lf_location_5', 'count' => 3 }
          ]
        }

        ret = @es_widget_instance.send(:unassigned_lookup_choices, result)

        expect(ret).to be_nil
        expect(result['results'].size).to eq(2)
        sentinel = result['results'].detect { |r| r['value'] == "lf_location_::$::_@$@$-1@$@$" }
        expect(sentinel['count']).to eq(37)
      end

      it 'returns nil when no unassigned result exists' do
        result = {
          'total' => 10,
          'results' => [
            { 'value' => 'lf_location_5', 'count' => 10 }
          ]
        }

        ret = @es_widget_instance.send(:unassigned_lookup_choices, result)

        expect(ret).to be_nil
        expect(result['results'].size).to eq(1)
      end
    end
  end

  describe '#fetch_value' do
    before(:each) do
      @module_name = 'ticket'
      @filter_id = set_filter_visibility(@account, @agent, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], Group.all.first.id)
      @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[@module_name.to_sym], filter_id: @filter_id }], 1)
      allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
      allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
      @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
    end

    context 'when field type is custom_lookup' do
      let(:options) { [1, 'custom_multi_select_dropdown_with_tags', {}, 'Lookup Field', 'custom_lookup'] }

      it 'returns -1 when lookup_unassigned_value is present' do
        values = { 'value' => '-1', 'count' => 20, 'lookup_unassigned_value' => true }
        result = @es_widget_instance.send(:fetch_value, values, options)
        expect(result).to eq(-1)
      end

      it 'extracts record id from the value string' do
        values = { 'value' => 'lf_location_42', 'count' => 5 }
        result = @es_widget_instance.send(:fetch_value, values, options)
        expect(result).to eq(42)
      end
    end

    context 'when field type is default_department and value is unassigned' do
      let(:options) { [1, 'department_id', {}, 'Department', 'default_department'] }

      it 'returns -1 for unassigned department' do
        values = { 'value' => '0', 'count' => 5 }
        result = @es_widget_instance.send(:fetch_value, values, options)
        expect(result).to eq(-1)
      end
    end

    context 'when field type is a standard field' do
      let(:options) { [1, 'status', { 2 => 'Open', 3 => 'Pending' }, 'Status', 'default_status'] }

      it 'delegates to the value method for integer-like values' do
        values = { 'value' => '2', 'count' => 10 }
        result = @es_widget_instance.send(:fetch_value, values, options)
        expect(result).to eq(2)
      end
    end
  end

  context 'Fetching Form Fields from workspaces in ES Widget' do
    before_all do
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
    end
    [:ticket].each do |module_name|
      it 'fetching form fields from single workspaces with module name #{module_name} ' do
        filter_id = set_filter_visibility(@account, @agent, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], Group.all.first.id)
        widget_category = "major_incident_type_#{@account.id}"
        widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
        widget_filter_id = filter_id

        dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
          { module_type: widget_module_type, filter_id: widget_filter_id, config_data: {'category':  widget_category } },
        ], 1)

        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard)
        form_field = es_widget_instance.send(:get_form_field, widget_category, widget_module_type, widget_filter_id)
        expect(form_field.workspace_id).to be(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end

      it 'fetching form fields from multiple workspaces with module name' do
        ws2 = create_ws_with_ticket_field_mapping({ primary: false, display_id: 102 })
        c_field = create_custom_field('ticket_sample_dropdown_field', 'dropdown', { workspace_id: ws2.display_id })
        c_field.save
        @account.reload

        filter = create_ticket_filter({user_id: @agent.id , workspace_id: ws2.display_id})
        widget_category = "ticket_sample_dropdown_field_#{@account.id}"
        widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
        widget_filter_id = filter.id

        dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
          { module_type: widget_module_type, filter_id: widget_filter_id, config_data: {'category':  widget_category } },
        ], 1)

        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard, {'workspace_id': ws2.display_id})
        form_field = es_widget_instance.send(:get_form_field, widget_category, widget_module_type, widget_filter_id)
        expect(form_field.workspace_id).to be(ws2.display_id)
      end

      it 'fetching form fields for global workspace filter with primary workspace field' do
        c_field = create_custom_field('ticket_sample_dropdown_field', 'dropdown', { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        c_field.save
        @account.reload

        filter = create_ticket_filter({user_id: @agent.id , workspace_id: @global_ws.id})
        widget_category = "ticket_sample_dropdown_field_#{@account.id}"
        widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
        widget_filter_id = filter.id

        dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
          { module_type: widget_module_type, filter_id: widget_filter_id, config_data: {'category':  widget_category } },
        ], 1)

        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard, {'workspace_id':  Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})
        form_field = es_widget_instance.send(:get_form_field, widget_category, widget_module_type, widget_filter_id)
        expect(form_field.workspace_id).to be(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end

      it 'fetching group_by_field_options for primary workspace - Agent' do
        widget_category = 'agent'
        widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
        widget_filter_id = create_ticket_filter({user_id: @agent.id , workspace_id: @primary_ws.id}).id
        dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { category:  widget_category } },
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard)
        es_widget_instance.instance_variable_set(:@options, { workspace_id: @primary_ws.display_id });
        form_field_options = es_widget_instance.send(:group_by_field_options, { category: widget_category, filter_id: widget_filter_id }, 1)
        no_diff = (form_field_options[2].keys - @primary_ws.agents_from_cache.each_with_object({}) { |c, hash| hash[c.id] = CGI.unescapeHTML(c.name) }.keys).empty?
        expect(no_diff).to be_truthy
      end

      it 'fetching group_by_field_options for primary workspace - source' do
        widget_category = 'source'
        widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
        widget_filter_id = create_ticket_filter({user_id: @agent.id , workspace_id: @global_ws.id}).id
        dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { category:  widget_category } },
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard)
        form_field_options = es_widget_instance.send(:group_by_field_options, { category: widget_category, filter_id: widget_filter_id }, 1)
        expect(form_field_options[2]).to(eq(Helpdesk::TicketSource.active_sources_key_by_name(@account)))
      end

      it 'fetching group_by_field_options for global workspace - agent group' do
        widget_category = 'group'
        widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
        widget_filter_id = create_ticket_filter({user_id: @agent.id , workspace_id: @global_ws.id}).id
        dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { category:  widget_category } },
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard)
        form_field_options = es_widget_instance.send(:group_by_field_options, { category: widget_category, filter_id: widget_filter_id }, 1)
        no_diff = (form_field_options[2].keys - @primary_ws.groups_from_cache.each_with_object({}) { |c, hash| hash[c.id] = CGI.unescapeHTML(c.name) }.keys).empty?
        expect(no_diff).to be_truthy
      end

      it 'fetching group_by_field_options for global workspace - agent group when filter_id is not present' do
        Account.fetch_by_id(@account.id).make_current
        widget_category = 'group'
        widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
        widget_filter_id = create_ticket_filter({user_id: @agent.id , workspace_id: @global_ws.id}).id
        dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { category:  widget_category } },
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard)
        allow(es_widget_instance).to receive(:module_filters).and_return(nil)
        form_field_options = es_widget_instance.send(:group_by_field_options, { category: widget_category, filter_id: nil, workspace_id: @global_ws.display_id }, widget_module_type)
        no_diff = (form_field_options[2].keys - Account.current.groups.each_with_object({}) { |c, hash| hash[c.id] = CGI.unescapeHTML(c.name) }.keys).empty?
        expect(no_diff).to be_truthy
      end
    end
  end

  context '#GET trend count in ES Widget' do
    let(:primary_ws) { Workspace.primary_workspace }
    let(:es_widget_instance) { Dashboard::Widgets::TrendCount.new(false, {}) }

    before(:each) do
      allow(es_widget_instance).to receive(:get_filter_data).and_return({})
    end
    it 'should fetch trend count for ticket module - group field' do
      actual_result = es_widget_instance.send(:filtered_doc_for_category_widget, 'open', 'ticket', Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], { group_by: 'group', workspace_id: primary_ws.display_id }, {}, {})
      no_diff = (actual_result[:chart_details].map { |chart_hash| chart_hash[:id] } - primary_ws.reload.groups.each_with_object({}) { |c, hash| hash[c.id] = CGI.unescapeHTML(c.name) }.keys).empty?
      expect(no_diff).to be_truthy
    end

    it 'should fetch trend count for ticket module - Agent field' do
      actual_result = es_widget_instance.send(:filtered_doc_for_category_widget, 'open', 'ticket', Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], { group_by: 'agent', workspace_id: primary_ws.display_id }, {}, {})
      expect(actual_result[:chart_details].map { |chart_hash| chart_hash[:id] }).to(eq(primary_ws.agents_from_cache.map(&:id)))
    end

    it 'should fetch trend count for ticket module - fetch using primary workspace' do
      primary_ws.make_current
      actual_result = es_widget_instance.send(:filtered_doc_for_category_widget, 'open', 'ticket', Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], { group_by: 'group' }, {}, {})
      no_diff = (actual_result[:chart_details].map { |chart_hash| chart_hash[:id] } - Account.current.groups.each_with_object({}) { |c, hash| hash[c.id] = CGI.unescapeHTML(c.name) }.keys).empty?
      expect(no_diff).to be_truthy
    end
  end

  it 'returns all groups when the filter is in global workspace' do
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    filter = create_ticket_filter({ user_id: @agent.id, workspace_id: @global_ws.id })
    widget_filter_id = filter.id
    widget_category = 'group'
    module_name = :ticket
    widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
    dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
      { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { 'category' => widget_category } }
    ], 1)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
    es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard, { 'workspace_id' => Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    _, _, relevant_groups, _, _ = es_widget_instance.send(:group_by_field_options, { filter_id: widget_filter_id, category: widget_category }, widget_module_type)
    expect(relevant_groups.keys.sort).to eq(@account.groups_from_cache.map(&:id).sort)
  end

  it 'filters groups for a global workspace' do
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    filter = create_ticket_filter({ user_id: @agent.id, workspace_id: @global_ws.id })
    widget_filter_id = filter.id
    widget_category = "ticket_sample_dropdown_field_#{@account.id}"
    module_name = :ticket
    widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
    c_field = create_custom_field('ticket_sample_dropdown_field', 'dropdown', { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    c_field.save
    @account.reload
    dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
      { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { 'category' => widget_category } }
    ], 1)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
    expect(dashboard).not_to be_nil
    expect(dashboard.widgets).not_to be_empty
    widget = dashboard.widgets.first
    expect(widget.filter_id).not_to be_nil
    es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard, { 'workspace_id' => Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    form_field = es_widget_instance.send(:get_form_field, widget_category, widget_module_type, widget_filter_id)
    groups = es_widget_instance.send(:filter_groups_by_workspace, module_name, form_field, widget_filter_id)
    expect(groups).to be_an_instance_of(Hash)
    expect(groups.length).to eq(form_field.choices_hash(true).length)
  end

  it 'returns the workspace when a valid filter exists' do
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    filter = create_ticket_filter({ user_id: @agent.id, workspace_id: @global_ws.id })
    widget_filter_id = filter.id
    widget_category = 'group'
    module_name = :ticket
    widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
    dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
      { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { 'category' => widget_category } }
    ], 1)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
    es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard, { 'workspace_id' => Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    returned_workspace = es_widget_instance.send(:extract_workspace_id_from_filter, module_name, widget_filter_id)
    expect(returned_workspace).to eq(@global_ws.id)
  end

  it 'returns nil when no filter is found' do
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    filter = create_ticket_filter({ user_id: @agent.id, workspace_id: @global_ws.id })
    widget_filter_id = filter.id
    widget_category = 'group'
    module_name = :ticket
    widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
    dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
      { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { 'category' => widget_category } }
    ], 1)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
    es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard, { 'workspace_id' => Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    non_existent_filter_id = -1
    returned_workspace = es_widget_instance.send(:extract_workspace_id_from_filter, module_name, non_existent_filter_id)
    expect(returned_workspace).to be_nil
  end

  it 'filters groups by workspace when a valid filter exists' do
    filter = create_ticket_filter({ user_id: @agent.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    widget_filter_id = filter.id
    widget_category = 'group'
    module_name = :ticket
    widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
    dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
      { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { 'category' => widget_category } }
    ], 1)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
    es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard, { 'workspace_id' => Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    form_field = es_widget_instance.send(:get_form_field, widget_category, widget_module_type, widget_filter_id)
    filtered_groups = es_widget_instance.send(:filter_groups_by_workspace, module_name, form_field, widget_filter_id)
    expect(filtered_groups).to be_a(Hash)
    expect(filtered_groups.keys).to all(be_an(Integer))
    expect(filtered_groups.keys).to all(satisfy { |group_id| @account.groups.map(&:id).include?(group_id) })
  end

  it 'returns all groups when the filter is global workspace' do
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    filter = create_ticket_filter({ user_id: @agent.id, workspace_id: @global_ws.id })
    widget_filter_id = filter.id
    widget_category = 'group'
    module_name = :ticket
    widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
    dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
      { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { 'category' => widget_category } }
    ], 1)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
    es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard, { 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
    form_field = es_widget_instance.send(:get_form_field, widget_category, widget_module_type, widget_filter_id)
    all_groups = es_widget_instance.send(:filter_groups_by_workspace, module_name, form_field, widget_filter_id)
    expect(all_groups.keys.sort).to eq(@account.groups_from_cache.map(&:id).sort)
  end

  it 'returns groups when filter_id is nil' do
    widget_category = "ticket_sample_dropdown_field_#{@account.id}"
    module_name = :ticket
    widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
    c_field = create_custom_field('ticket_sample_dropdown_field', 'dropdown', { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    c_field.save
    @account.reload
    dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
      { module_type: widget_module_type, filter_id: nil, config_data: { 'category' => widget_category } }
    ], 1)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
    es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard, { 'workspace_id' => Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    form_field = es_widget_instance.send(:get_form_field, widget_category, widget_module_type, nil)
    allow(form_field).to receive(:choices_hash).with(true).and_return({ group1: 'Group 1', group2: 'Group 2' })
    groups = es_widget_instance.send(:filter_groups_by_workspace, module_name, form_field, nil)
    expect(groups).to eq({ group1: 'Group 1', group2: 'Group 2' })
  end

  it 'returns all groups when the filter is global workspace and release module' do
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    filter = create_filter('Release', { user_id: @agent.id, workspace_id: @global_ws.id })
    widget_filter_id = filter.id
    widget_category = 'group'
    module_name = :release
    widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
    dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
      { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { 'category' => widget_category } }
    ], 1)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
    es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard, { 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
    form_field = es_widget_instance.send(:get_form_field, widget_category, widget_module_type, widget_filter_id)
    all_groups = es_widget_instance.send(:filter_groups_by_workspace, module_name, form_field, widget_filter_id)
    expect(all_groups.keys.sort).to eq(@account.groups_from_cache.map(&:id).sort)
  end

  it 'returns all groups when the filter is global workspace and release module' do
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    filter = create_filter('Change', { user_id: @agent.id, workspace_id: @global_ws.id })
    widget_filter_id = filter.id
    widget_category = 'group'
    module_name = :change
    widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
    dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
      { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { 'category' => widget_category } }
    ], 1)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
    es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard, { 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
    form_field = es_widget_instance.send(:get_form_field, widget_category, widget_module_type, widget_filter_id)
    all_groups = es_widget_instance.send(:filter_groups_by_workspace, module_name, form_field, widget_filter_id)
    expect(all_groups.keys.sort).to eq(@account.groups_from_cache.map(&:id).sort)
  end

  it 'returns all groups when the filter is global workspace and release module' do
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    filter = create_filter('Problem', { user_id: @agent.id, workspace_id: @global_ws.id })
    widget_filter_id = filter.id
    widget_category = 'group'
    module_name = :problem
    widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
    dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
      { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { 'category' => widget_category } }
    ], 1)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
    es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard, { 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
    form_field = es_widget_instance.send(:get_form_field, widget_category, widget_module_type, widget_filter_id)
    all_groups = es_widget_instance.send(:filter_groups_by_workspace, module_name, form_field, widget_filter_id)
    expect(all_groups.keys.sort).to eq(@account.groups_from_cache.map(&:id).sort)
  end

  it 'fetches groups for a non-global workspace using IT workspace' do
    @it_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it])
    expect(@it_ws).not_to be_nil
    filter = create_ticket_filter({ user_id: @agent.id, workspace_id: @it_ws.id })
    widget_filter_id = filter.id
    widget_category = 'group'
    module_name = :ticket
    widget_module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name]
    c_field = create_custom_field('ticket_sample_dropdown_field', 'dropdown', { workspace_id: @it_ws.id })
    c_field.save
    @account.reload
    dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
      { module_type: widget_module_type, filter_id: widget_filter_id, config_data: { 'category' => widget_category } }
    ], 1)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
    allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
    es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard, { 'workspace_id' => @it_ws.id })
    _, _, relevant_groups, _, _ = es_widget_instance.send(:group_by_field_options, { filter_id: widget_filter_id, category: widget_category }, widget_module_type)
    expect(relevant_groups.keys.sort).to eq(@it_ws.groups.map(&:id).sort)
  end

  context 'Task module dashboard widgets' do
    let(:module_name) { :task }
    let(:module_type) { Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name] }

    before(:each) do
      mod = :ticket
      @account.ticket_task_form.destroy if @account.ticket_task_form
      it_task_form = @account.send("build_#{mod}_task_form", name: "#{mod.to_s.titleize} Task Form".freeze, fields: FormService::ItTaskFields.get_default_fields)
      it_task_form.save!
      @account.reload
      @account.make_current
      @account.clear_task_fields_from_cache(mod)
      allow_any_instance_of(Account).to receive(:itsm_task_search?).and_return(true)
    end

    describe '#get_task_form_field' do
      before(:each) do
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: module_type, filter_id: 'my_ticket_tasks', config_data: { 'category' => 'status' } }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
      end

      it 'returns form field for parent field category' do
        form_field = @es_widget_instance.send(:get_task_form_field, 'parent_status_id', 'task', 'my_ticket_tasks')
        expect(form_field).to be_present
      end
    end

    describe '#fetch_workspace_context_form_fields' do
      before(:each) do
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: module_type, filter_id: 'my_ticket_tasks', config_data: { 'category' => 'workspace_id' } }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
      end

      it 'returns parent module fields for workspace_id category' do
        form_fields = @es_widget_instance.send(:fetch_workspace_context_form_fields, 'workspace_id', 'task', 'my_ticket_tasks', :ticket)
        expect(form_fields).to be_an(Array)
      end
    end

    describe '#barchart_piechart_response_task' do
      before(:each) do
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: module_type, filter_id: 'my_tasks', config_data: { 'category' => 'status' } }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
        @es_widget_instance.instance_variable_set(:@agg_options, [{ 'group_by_field' => [nil, 'status', {}, 'Status'] }])
      end

      it 'returns barchart response for task module' do
        trend = { id: 1, category: 'parent_status_id', view: 'all_ticket_tasks', module_type: module_type }
        count_result = { 'total' => 10, 'results' => [] }
        result = @es_widget_instance.send(:barchart_piechart_response_task, trend, '/a/tasks/view/', count_result, 0, 'task')
        expect(result[1]).to be_present
        expect(result[1][:filter_type]).to eq('all_ticket_tasks')
        expect(result[1][:category_type]).to eq('parent_status_id')
        expect(result[1][:items_count]).to eq(10)
        expect(result[1][:module_url]).to eq('/a/tasks/view/')
        expect(result[1][:module_type]).to eq('tasks')
      end
    end

    describe '#fetch_task_category_label' do
      before(:each) do
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: module_type, filter_id: 'my_tasks', config_data: { 'category' => 'status' } }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
      end

      it 'returns parent field label for parent field category' do
        allow(@es_widget_instance).to receive(:parent_field?).with('parent_status_id').and_return(true)
        result = @es_widget_instance.send(:fetch_task_category_label, 'parent_status_id', module_type, 'my_tasks')
        expect(result).to eq(@es_widget_instance.parent_field_labels['parent_status_id'])
      end

      it 'returns form field label for non-parent field category' do
        allow(@es_widget_instance).to receive(:parent_field?).with('status').and_return(false)
        form_field = double('FormField', translated_label: 'Status')
        allow(@es_widget_instance).to receive(:get_form_field).and_return(form_field)
        result = @es_widget_instance.send(:fetch_task_category_label, 'status', module_type, 'my_tasks')
        expect(result).to eq('Status')
      end
    end

    describe '#parent_field?' do
      before(:each) do
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: module_type, filter_id: 'my_tasks', config_data: { 'category' => 'status' } }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
      end

      it 'returns true for parent field categories' do
        expect(@es_widget_instance.send(:parent_field?, 'parent_status_id')).to be true
        expect(@es_widget_instance.send(:parent_field?, 'parent_workspace_id')).to be true
      end

      it 'returns false for non-parent field categories' do
        expect(@es_widget_instance.send(:parent_field?, 'status')).to be false
        expect(@es_widget_instance.send(:parent_field?, 'owner_id')).to be false
      end
    end

    describe '#fetch_non_parent_field_label' do
      before(:each) do
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: module_type, filter_id: 'my_tasks', config_data: { 'category' => 'status' } }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
      end

      it 'returns translated label from form field' do
        form_field = double('FormField', translated_label: 'Status')
        allow(@es_widget_instance).to receive(:get_form_field).and_return(form_field)
        result = @es_widget_instance.send(:fetch_non_parent_field_label, 'status', module_type, 'my_tasks')
        expect(result).to eq('Status')
      end
    end

    describe '#group_by_field_options for task module' do
      before(:each) do
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: module_type, filter_id: 'my_tasks', config_data: { 'category' => 'status' } }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
      end

      it 'returns task field data for task module' do
        form_field = double('FormField', id: 1, translated_label: 'Status', field_type: 'default_status')
        allow(@es_widget_instance).to receive(:get_form_field).and_return(form_field)
        allow(Dashboard::Widgets::CommonMethods).to receive(:get_group_by_field).and_return('status')
        allow(@es_widget_instance).to receive(:get_choices).and_return({})
        result = @es_widget_instance.send(:group_by_field_options, { category: 'status', filter_id: 'my_tasks' }, module_type)
        expect(result).to be_an(Array)
        expect(result[1]).to eq('status')
      end
    end

    describe '#get_choices for task module' do
      before(:each) do
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: module_type, filter_id: 'my_tasks', config_data: { 'category' => 'owner_id' } }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
      end

      it 'uses choices_hash_with_workspace for task search enabled' do
        form_field = double('ItTaskFormField', name: 'owner_id', field_type: 'default_agent', is_a?: true, choices_hash_with_workspace: { 1 => 'Agent 1' })
        allow(form_field).to receive(:is_a?).with(Itil::ItTaskFormField).and_return(true)
        allow(@es_widget_instance).to receive(:filter_workspace_id).and_return(nil)
        allow(@es_widget_instance).to receive(:current_context).and_return(double('Workspace'))
        allow(Dashboard::Widgets::CommonMethods).to receive(:reorder_agent_choices).and_return({ 1 => 'Agent 1' })
        result = @es_widget_instance.send(:get_choices, form_field, 'task', { filter_id: 'my_tasks' })
        expect(result).to be_present
      end
    end

    describe '#extract_workspace_id_from_filter for task module' do
      before(:each) do
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: module_type, filter_id: '1', config_data: { 'category' => 'status' } }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
      end

      it 'uses task_custom_filters for task module with task search enabled' do
        filter = double('TaskFilter', workspace_id: 1)
        allow(Account.current).to receive(:task_custom_filters).and_return(double(find_by: filter))
        result = @es_widget_instance.send(:extract_workspace_id_from_filter, 'task', '1')
        expect(result).to eq(1)
      end
    end

    describe '#module_filters for task module' do
      before(:each) do
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: module_type, filter_id: 'my_tasks', config_data: { 'category' => 'status' } }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
      end

      it 'returns task custom filters for task module' do
        filters = [{ id: 1, name: 'My Tasks' }]
        allow(Account.current).to receive(:task_custom_filters).and_return(double(my_task_filters: filters))
        result = @es_widget_instance.send(:module_filters, :task)
        expect(result).to eq(filters)
      end
    end

    describe '#parse_module_url for task module' do
      before(:each) do
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
          { module_type: module_type, filter_id: 'my_tasks' }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
      end

      it 'returns task view url for task module' do
        trend = { module_type: module_type, filter_id: 'my_tasks' }
        result = @es_widget_instance.send(:parse_module_url, trend)
        expect(result).to eq('/a/tasks/view/')
      end
    end

    describe '#fetch_workspace_context_form_fields - non-workspace_id category' do
      before(:each) do
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: module_type, filter_id: 'my_ticket_tasks', config_data: { 'category' => 'status' } }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard)
      end

      it 'set cache_workspace_id when category is not workspace_id' do
        workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
        task_filter = double('TaskFilter', id: 'my_ticket_tasks', workspace_id: workspace_id)
        @es_widget_instance.instance_variable_set(:@task_filters, [task_filter])
        allow(Workspace).to receive(:single_workspace_mode).and_return(false)
        workspace_mock = double('Workspace', ticket_fields_from_cache: [double('Field', name: 'status')])
        allow(@es_widget_instance).to receive(:workspaces_from_cache_by_display_ids).and_return({
          workspace_id.to_i => workspace_mock,
          Workspace::GLOBAL_WORKSPACE_DISPLAY_ID => workspace_mock
        })
        form_fields = @es_widget_instance.send(:fetch_workspace_context_form_fields, 'status', 'task', 'my_ticket_tasks', :ticket)
        expect(form_fields).to be_an(Array)
        # Verify that line 111 executes (cache_workspace_id is set based on single_workspace_mode)
        expect(Workspace).to have_received(:single_workspace_mode)
      end
    end

    describe '#parse_search_count_result - task module with itsm_task_search enabled' do
      before(:each) do
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [
          { module_type: module_type, filter_id: 'my_tasks', config_data: { 'category' => 'status' } }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        trend_hash = { id: 1, module_type: module_type, category: 'status', view: 'my_tasks' }
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard.db_record)
        @es_widget_instance.instance_variable_set(:@widget_trends, [trend_hash])
        allow(@es_widget_instance).to receive(:parse_module_url).and_return('/a/tasks/view/')
        allow(@es_widget_instance).to receive(:barchart_piechart_response_task).and_return({ 1 => { count: 10 } })
      end

      it 'when itsm_task_search is enabled' do
        expect(Account.current).to receive(:itsm_task_search?).and_return(true).at_least(:once)
        count_result = { 'results' => { '0' => { 'total' => 10 } } }
        result = @es_widget_instance.send(:parse_search_count_result, count_result)
        expect(result).to be_present
        expect(@es_widget_instance).to have_received(:barchart_piechart_response_task).with(
          hash_including(category: 'status', module_type: module_type),
          '/a/tasks/view/',
          { 'total' => 10 },
          0,
          'task'
        )
      end
    end

    describe 'when itsm_task_search is disabled it should call fetch_fr_tasks_count' do
      before(:each) do
        allow(@account).to receive(:itsm_task_search?).and_return(false)
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
          { module_type: module_type, filter_id: 'mytasks', config_data: { sub_filter_id: 1 } }
        ], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        trend_hash = { id: 1, module_type: module_type, category: nil, view: 'mytasks', sub_filter_id: 1 }
        @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard.db_record)
        @es_widget_instance.instance_variable_set(:@widget_trends, [trend_hash])
        allow(@es_widget_instance).to receive(:parse_module_url).and_return('/a/tasks/view/')
        allow(@es_widget_instance).to receive(:fetch_fr_tasks_count).and_return(5)
        allow(@es_widget_instance).to receive(:score_card_response).and_return({ 1 => { count: 20, module_url: '/a/tasks/view/' } })
      end

      it 'when itsm_task_search is disabled it should call fetch_fr_tasks_count and add to count' do
        expect(Account.current).to receive(:itsm_task_search?).and_return(false).at_least(:once)
        count_result = { 'results' => { '0' => { 'total' => 15 } } }
        result = @es_widget_instance.send(:parse_search_count_result, count_result)
        expect(result).to be_present
        expect(@es_widget_instance).to have_received(:fetch_fr_tasks_count).with(:duetoday)
        expect(@es_widget_instance).to have_received(:score_card_response).with(
          hash_including(category: nil, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task]),
          '/a/tasks/view/',
          20  # 15 (ES count) + 5 (FreshRelease count)
        )
      end
    end

    context 'Non-task module dashboard widgets - scorecard (no category)' do
      let(:module_name) { :ticket }
      let(:module_type) { Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name] }

      describe 'parse_search_count_result for non-task module scorecard' do
        before(:each) do
          @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [
            { module_type: module_type, filter_id: 'open', config_data: {} }
          ], 1)
          allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
          trend_hash = { id: 1, module_type: module_type, category: nil, view: 'open' }
          @es_widget_instance = Dashboard::Widgets::EsWidget.new(@dashboard.db_record)
          @es_widget_instance.instance_variable_set(:@widget_trends, [trend_hash])
          allow(@es_widget_instance).to receive(:parse_module_url).and_return('/a/tickets/view/')
          allow(@es_widget_instance).to receive(:fetch_fr_tasks_count).and_return(5)
          allow(@es_widget_instance).to receive(:score_card_response).and_return({ 1 => { count: 10, module_url: '/a/tickets/view/' } })
        end

        it 'should not call fetch_fr_tasks_count and use count as-is for non-task modules' do
          count_result = { 'results' => { '0' => { 'total' => 10 } } }
          result = @es_widget_instance.send(:parse_search_count_result, count_result)
          expect(result).to be_present
          expect(@es_widget_instance).not_to have_received(:fetch_fr_tasks_count)
          expect(@es_widget_instance).to have_received(:score_card_response).with(
            hash_including(category: nil, module_type: module_type),
            '/a/tickets/view/',
            10  # Uses ES count as-is
          )
        end
      end
    end
  end

  describe '#accessible_widget?' do
    let(:dashboard) do
      create_dashboard_with_widgets(
        @agent,
        1,
        Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'],
        [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 42 }]
      )
    end
    let(:es_widget_instance) { described_class.new(dashboard.db_record) }
    let(:category_name) { 'cf_shared_dropdown' }
    let(:filter_id) { 42 }
    let(:widget) do
      instance_double(
        'Widget',
        active: true,
        module_name: 'ticket',
        module_name_in_str: 'ticket',
        module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket],
        config_data: { category: category_name, filter_id: filter_id },
        filter_id: filter_id
      )
    end
    let(:workspace_display_id) { 2 }
    let(:workspace_context) do
      instance_double(
        'Workspace',
        memoized_archived_ticket_fields: {},
        memoized_archived_ticket_fields_by_column_name: {}
      )
    end

    before do
      allow(es_widget_instance).to receive(:access?).with('ticket', 'ticket').and_return(true)
      allow(es_widget_instance).to receive(:filter_workspace_id).with('ticket', filter_id).and_return(workspace_display_id)
      allow(es_widget_instance).to receive(:workspaces_from_cache_by_display_ids).and_return(
        workspace_display_id => workspace_context,
        Workspace::GLOBAL_WORKSPACE_DISPLAY_ID => workspace_context
      )
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Widget categorize-by field archived on another workspace only
    # Impact: Prevents false widget_inaccessible on valid multi-workspace dashboards
    it 'returns true when the category is archived only on another workspace', testID: 'TC-61827619' do
      allow(Account.current).to receive(:memoized_archived_ticket_fields).and_return(category_name => true)

      expect(es_widget_instance.send(:accessible_widget?, widget)).to be(true)
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Widget categorize-by field archived on the filter workspace
    # Impact: Still blocks widgets when the field is truly unavailable for that view
    it 'returns false when the category is archived on the filter workspace', testID: 'TC-61827620' do
      archived_fields = { category_name => instance_double('Helpdesk::TicketField') }
      allow(workspace_context).to receive(:memoized_archived_ticket_fields).and_return(archived_fields)
      allow(workspace_context).to receive(:memoized_archived_ticket_fields_by_column_name).and_return({})

      expect(es_widget_instance.send(:accessible_widget?, widget)).to be(false)
    end
  end
end
