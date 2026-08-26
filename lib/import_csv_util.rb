# encoding: utf-8
require 'csv'
require 'set'

module ImportCsvUtil

  ONE_MEGABYTE  = 1000000
  CUSTOMER_TYPE = ["contact", "company"]
  TIMEZONES = ActiveSupport::TimeZone.all.map(&:name).freeze
  LANGUAGES = I18n.available_locales.map(&:to_s).freeze
  TIMEFORMATS = FsTimeFormat::TIME_FORMATS.values.freeze
  LICENSE_TYPES = Agent::LICENSE_TYPE_REVERSE_MAPPING.keys.freeze
  ERROR_CSV_HEADERS = ["Row Number", "Primary Email", "Attribute Name", "Value Provided", "Error Encountered"].freeze
  ROW_NUM = 2
  TRUTHY_VALUES = Set["true", "t", "1", "yes", "y", "on"].freeze

  #------------------------------------Customers include both contacts and companies-----------------------------------------------
  #-----------------------------------  This file is used for agent import as well ------------------------------------------------

  def import_fields
    Rails.logger.debug("Import File uploaded :: #{params[:file]}")
    store_file
    read_file session[:map_fields][:file_path],true
    @fields = transform_fields_for_mapping
  end

  def store_file(import_key = :map_fields)
    file_field = params[:file]
    file_path  = "import/#{Account.current.id}/#{params[:type]}/#{Time.now.to_i}/#{file_field.original_filename}"

    CloudAdapter::Storage.store(file_path, file_field.tempfile, S3_CONFIG[:bucket], content_type: file_field.content_type)

    session[import_key] = {}
    session[import_key][:file_name] = file_field.original_filename
    session[import_key][:file_path] = file_path
  end

  def read_file(file_location, header = false)
    @rows = []
    CSVBridge.parse(content_of(file_location,S3_CONFIG[:bucket])) do |row|
      next if row.blank?
      @rows << row
      break if header && @rows.size == 2
    end
  rescue => e
    Rails.logger.error "Error while reading csv data ::#{e.message}\n#{e.backtrace.join("\n")}"
    NewRelic::Agent.notice_error(e, {:description => "The file format is not supported. Please check the CSV file format!"})
    raise e
  end

  def cleanup_file(file_path)
    CloudAdapter::Storage.delete(file_path, S3_CONFIG[:bucket])
  end 

  def file_info
    @file_name = session[:map_fields][:file_name]
    @file_location = session[:map_fields][:file_path]
  end

  def header_hash(rowarray)
    rowarray.each_with_index.map { |x,i| [x,i] }
  end

  def content_of file_location,bucket_name
    csv_file = CloudAdapter::Storage.read(file_location, S3_CONFIG[:bucket])
    csv_file.force_encoding('utf-8').encode('utf-16', :undef => :replace, :invalid => :replace, :replace => '').encode('utf-8')
  end

  def date_valid_iso? value
      date_result = ((value =~ CommonConstants::ISO_DATE_REGEX) && Date.iso8601(value) && Date.parse(value)).present? rescue false
  end

  def html_amp_sanitize(value)
		RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(value).try(:gsub, '&amp;', '&'))
  end

  # Converts a string representation of a boolean to an actual boolean value.
  def string_to_boolean(boolean_string)
    # Return false for nil or non-string inputs
    return false unless boolean_string.is_a?(String)

    # Clean the string and check if it's in our set of truthy values
    TRUTHY_VALUES.include?(boolean_string.strip.downcase)
  end

  private

    def transform_fields_for_mapping
      mapped_fields = []
      if params[:type] == 'contact' && !Account.current.old_sandbox?
        fields = Current.original_user ? Account.current.contact_form.contact_fields : User.current.editable_contact_fields
      else
        fields = current_account.send("#{params[:type]}_form").contact_fields
      end
      fields.each do |fld|
        is_email = (fld.name == "email")
        mapped_fields << { name: fld.name, label: is_email ? I18n.t("ticket_fields.fields.primary_email") : fld.label , required_for_agent: fld.required_for_agent }
        mapped_fields << {:name => "secondary_emails", :label => I18n.t("itil.requester_import.secondary_emails"), :required_for_agent => false} if is_email
      end
      mapped_fields
    end

    def fields_mapped?
      clean_params 
      !params[:fields].blank?
    end

    def clean_params
      @field_params = params[:fields]
      @field_params&.delete_if { |_key, value| value.blank? }
      session.delete(:map_fields)
    end
end 