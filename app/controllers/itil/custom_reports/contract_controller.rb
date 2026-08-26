class Itil::CustomReports::ContractController < Itil::CustomReportsController 

  before_action { |c| c.requires_feature MODULE_VS_FEATURE["contract"] }

  include Itil::CustomReports::Contract::PropertiesHelper
  include Itil::CustomReports::Constants::ContractConstants


  def current_module
    @current_module = MODULE_NAME_BY_KEY[6]
  end


  def fetch_option_list
    list= [["-1", I18n.t('none')]]
    field_type = params[:field_type].to_sym
    if FILTER_AJAX_DOMTYPE_BY_FIELDTYPE.keys.include? field_type
      case field_type
        when :default_product
          list += get_product_list
        when :default_vendor
          list += get_vendor_list
      end
    end
    render :json => list.to_json
  end

  def get_dashboard_count
    @c_report = current_account.custom_reports.find_by(module_type: 6, is_default: true) || Itil::CustomReport.new
    data = get_chart_data
    count = 0;
    if (data.present? and data[:graph].present?)
      data[:graph][:data_series].each do |data_row|
        count = data_row[:count] if data_row[:name].eql?("Non Compliant")
      end
    end
    render(json: {non_compliance_count: count, def_report_id: @c_report.id}, status: 200)
  end

  def get_mandatory_fields
    [{:name => "product_id", :label => I18n.t('custom_reports.contract.field.product_id'),    :field_type => "general_product_id"}]
  end

end
