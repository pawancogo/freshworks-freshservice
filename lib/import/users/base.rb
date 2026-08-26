class Import::Users::Base
  include Helpdesk::ToggleEmailNotification
  include ImportCsvUtil

  def initialize(params)
    @failure_array = []
    @field_label = {}
    @params = params
    @created = @updated = 0
    @type = params[:type]
    set_current_user
  end

  def import
    read_file @agent_import_params[:file_location]
    I18n.locale = (User.current and User.current.language) ? User.current.language : Account.current.language
    mapped_fields
    build_csv_file unless @failure_array.blank?
    UserNotifier.notify_agents_import(mailer_params).deliver_custom #changed method invokation for Rails2
  rescue => e
    NewRelic::Agent.notice_error(e)
    Rails.logger.info("$$$$$$$$$$$ Error in #{@type}_import ::#{e.message}\n#{e.backtrace.join("\n")} $$$$$$$$$")
    UserNotifier.notify_agents_import(mailer_params(true)).deliver_custom #changed method invokation for Rails2
  ensure
    (item_import = current_account.users_import) && item_import.destroy
    enable_user_activation(current_account)
    I18n.locale = I18n.default_locale
    cleanup_file
  end

  private

  def mapped_fields
    @csv_headers = @rows.shift
    @rows.each.with_index(ROW_NUM) do |row,row_index|
      @failed_items = {}
      assign_field_values row
      convert_user_or_add_agent if @failed_items.blank?
      if @failed_items.present?
        @failed_items[:row_index] = row_index
        @failed_items[:agent_email] = @params_hash[:agent][:email]
        @failure_array.push(@failed_items)
      end
    end    
  end

  def evaluate_check_box(field_name, field_value)
    set_failed_item(field_name, I18n.t("flash.import.errors.true_or_false")) unless  CommonConstants::CHECK_BOX_VAL.include?(field_value.to_s.strip.downcase)
  end

  def assign_field_values row
    item_params = {}    
    @agent_import_params[:fields].map { |field| item_params.merge!(:"#{field[0]}" => row[field[1].to_i]) }
    @params_hash = { :"#{@type}" => item_params }
    default_validations
  end

  def set_current_user
    @current_user = (current_account.user_emails.user_for_email(@params[:email])).make_current
    disable_user_activation(current_account)
  end

  def current_user
    @current_user
  end

  def current_account
    @account ||= (Account.current || Account.fetch_by_id(params[:account_id]))
  end

# Building csv file for failed items.

  def build_csv_file
    csv_string = CSVBridge.generate do |csv|
      csv << ERROR_CSV_HEADERS
      @failure_array.each do |item|
        item.except(:row_index, :agent_email).each do |attr_name, error_encountered|
          value_prov = @rows[item[:row_index] - ROW_NUM][@agent_import_params[:fields][attr_name].to_i]
          csv << [item[:row_index], item[:agent_email], @field_label[attr_name], value_prov, error_encountered] 
        end
      end  
    end
    write_file(csv_string)
  end

  def write_file file_string
    File.open(failed_file_path , "wb") do |f|
      f.write(file_string)
    end
  end

  def failed_file_path
    @failed_file_path ||= begin
      output_dir = "#{Rails.root}/tmp" 
      FileUtils.mkdir_p output_dir
      file_path = "#{output_dir}/#{failed_file_name}"
      file_path
    end
  end

  def failed_file_name
    "failed_#{@agent_import_params[:file_name]}"
  end

  def failed_file_size
    File.size(failed_file_path)
  end

  def mailer_params corrupted = false
    hash = { 
      user: @current_user, 
      type: @type.pluralize, 
      created_count: @created,
      updated_count: @updated,
      converted_count: @converted,
      failed_count: @failure_array.count, 
      imported_file_name: @agent_import_params[:file_name],
      total: @rows.count
    }

    if corrupted
      hash.merge!(corrupted: true)
    else
      # Attachment(csv file) will not be send, if the file is more than 1MB
      hash.merge!(file_path: failed_file_path, file_name: failed_file_name) unless @failure_array.blank? || failed_file_size > Import::Users::AgentUtil::FIVE_MEGABYTE 
      hash.merge!(import_success: true) if @failure_array.blank?
    end
    hash
  end

  def cleanup_file
    FileUtils.rm_f(failed_file_path) unless @failure_array.blank?
    CloudAdapter::Storage.delete(@agent_import_params[:file_location], S3_CONFIG[:bucket])
  end

  def valid_json?(json)
    JSON.parse(json)
    return true
  rescue JSON::ParserError
    return false
  end

  def union_privileges(roles)
    roles.map { |r| r.privileges.to_i }.inject(0, :|)
  end
end