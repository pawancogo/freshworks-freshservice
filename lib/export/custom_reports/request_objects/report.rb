# frozen_string_literal: true
class Export::CustomReports::RequestObjects::Report < Blueprinter::Base
  view :base do
    field :isPublic do |_cr, _options|
      _options[:isPublic] || false
    end

    association :reportSchedule, default: nil, blueprint: Export::CustomReports::RequestObjects::Schedule do |_cr, _options|
      _options[:reportSchedule]
    end
  end

  view :create do
    include_view :base

    field :description, unless: -> (cr, _options) { cr.description.blank? } do |cr, _options|
      {
        blocks: [
          {
            key: 'd8mml',
            text: cr.description,
            type: 'unstyled',
            depth: 0,
            inlineStyleRanges: [],
            entityRanges: [],
            data: {}
          }
        ],
        entityMap: {},
        showDescription: true
      }
    end

    association :ownedBy, default: nil, blueprint: Export::CustomReports::RequestObjects::User do |_cr, _options|
      Account.current.system_user_from_cache
    end

    field :name do |cr, _options|
      "#{Export::CustomReports::Constants::Common::MODULE_LABEL_BY_KEY[cr.module_type]} #{Export::CustomReports::Constants::Common::MIGRATED_REPORT_NAME_PREFIX} #{cr.name}".strip[0, 500]
    end

    association :createdBy, blueprint: Export::CustomReports::RequestObjects::User do |_cr, _options|
      Account.current.system_user_from_cache
    end

    field :resourceId do |cr, options|
      options["attribute_handler_#{cr.module_name}"] ||= Export::CustomReports::Helpers::CommonHelperMethods.attribute_map_handler(cr.module_name, cr.filter_hash, options[:fallback_account_ids])
      attribute_handler = options["attribute_handler_#{cr.module_name}"]
      options[:resource_id] = attribute_handler.fetch_resource_id
      options[:resource_id]
    end

    association :widgets, default: [], blueprint: Export::CustomReports::RequestObjects::Widget, view: :create do |cr, options|
      return [] if cr.filter_hash.blank?
      widgets = []
      %w[Chart Table].each_with_index do |chart_type, index|
        prefix = chart_type.eql?('Table') ? 'Tabular Data' : 'Chart'
        report_name = (!!options[:new_widget_name]) ? "#{prefix} - #{cr.name}" : "CR #{chart_type} - #{cr.name}"
        widget_params = {
          existing_id: index + 1,
          name: "#{report_name}",
          filter_hash: options[:transformation_helper].transformed_filter_params(cr),
          chart_type: chart_type.eql?('Table') ? 'tabular' :
                        Export::CustomReports::Constants::Common::ANALYTICS_CHART_TYPE_BY_ID[cr.chart_metrics.first[:chart_type]],
          module_name: cr.module_name,
          module_type: cr.module_type
        }
        widget_params.merge!(chart_params: cr.chart_metrics)
        widget_params.merge!(table_params: cr.attributes_list) if chart_type.eql?('Table')
        widget_params.merge!(schedule_params: Export::CustomReports::Helpers::CommonHelperMethods.schedule_for_migration(cr)) if cr.scheduled_tasks.present?
        options["#{widget_params[:chart_type]}_metric_builder"] = Export::CustomReports::Helpers::MetricsBuilderFactory.create_metrics_builder(widget_params, cr.module_name, Export::CustomReports::Constants::Common::ANALYTICS_CHART_TYPE_BY_ID[cr.chart_metrics.first[:chart_type]], options["attribute_handler_#{cr.module_name}"], options[:transformation_helper])
        widgets << widget_params
      end
      widgets
    end

    # association :lastModifiedBy, blueprint: Export::CustomReports::RequestObjects::User do |cr, options|
    #   options[:modified_by] || cr.user
    # end

    # This is hardcoded as the page title is constant for all the reports
    # widget ids are the dummy widget ids which are generated while forming the widgets
    association :layout, blueprint: Export::CustomReports::RequestObjects::Layout, view: :custom_report do |_cr, _options|
      [{ page_title: 'CR Page 1', widget_ids: [1, 2] }]
    end

    association :nestedFilter, blueprint: Export::CustomReports::RequestObjects::NestedFilter, view: :custom_report do |_cr, _options|
      nil
    end

    field :reportSubscribes do |_cr, options|
      options[:report_subscribes] || []
    end
  end

  view :edit do
    include_view :base
    field :existingId  do |_cr, _options|
      _options[:report_id]
    end

    association :createdBy, blueprint: Export::CustomReports::RequestObjects::User do |cr, _options|
      User.where(id: cr.user_id).first || Export::CustomReports::Helpers::CommonHelperMethods.fetch_account_admin_user
    end

    association :ownedBy, default: nil, blueprint: Export::CustomReports::RequestObjects::User do |cr, _options|
      User.where(id: cr.user_id).first || Export::CustomReports::Helpers::CommonHelperMethods.fetch_account_admin_user
    end

    association :widgets, unless: -> (_cr, _options) { _options[:widgets].nil? || _options[:widgets].blank? }, blueprint: Export::CustomReports::RequestObjects::Widget, view: :edit do |cr, _options|
      widgets = []
      _options[:widgets].each do |widget|
        widget_params = {}
        widget_params[:existing_id] = widget
        widget_params.merge!(schedule_params: { isActive: _options[:should_activate_schedule].nil? ? false : _options[:should_activate_schedule] }) if cr.scheduled_tasks.present?
        widgets << widget_params
      end
      widgets
    end
  end

  # default report view related blueprinter views begins
  view :default_view_base do

    field :isPublic do |_cr, options|
      options[:is_public] || false
    end

    field :name do |cr, _options|
      report_name = cr[:name].dup
      report_name.gsub!(/Department/, 'Customer') if Account.current.msp_enabled?
      report_name.gsub!(/department/, 'customer') if Account.current.msp_enabled?
      report_name.strip[0, 500]
    end

    field :resourceId do |_cr, options|
      resource_id_tkt = options[:tkt_attribute_obj]&.fetch_resource_id('helpdesk_ticket')
      resource_id_tkt
    end

    field :description, unless: -> (_cr, _options) { _cr[:description].blank? } do |cr, _options|
      {
        blocks: [
          {
            key: 'd8mml',
            text: cr[:description],
            type: 'unstyled',
            depth: 0,
            inlineStyleRanges: [],
            entityRanges: [],
            data: {}
          }
        ],
        entityMap: {},
        showDescription: true
      }
    end

    field :nestedFilter do |_cr, options|
      {
        "filtersMap": {
          "1": {
            "attribute": {
              "id": options[:tkt_attribute_obj]&.fetch_attribute_id('Date Range')['attributeId'],
              "label": 'Date Range',
              "dataType": 'Timestamp',
              "type": 'DATEFILTER'
            },
            "operator": 'IN_THE_LAST',
            "filterValue": {
              "type": 'TIMEDURATION',
              "value": 30,
              "unit": 'DAYS'
            }
          }
        },
        "equation": '(1)',
        "nestedFilterModule": 'REPORTGROUP',
        "updatable": true
      }
    end

    field :layout do |cr, _options|
      [
        {
          "title": cr[:page_layout][:title], # 'Comparison and Top N analysis'
          "layout": nil,
          "reportIds": nil,
          "layoutMode": {
            "mode": 'Landscape',
            "aspectRatio": {
              "width": cr[:page_layout][:width],
              "height": cr[:page_layout][:height]
            },
            "gridMode": 'SHOW_GRID_ON_SNAP'
          },
          "applyDateRangeDimensionToPageReports": true,
        }
      ]
    end

    association :ownedBy, default: nil, blueprint: Export::CustomReports::RequestObjects::User do |_cr, options|
      options[:user]
    end

    association :createdBy, blueprint: Export::CustomReports::RequestObjects::User do |_cr, options|
      options[:user]
    end

    field :reportSubscribes do |_cr, _options|
      nil
    end
  end

  view :default_view do
    include_view :default_view_base

    # association :widgets, default: [], blueprint: Export::CustomReports::RequestObjects::Widget, view: :default_view do |cr, options|
    #   widgets_params_list = []
    #   cr[:widgets].each do |widget|
    #
    #   end
    #   widgets_params_list
    # end
  end
  # default report view related blueprinter views ends
end
