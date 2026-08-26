class Import::Customers::Base
  include Helpdesk::ToggleEmailNotification
  include ImportCsvUtil
  include Freshid::V2::HelperMethods
  include Itil::OthersRedis

  #------------------------------------Customers include both contacts and companies-----------------------------------------------

  def initialize(params)
    @field_label = {}
    @failure_array = []
    @params = params
    @default_field_names = []
    @created = @updated = 0
    @customer_params = params[:customers].symbolize_keys!
    @type = params[:type].eql?("company") ? "company" : "user"
    set_current_user
  end

  def import
    @redis_last_updated = Time.now.to_i - 60
    read_file @customer_params[:file_location]
    I18n.locale = (User.current and User.current.language) ? User.current.language : Account.current.language
    mapped_fields
    build_csv_file unless @failure_array.blank?
    notify_via_email
  rescue => e
    NewRelic::Agent.notice_error(e)
    puts "Error in #{@params[:type]}_import ::#{e.message}\n#{e.backtrace.join("\n")}"
    notify_via_email(true)
  ensure
    update_redis_key
    (item_import = current_account.users_import) && item_import.destroy
    enable_user_activation(current_account)
    I18n.locale = I18n.default_locale
    set_others_redis_expiry(@params[:redis_key], 180)
    cleanup_file
  end

  def notify_via_email(corrupted = false)
    UserNotifier.notify_customers_import(mailer_params(corrupted)).deliver_custom # changed method invokation for Rails2
  end

  private

  def update_redis_key
    return if @params[:redis_key].blank?

    set_others_hash_keys(@params[:redis_key], [:total, @rows.count, :created, @created, :updated, @updated, :failed, @failure_array.count])
    @redis_last_updated = Time.now.to_i
  end

  def mapped_fields
    @csv_headers = @rows.shift
    @rows.each.with_index(ROW_NUM) do |row,row_index|
      update_redis_key if Time.now.to_i - @redis_last_updated > 60
      @failed_items = {}
      assign_field_values row
      unless @failed_items.present?
        save_item(row,row_index)
      else
        @failed_items[:row_index] = row_index
        @failed_items[:contact_email] = @params_hash[:user][:email]
        @failure_array.push(@failed_items)
      end
    end
  end

  def assign_field_values row
    item_params = {}
    custom_field_params = {}
    @customer_params[:fields].map { |field| @default_field_names.include?(field[0]) ? 
        item_params.merge!(:"#{field[0]}" => row[field[1].to_i]) : custom_field_params.merge!(:"#{field[0]}" => row[field[1].to_i]) }

    @params_hash = { :"#{@type}" => item_params.merge(:custom_field => custom_field_params) }
    default_validations
  end

  def save_item(row, row_index)
    user_params = @params_hash[:"#{@type}"]
    unless @item.nil?
      set_validatable_custom_fields
      (user_params[:deleted] ? @item.deactivate_contact! : @item.reactivate_contact!) if user_params.key?(:deleted) && !@item.deleted.eql?(user_params[:deleted]) && !@item.agent?
      @sec_emails = @item.user_emails.where(primary_role: false).map(&:email) if Account.current&.login_with_alias?
      user_update_status = update_user(user_params)
      @updated += 1 if user_update_status
    else
      @item = current_account.send("#{@type.pluralize}").new
      set_validatable_custom_fields
      @created += 1  if send("create_imported_#{@params[:type]}")
    end
  end

  def update_user(user_params)
    if @type.eql?('user') && current_account.freshid_org_v2_enabled?
      UserUpdateService.new({ user_params: user_params, user_id: @item.id, sec_emails_param: @sec_emails, options: {validatable_custom_fields: @item.validatable_custom_fields&.dig(:fields) }}).call
    else
      @item.update(user_params)
    end
  end

  def set_current_user
    @current_user = (current_account.user_emails.user_for_email(@params[:email])).make_current
    @current_form = current_account.send("#{@params[:type]}_form")
    @cf_type = @current_form.custom_fields
    disable_user_activation(current_account)
  end

  def current_account
    @account ||= (Account.current || Account.fetch_by_id(params[:account_id]))
  end

  def set_validatable_custom_fields
    @item.validatable_custom_fields = { :fields => @cf_type, :error_label => :label }
  end

  def set_failed_item(field_name, error_code, args = {})
    error_val = I18n.t(error_code, **args)
    final_error_val = field_name.in?([:secondary_emails, :email, :multiple, :workspace_id]) ? error_val : "#{@field_label[field_name]} " + "#{error_val}"
    @failed_items[field_name] = @failed_items[field_name].blank? ? final_error_val : @failed_items[field_name] + "\n#{final_error_val}"
  end

  def evaluate_check_box(field_name, params_hash)
    params_hash[field_name] = params_hash[field_name].to_s.strip.downcase
    set_failed_item(field_name, I18n.t("flash.import.errors.true_or_false")) unless CommonConstants::CHECK_BOX_VAL.include?(params_hash[field_name])
  end

# Building csv file for failed items.

  def build_csv_file
    csv_string = CSVBridge.generate do |csv|
      csv << ERROR_CSV_HEADERS
      @failure_array.each do |item|
        item.except(:row_index, :contact_email).each do |attr_name, error_encountered|
          value_provided_in_csv = !(attr_name == :multiple) ? @rows[item[:row_index] - ROW_NUM][@customer_params[:fields][attr_name.to_s].to_i] : nil
          csv << [item[:row_index],item[:contact_email],@field_label[attr_name],value_provided_in_csv,error_encountered] 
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
    "failed_#{@customer_params[:file_name]}"
  end

  def failed_file_size
    File.size(failed_file_path)
  end

  def mailer_params corrupted = false
    hash = {
      user: @current_user,
      type: @params[:type].pluralize,
      created_count: @created,
      updated_count: @updated,
      failed_count: @failure_array.count,
      imported_file_name: @customer_params[:file_name],
      total: @rows.count
    }

    if corrupted
      hash.merge!(:corrupted => true)
    else
      # Attachment(csv file) will not be send, if the file is more than 1MB
      hash.merge!(:file_path => failed_file_path, :file_name => failed_file_name) unless @failure_array.blank? || failed_file_size > ONE_MEGABYTE 
      hash.merge!(:import_success => true) if @failure_array.blank?
    end
    hash
  end

  def cleanup_file
    FileUtils.rm_f(failed_file_path) unless @failure_array.blank?
    CloudAdapter::Storage.delete(@customer_params[:file_location], S3_CONFIG[:bucket])
  end
end