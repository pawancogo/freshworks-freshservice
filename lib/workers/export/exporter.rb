class Workers::Export::Exporter
  include Rails.application.routes.url_helpers
  include HashUtil

  attr_reader :export_params

  def initialize(export_params)
    @export_params = export_params
  end

  def export
    begin
      initialize_params
      init_current_account
      set_current_user
      check_and_create_export
      result = export_file
      if !result[:is_data_present]
        send_no_export_data_email
      else
        build_file(result[:file_string]) 
        send_export_data_mail
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
      @item.failure!(e.message + "\n" + e.backtrace.join("\n"))
    end
  end

  private

  def export_file
    file_string = ""
    Sharding.run_on_replica do
      file_string = send("#{export_params[:format]}_export")
    end
    {
      :file_string => file_string,
      :is_data_present => is_data_present?
    }
  end
	
	def init_current_account
    @current_account = Account.current
  end

  def initialize_params
    @export_type = export_params[:export_type].singularize
    export_params.symbolize_keys!
    file_formats = ['csv', 'xls', 'pdf']
    export_params[:format] = file_formats[0] unless file_formats.include? export_params[:format]
    @fields = export_params[:export_fields]
  end
 
  def set_current_user
    user = @current_account.users.find(export_params[:current_user_id])
    user.make_current
    TimeZone.set_time_zone
    @current_user = User.current
  end

  def check_and_create_export
    limit_data_exports
    @item = @current_account.data_exports.new(
                :source => DataExport::EXPORT_TYPE[@export_type.to_sym], 
                :user_id => @current_user.try(:id),
                :status => DataExport::EXPORT_STATUS[:started]
              )
    @item.save
  end

	def limit_data_exports
    acc_ticket_export = @current_user.data_exports.of_type(@export_type)
    acc_ticket_export.first.destroy if acc_ticket_export.count >= DataExport::TICKET_EXPORT_LIMIT
  end

	def build_file file_string
    write_file(file_string)
    @item.file_created!
    build_attachment(file_path)
    remove_export_file(file_path)
  end
 
  def write_file file_string
    File.open(file_path , "wb") do |f|
      f.write(file_string)
    end
  end
 
  def file_path
    @file_path ||= begin
      output_dir = "#{Rails.root}/tmp" 
      FileUtils.mkdir_p output_dir
      file_path = "#{output_dir}/#{file_name}"
      file_path
    end
  end
 
  def file_name
    "#{@export_type}_export_#{@current_account.id}_#{@current_user.id}.#{export_params[:format]}"
  end
 
  def escape_html(val)
    (val.blank? || val.is_a?(Numeric) || val.is_a?(Time)) ? val : CGI::unescapeHTML(val.to_s).gsub(/\s+/, " ")
  end
  
  def remove_export_file(file_path)
    FileUtils.rm_f(file_path)
    @item.completed!
  end
 
  def build_attachment(file_path)
    file = File.open(file_path,  'r')
    attachment = @item.build_attachment(:content => file,  :account_id => @current_account.id)
    attachment.save!
    @item.file_uploaded!
  end
 
  def hash(export_id)
    hash = digest_hash("#{export_id}#{Time.now.to_f}")
    @item.save_hash!(hash)
    hash
  end
 
  def hash_url
    Rails.application.routes.url_helpers.download_file_url( source: @item.source, token: hash(@item.id), 
      host: @current_account.host, protocol: @current_account.url_protocol)
  end

  def is_data_present?
    !@no_export_data
  end

  def send_no_export_data_email
    DataExportMailer.no_export_data({
      :user => @current_user,
      :domain => @current_account.host,
      :export_type => @export_type,
      :start_date => (export_params[:start_date]).to_date,
      :end_date => (export_params[:end_date]).to_date,
      :account => @current_account
    }).deliver_custom
    @item.destroy
  end

  def send_export_data_mail
    DataExportMailer.data_export({
      :user => @current_user, 
      :domain => @current_account.host, 
      :url => hash_url,
      :export_type => @export_type,
      :start_date => (export_params[:start_date]).to_date,
      :end_date => (export_params[:end_date]).to_date,
      :account => @current_account
    }).deliver_custom
  end

  def csv_export
    record_headers = form_headers
    csv_string = CSV.generate do |csv|
      csv << record_headers
      export_data(csv)
    end
    csv_string
  end

  def xls_export
    @headers = form_headers
    @records = export_data
    ERB.new(File.read("#{Rails.root}/app/views/export/export_csv.xls.erb")).result(binding)
  end

  def export_data(records=[])
    @no_export_data = true
    @records = records
    headers = delete_invisible_fields
    batch_process headers
    @records
  end

  #Returns hash of format: { value => field_type}, Ex:{"description" => nil, "test_date_1" => "custom_date",...}
  def allowed_fields
    @allowed_fields ||= begin
      Hash[*(export_fields.collect do |key| 
        [key[:value], key[:type]].concat( nested_fields_values(key) )
      end).flatten]
    end
  end

  # Format -> {:value => "level1_2", :levels => [{:name => "level2_2", :field_type => "nested_child",..},{:name => "level3_2" , :field_type => "nested_child",..}]......} 
  def nested_fields_values(key)
    return [] unless key[:type] == "nested_field"
    key[:levels].collect {|lvl| [lvl[:name], lvl[:field_type] ] }
  end


  def delete_invisible_fields
    @clean_fields ||= begin
      headers = get_fields_keys
      headers.delete_if{|header_key|
        !allowed_fields.include?(header_key)
      }
      headers
    end
  end

  def strip_formula_injection(data)
    # To avoid formula execution in Excel - Removing any preceding @,=,+,- in any field
    (data.blank? || data.is_a?(Numeric) || data.is_a?(Time)) ? data : data.to_s.gsub(/^[@=+-]*/, "")
  end
end