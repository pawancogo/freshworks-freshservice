# frozen_string_literal: true

['test_case_methods.rb'].each { |file| require "#{Dashboard::Engine.root}/../../spec/support/#{file}" }

module Dashboard
  module BoardTestHelper
    include TestCaseMethods
    include ::Dashboard::Constants

    DASHBOARD_HIDDEN_FILTERS = [
      ['overdue', 'Overdue Tickets'],
      ['due_today', 'Tickets Due Today'],
      ['open', 'Open tickets'],
      ['on_hold', 'Tickets On Hold'],
      ['new', 'Unassigned Tickets']
    ]

    DASHBOARD_HIDDEN_FILTERS_ID_VS_NAME = Hash[DASHBOARD_HIDDEN_FILTERS.map { |i| [i[0], i[1]] }]

    def wrap_cname(parameters)
      {board: parameters}
    end

    def match_dashboard_response(response_hash, dashboard_hash)
      match_custom_json(sanitize_response(response_hash), dashboard_hash)
    end

    def match_dashboard_index_payload(response_hash, dashboard_list)
      match_custom_json(sanitize_dashboard_index_response(response_hash), format_dashboard_list(dashboard_list))
    end

    def sanitize_dashboard_index_response(response_hash)
      formatted_dashboard_response = []
      response_hash.each { |dashboard_item| formatted_dashboard_response << dashboard_item.slice(:name, :type, :group_ids) }
      formatted_dashboard_response
    end

    def format_dashboard_list(dashboard_list)
      formatted_dashboard_list = []
      dashboard_list.each do |dashboard|
        formatted_dashboard_list << dashboard.get_dashboard_index_payload
      end
      formatted_dashboard_list
    end

    def sanitize_response(response_hash)
      assert_not_nil_and_delete(response_hash, [:last_modified_since])
      response_hash[:widgets].map { |widget| assert_not_nil_and_delete(widget, [:active]) }
      response_hash
    end

    def assert_not_nil_and_delete(response_hash, keys)
      keys.each do |key|
        assert_not_nil response_hash[key]
        response_hash.delete(key)
      end
    end

    def bar_chart_preview_es_response_stub(field_id, choices = [2, 8, 4])
      [{
           total: 14,
           doc_counts: {
               name: {
                   doc_count_error_upper_bound: 0,
                   sum_other_doc_count: 0,
                   buckets: [
                       {key: choices[0], doc_count: 11},
                       {key: choices[1], doc_count: 2},
                       {key: choices[2], doc_count: 1}
                   ]
               }
           },
           group_by: field_id
       }]
    end

    def bar_chart_preview_response_pattern(field_id, choices = [2, 8, 4])
      {
          data: [
              {data: [11], name: choices[0]},
              {data: [2], name: choices[1]},
              {data: [1], name: choices[2]}
          ],
          group_by: field_id
      }
    end

    def bar_chart_preview_response_percentage_pattern(field_id, choices = [2, 8, 4])
      {
          data: [
              {data: [78.6], name: choices[0]},
              {data: [14.3], name: choices[1]},
              {data: [7.1], name: choices[2]}
          ],
          group_by: field_id
      }
    end

    def create_dashboard_with_widgets(user, widgets_count, widget_type, widget_options = [], visibility = nil)
      dashboard_object = DashboardObject.new
      update_dashboard_list(dashboard_object)
      widgets_count.times { |n| dashboard_object.add_widget(widget_type, widget_options[n]) }
      visibility_record = {user_id: user.id, visibility: visibility, group_id: user.agent_groups.first&.group_id} unless visibility.nil?
      if visibility.nil?
        db_record = user.agent.create_default_dashboard(dashboard_object.get_dashboard_payload(:db))
      else
        db_record = user.agent.shared_dashboards.build(dashboard_object.get_dashboard_payload(:db, visibility_record, 'Shared Dashboard'))
        db_record.accessible_attributes = visibility_record
        db_record.save
      end
      dashboard_object.set_db_record(db_record)
      dashboard_object
    end

    def fetch_scorecard_stub(widgets)
      stub_data = {}
      widgets.map(&:filter_id).uniq.each do |filter|
        stub_data[filter.to_s.to_sym] = rand(1000)
      end
      stub_data
    end

    def fetch_leaderboard_stub(widgets)
      stub_data = {}
      widgets.uniq.each do |id|
        stub_data[id.to_s.to_sym] = id
      end
      stub_data
    end

    def fetch_achievement_stub(widgets)
      stub_data = {}
      widgets.uniq.each do |id|
        stub_data[id.to_s.to_sym] = id
      end
      stub_data
    end

    def scorecard_response_pattern(widgets, stub_data)
      {widgets: widgets.map { |widget| {id: widget.filter_id.to_s, widget_data: stub_data[widget.filter_id.to_s.to_sym]} }}
    end

    def gamification_response_pattern(widgets, stub_data)
      widgets.map { |_| {id: rand(100), widget_data: stub_data.values.first} }
      widgets.to_s
    end

    def fetch_bar_chart_stub(widgets)
      stub_data = []
      widgets.map(&:config_data).each do |config|
        stub_data << {
            total: 125,
            doc_counts: {
                name: {
                    buckets: [{key: 3, doc_count: 45}, {key: 2, doc_count: 29}, {key: 11, doc_count: 25}, {key: 8, doc_count: 18}, {key: 12, doc_count: 8}]
                }
            },
            group_by: config[:categorised_by]
        }
      end
      stub_data
    end

    def bar_chart_response_pattern(widgets, stub_data)
      widgets.each_with_index.map do |widget, i|
        {
            id: widget.id,
            widget_data: {
                group_by: widget.config_data[:categorised_by],
                data: stub_data[i][:doc_counts]['name']['buckets'].map { |stub| {name: stub['key'], data: [stub['doc_count']]} }
            }
        }
      end
    end

    def bar_chart_data_es_response_stub(widget, choices = [2, 8, 4, 14, 5, 9, 12, 22, 11])
      [{
           total: 143,
           doc_counts: {
               name: {
                   doc_count_error_upper_bound: 0,
                   sum_other_doc_count: 0,
                   buckets: [
                       {key: choices[0], doc_count: 40},
                       {key: choices[1], doc_count: 21},
                       {key: choices[2], doc_count: 11},
                       {key: choices[3], doc_count: 10},
                       {key: choices[4], doc_count: 8},
                       {key: choices[5], doc_count: 6},
                       {key: choices[6], doc_count: 4},
                       {key: choices[7], doc_count: 2},
                       {key: choices[8], doc_count: 1}
                   ]
               }
           },
           group_by: widget.config_data['categorised_by']
       }]
    end

    def bar_chart_data_response_pattern(widget, choices = [2, 8, 4, 14, 5, 9, 12, 22, 11])
      {
          data: [
              {data: [40], name: choices[0]},
              {data: [21], name: choices[1]},
              {data: [11], name: choices[2]},
              {data: [10], name: choices[3]},
              {data: [8], name: choices[4]},
              {data: [6], name: choices[5]},
              {data: [4], name: choices[6]},
              {data: [2], name: choices[7]},
              {data: [1], name: choices[8]}
          ],
          group_by: widget.config_data['categorised_by']
      }
    end

    def trend_card_reports_response_stub(t_count = '50', f_count = '40')
      result = [{
                    result: [
                        {range_benchmark: 'f', count: f_count},
                        {range_benchmark: 't', count: t_count}
                    ]
                }]
      [result, nil, nil]
    end

    def trend_card_preview_response_pattern(stub)
      {
          data: [
              {range_benchmark: 'f', count: stub[0][0]['result'][0][:count]},
              {range_benchmark: 't', count: stub[0][0]['result'][1][:count]}
          ]
      }
    end

    def fetch_trend_card_stub(widgets)
      stub_data = []
      widgets.each do |_widget|
        stub_data << {
            result: [
                {range_benchmark: 'f', count: rand(100)},
                {range_benchmark: 't', count: rand(100)}
            ],
            index: nil
        }
      end
      [stub_data, nil, nil]
    end

    def trend_card_response_pattern(widgets, stub_data)
      widgets.each_with_index.map do |widget, i|
        {
            id: widget.id,
            widget_data: stub_data[0][i]['result']
        }
      end
    end

    def set_filter_visibility(account, user, visibility, group_id = nil)
      filter_id = rand(1..4)
      visibility_record = {user_id: user.id, visibility: visibility, group_id: group_id}
      db_record = account.user_accesses.filter_accesses.find_by(accessible_id: filter_id)
      db_record.update(visibility_record)
      filter_id
    end

    def widget_builder(options = {})
      { name: options[:name],
        type: options[:type],
        module_type: options[:module_type],
        width: options[:width],
        height: options[:height],
        x: options[:x],
        y: options[:y],
        config_data: {
          filter_id: options[:filter_id],
          sub_filter_id: options[:sub_filter_id],
          category: options[:category],
          group: options[:group],
          threshold_min: options[:threshold_min],
          threshold_alert: options[:threshold_alert],
          color: options[:color]
        }
      }
    end

    def create_achievement_widget(dashboard)
      widget = dashboard.widgets.new(name: 'Achievements widget', widget_type: WIDGET_MODULE_TOKEN_BY_NAME['achievement'], module_type: MODULE_NAME_VS_TYPE[:other], filter_id: nil)
      widget.save(validate: false)
      widget
    end

    def all_tickets_by_workspace
      {
        39 => {
          filter_type: 'all_tickets',
          category_type: 'workspace_id',
          category_label: 'Workspace',
          field_type: 'default_workspace',
          datasource: nil,
          items_count: 69,
          module_url: '/a/tickets/view/',
          module_type: 'tickets',
          default_field: true,
          chart_details: [
            { id: 2, count: 63, label: 'IT'},
            { id: 4, count: 4,  label: 'Facilities'},
            { id: 3, count: 2,  label: 'HR'}
          ]
        }
      }
    end

    def create_filter(filter_type, options = {})
      wf_model = "Itil::#{filter_type}".constantize
      filter_class = "Itil::Filters::Custom#{filter_type}Filter".constantize

      params = {
        filter_name: "Sample #{filter_type} Filter #{Time.zone.now}",
        data_hash: options[:query_hash] || [
          { condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months' }
        ],
        wf_model: wf_model
      }

      filter = filter_class.deserialize_from_params(params)
      filter.visibility = {
        visibility: options[:visibility] || Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        user_id: options[:user_id] || @agent.id,
        group_id: nil
      }
      filter.workspace_id = options[:workspace_id] || nil
      filter.save
      filter
  end
  end
end
