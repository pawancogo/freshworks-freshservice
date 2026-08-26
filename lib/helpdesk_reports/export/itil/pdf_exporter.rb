class HelpdeskReports::Export::Itil::PdfExporter < HelpdeskReports::Export::Itil::Base
  
  include Rails.application.routes.url_helpers

  def initialize(export_params)
    @file_format = "pdf"
    super(export_params)
  end

  private

  def add_to_records(rows)
    @no_export_data = false
    @records ||= []
    if group_by_present?
      rows.each do |group|
        if @records.size > 0 && @records.last[@group_by_attr] == group[@group_by_attr]
          group[:elements].each { |row| @records.last[:elements] << row }
        else
          @records << group
        end
      end
    else
      rows.each {|row| @records << row }
    end
  end

  def perform_export
    # table
    @no_export_data = false
    transformed_filter = get_transformed_filter
    table_result = export_data
    # graph
    get_c_report
    result_set = get_chart_data
    graph_data_hash = result_set[:graph] || {}
    title = result_set[:title]
    graph_data_hash[:is_pdf] = true

    av = ActionView::Base.new(nil, {}, nil)
    av.view_paths = ActionController::Base.view_paths
    av.view_paths << "app/views"

    # need these in case your view constructs any links or references any helper methods.
    av.class_eval do
      include Rails.application.routes.url_helpers
      include ApplicationHelper
      include Itil::CustomReportsHelper
    end

    graph_data_hash[:default_trend] = export_params[:default_trend]
    #vel- make the data fetching call to DB from partial file & render it part by part. discuss with me when you start this. we should fix this
    pdf_html = av.render template: 'sections/generate_report_pdf',
    formats: [:pdf],
    layout: 'layouts/report/itil_custom_report_pdf',
    locals: {
      c_report: @c_report,
      title: title,
      graph_data_hash: graph_data_hash,
      table_result: table_result,
      transformed_filter: transformed_filter
    }
    # use wicked_pdf gem to create PDF from the doc HTML
    pdf_string = WickedPdf.new.pdf_from_string(pdf_html, get_page_props(@c_report.attributes_list[:attr_list].size).merge!(javascript_delay: 2000))
  end

  def get_page_props(table_colums_size)
    case table_colums_size
    when 0..10
      {
        :page_size => "A3"
      }
    when 11..20
      {
        :page_size => "A0"
      }
    else
      {
        :page_width => 1189 * 2,
        :page_height => 841
      }
    end
  end

end
