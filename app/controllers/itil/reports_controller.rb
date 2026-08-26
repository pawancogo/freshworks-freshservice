class Itil::ReportsController < ApplicationController
  include ReadsToSlave
  include Reports::FeatureCheck
  before_action :set_selected_tab, :set_categories, :set_mod_name, only: [:index, :fetch_reports_list]
  helper Itil::CustomReportsHelper

  def index
    @reports = Itil::CustomReport.search(nil, @current_module)
    if @current_module.eql?("ticket") && Itil::CustomReport.add_default_ticket_reports?
      @reports = Itil::CustomReport.search_default_ticket_reports + @reports
    end
  end

  def fetch_reports_list
    search_term = RailsFullSanitizer.sanitize(params[:search_term].to_s)
    @reports = Itil::CustomReport.search(search_term, params[:module_type])
    if Itil::CustomReport.add_default_ticket_reports? && (params[:module_type].eql?("ticket") || params[:module_type].blank?)
      @reports = Itil::CustomReport.search_default_ticket_reports(search_term) + @reports
    end
    @search_result_label = ((@reports.count > 1 ? t('custom_reports.search.result_label.plural') : t('custom_reports.search.result_label.singular')) % {:count => @reports.count, :search_term => search_term}).html_safe if search_term.present?
    respond_to do |format|
      format.js
    end
  end

  private

  def set_categories
    @report_categories = Itil::CustomReport.get_module_name_by_key
    if Itil::CustomReport.add_default_ticket_reports? && !@report_categories.has_key?(1)
      @report_categories = Hash[1,"ticket"].merge(@report_categories)
    end
    @report_categories.delete(6)   #To Do @biv
  end

  def set_selected_tab
    @selected_tab = :standard_reports
  end

  def set_mod_name
    @current_module = params[:module_type].present? ? params[:module_type] : @report_categories.first[1]
  end
end