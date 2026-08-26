# frozen_string_literal: true
module Import
  class ImportDepartment < BaseWorker
    include DepartmentUtil
    include ImportCsvUtil
    include Helpdesk::ToggleEmailNotification
    include MspContentChange
    include Itil::OthersRedis

    sidekiq_options queue: :department_import

    def perform(params)
      @custom_fields = Account.current.department_form_from_cache.custom_fields
      @failure_array = []
      @field_label = {}
      @params = params
      @created = @updated = 0
      @type = 'department'
      @department_import_params = params[:departments].deep_symbolize_keys!
      @import_allowed_fields = WorkspaceStrategies::Helpers::Department.fetch('import_fields')
      @import_allowed_fields.each { |imp_fld| @field_label[imp_fld[:name]] = imp_fld[:label] }
      @field_label[:unknown] = I18n.t('agent_import.errors.unknown')
      @redis_last_updated = 0
      set_current_user
      I18n.locale = (@current_user and @current_user.language) ? @current_user.language : Account.current.language
      import_data
    end

    def import_data
      notify_import = WorkspaceStrategies::Helpers::Department.fetch('import_notifier_method')
      read_file @department_import_params[:file_location]
      mapped_fields_data
      build_csv_file if @failure_array.present?
      UserNotifier.send(notify_import, mailer_params(@failure_array.present?)).deliver_custom
    rescue => e
      Rails.logger.debug "Error in #{@type}_import ::#{e.message}\n#{e.backtrace.join("\n")}"
      UserNotifier.send(notify_import, mailer_params(true)).deliver_custom
    ensure
      update_redis_key
      enable_user_activation(Account.current)
      I18n.locale = I18n.default_locale
      (item_import = Account.current.departments_import) && item_import.destroy
      set_others_redis_expiry(@params[:redis_key], 180)
      cleanup_file
    end

    private

    def update_redis_key
      return if @params[:redis_key].blank?
      set_others_hash_keys(@params[:redis_key], [:total, @rows.count, :created, @created, :updated, @updated, :failed, @failure_array.count])
      @redis_last_updated = Time.now.to_i
    end

    def mapped_fields_data
      @csv_headers = @rows.shift
      @rows.each.with_index(ROW_NUM) do |row, row_index|
        update_redis_key if Time.now.to_i - @redis_last_updated > 60
        @failed_items = {}
        assign_field_values row
        update_or_create_department if @failed_items.blank?
        if @failed_items.present?
          @failed_items[:row_index] = row_index
          @failed_items[:dept_name] = @params_hash[:department][:department_name]
          @failure_array.push(@failed_items)
        end
      end
    end

    def set_current_user
      @current_user = (Account.current.user_emails.user_for_email(@params[:email])).make_current
      disable_user_activation(Account.current)
    end

    def assign_field_values(row)
      item_params = {}
      @department_import_params[:fields].each do |field|
        item_params[field[0].to_sym] = row[field[1].to_i]&.strip
      end
      @params_hash = { department: item_params }
      default_department_validations
    end

    def update_or_create_department
      @params_hash[:department][:head_id] = check_and_create_requester @params_hash[:department][:head_id] unless @params_hash[:department][:head_id].nil?
      @params_hash[:department][:prime_user_id] = check_and_create_requester @params_hash[:department][:prime_user_id] unless @params_hash[:department][:prime_user_id].nil?
      department_params = assign_department_values
      if @department
        update_department_values(department_params)
      else
        create_department(department_params)
      end
    end

    def assign_department_values
      department_params = {}
      department_params[:workspace_id] = @params_hash[:department][:workspace_id] if @params_hash[:department].key?(:workspace_id)
      department_params[:name] = @params_hash[:department][:department_name]
      department_params[:domains] = @params_hash[:department][:domain_names] if @params_hash[:department].key?(:domain_names)
      department_params.merge!(@params_hash[:department].slice(:description, :head_id, :prime_user_id))
      department_form = Account.current.department_form_from_cache
      temp_custom_fields = department_form.custom_field_aliases.map(&:to_sym).each_with_object({}) { |field, hash| hash[field] = @params_hash[:department][field] if @params_hash[:department].key?(field) }
      department_params.merge!({custom_field: temp_custom_fields})
      department_params.compact!
      department_params
    end

    def update_department_values(department_params)
      @department.department_users_attributes = { head_id: department_params.delete(:head_id) } if department_params.key?(:head_id)
      @department.department_users_attributes = { prime_user_id: department_params.delete(:prime_user_id) } if department_params.key?(:prime_user_id)
      @department.domain_names = department_params.key?(:domains) ? department_params.delete(:domains) : @department.department_domains.map(&:name).join(', ')
      @department.update(department_params)
      @updated += 1
    end

    def create_department(department_params)
      domain_names = department_params.delete(:domains) if department_params.key?(:domains)
      department = Account.current.departments.new(department_params)
      department.department_users_attributes = { head_id: department_params.delete(:head_id) } if department_params.key?(:head_id)
      department.department_users_attributes = { prime_user_id: department_params.delete(:prime_user_id) } if department_params.key?(:prime_user_id)
      department.domain_names = domain_names
      department.save!
      @created += 1
    end

    def check_and_create_requester(requester_email)
      requester = Account.current.user_emails.user_for_email(requester_email)
      return (requester.deleted? || requester.blocked?) ? nil : requester.id if requester
      requester = UserCreateService.new({user_params: { email: requester_email }}).call
      requester.id
    end

    def default_department_validations
      item_param = @params_hash[:department]
      validate_workspace(item_param)
      default_required_fields_validation(item_param)
      department_name_validations(item_param)
      if item_param[:description].present?
        item_param[:description] = item_param[:description][0..65534] if item_param[:description].length > 65535
        @params_hash[:department][:description] = item_param[:description]
      end
      domain_name_validations(item_param) if item_param[:domain_names].present?
      department_head_and_prime_user_validation(item_param)
      department_custom_field_validations(item_param)
    end

    def validate_workspace(item_param)
      return unless item_param.key?(:workspace_id)
      return set_failed_item(:workspace_id, I18n.t('department_import.errors.workspace_id_missing')) if item_param[:workspace_id].blank?
      extracted_id = item_param[:workspace_id][/^CLI-(\d+)$/, 1]&.to_i # client id must start with CLI-100
      return set_failed_item(:workspace_id, I18n.t('department_import.errors.workspace_id_format')) if extracted_id.nil?
      item_param[:workspace_id] = extracted_id
      workspace = Workspace.find_by(display_id: extracted_id)
      return set_failed_item(:workspace_id, I18n.t('department_import.errors.invalid_workspace')) if workspace.blank? || !WorkspaceStrategies::Visible.new(module_type: :departments, workspace: workspace).call
    end

    def department_name_validations(item_param)
      return set_failed_item(:department_name, I18n.t('activerecord.errors.messages.empty')) if item_param[:department_name].nil?
      item_param[:department_name] = item_param[:department_name][0..254] if item_param[:department_name].length > 255
      workspace = item_param[:workspace_id].present? ? Workspace.find_by(display_id: item_param[:workspace_id]) : nil
      scoper = WorkspaceStrategies::Scoper::Base.new(mod: :departments, workspace: workspace).call
      @department = scoper.find_by(name: item_param[:department_name])
      @params_hash[:department][:department_name] = item_param[:department_name]
    end

    def default_required_fields_validation(item_param)
      Account.current.department_form_from_cache.active_fields.each do |dep_field|
        next if dep_field.custom?
        fld_name = DepartmentUtil::DEPARTMENT_FIELDS_NAME_MAPPING[dep_field.name.to_sym]
        set_failed_item(fld_name, I18n.t('activerecord.errors.messages.empty')) if dep_field.required && item_param[fld_name].nil?
      end
    end

    def department_head_and_prime_user_validation(item_param)
      if item_param[:prime_user_id].present?
        set_failed_item(:prime_user_id, I18n.t('department_import.errors.invalid_prime_user')) unless item_param[:prime_user_id] =~ AccountConstants::EMAIL_VALIDATOR
        @params_hash[:department][:prime_user_id] = item_param[:prime_user_id]
      end
      return if item_param[:head_id].blank?
      set_failed_item(:head_id, I18n.t("#{msp_content('department_import.errors.invalid_head')}")) unless item_param[:head_id] =~ AccountConstants::EMAIL_VALIDATOR
      @params_hash[:department][:head_id] = item_param[:head_id]
    end

    def domain_name_validations(item_param)
      validated_domains = error_and_invalid_domains(item_param)
      set_failed_item(:domain_names, I18n.t('department.errors.invalid_domains', invalid_domains: validated_domains[:invalid_domains].join(', '))) if validated_domains[:invalid_domains].any?
      set_failed_item(:domain_names, I18n.t("#{msp_content('department.errors.existing_domains')}", domains_list: validated_domains[:taken_domains].join(', '))) if validated_domains[:taken_domains].any?
      @params_hash[:department][:domain_names] = item_param[:domain_names]
    end

    def error_and_invalid_domains(item_param)
      error_domains = []
      existing_domains = []
      domains = item_param[:domain_names].split(',').map(&:strip).reject(&:nil?).map(&:downcase).uniq
      existing_department_domains = Account.current.department_domains.includes(:department).where(name: domains).group_by(&:name)
      domains.each do |domain_name|
        if existing_department_domains[domain_name]
          existing_domains << domain_name
        elsif domain_name !~ Itil::Department::VALID_DEPARTMENT_DOMAIN_REGEX
          error_domains << domain_name
        end
      end
      { invalid_domains: error_domains, taken_domains: existing_domains}
    end

    def department_custom_field_validations(item_param)
      @custom_fields.each do |cf_field|
        key = cf_field.name.to_sym
        item_param[key] = item_param[key][0..254] if cf_field.field_type == :custom_text && item_param[key].length > 255
        val = item_param[key]
        @params_hash[:department][key] = val if item_param[key]
        key = key.to_s
        if cf_field.required
          field_value_exists = val.present? || (@department && @department.flexifield.attributes[cf_field.column_name])
          set_failed_item(key, I18n.t('activerecord.errors.messages.empty')) unless field_value_exists
        end
        validate_custom_field_value(val, cf_field, key, item_param)
      end
    end

    def validate_custom_field_value(val, cf_field, key, item_param)
      return if val.nil?
      case cf_field.field_type
      when :custom_checkbox
        item_param[key.to_sym] = val.to_s.strip.downcase
        evaluate_check_box(key.to_sym, val)
      when :custom_number
        set_failed_item(key.to_sym, I18n.t('flash.import.errors.not_valid')) if (Integer(val) rescue nil).nil?
      when :custom_date_time
        set_failed_item(key.to_sym, I18n.t('flash.import.errors.date_format')) unless date_valid_iso?(val)
      when :custom_url
        set_failed_item(key.to_sym, I18n.t('user.errors.custom_url')) unless URI::regexp.match?(val)
      when :custom_dropdown
        val = item_param[key] = val.gsub(/[&<>]/, CGI::Util::TABLE_FOR_ESCAPE_HTML__)
        set_failed_item(key.to_sym, I18n.t('user.errors.custom_dropdown')) if cf_field.admin_choices.map { |choice| choice.fetch(:value) }.exclude? val
      end
    end

    def evaluate_check_box(field_name, field_value)
      set_failed_item(field_name.to_sym, I18n.t('flash.import.errors.true_or_false')) unless  CommonConstants::CHECK_BOX_VAL.include?(field_value.to_s.strip.downcase)
    end

    def set_failed_item(field_name, error_val)
      if field_name == :domain_names
        @failed_items.key?(:domain_names) ? @failed_items[:domain_names] << "#{@field_label[field_name]} : " + "#{error_val}" : @failed_items[:domain_names] = ["#{@field_label[field_name]} : " + "#{error_val}"]
      else
        @failed_items[field_name] = "#{@field_label[field_name]} : " + "#{error_val}"
      end
    end

    def build_csv_file
      csv_string = CSVBridge.generate do |csv|
        csv << csv_title
        @failure_array.each do |item|
          item.except(:row_index, :dept_name).each do |attr_name, error_encountered|
            value_prov = @rows[item[:row_index] - ROW_NUM][@department_import_params[:fields][attr_name].to_i]
            if attr_name == :domain_names
              error_encountered.each do |error|
                csv << [item[:row_index], item[:dept_name], @field_label[attr_name], value_prov, error]
              end
            else
              csv << [item[:row_index], item[:dept_name], @field_label[attr_name], value_prov, error_encountered]
            end
          end
        end
      end
      write_file(csv_string)
    end

    def csv_title
      [I18n.t('department_import.errors.row_number'), I18n.t(msp_content('itil.departments.name')), I18n.t('department_import.errors.attribute_name'), I18n.t('department_import.errors.value_provided'), I18n.t('department_import.errors.error_encountered')]
    end

    def write_file(file_string)
      File.open(failed_file_path , 'wb') do |f|
        f.write(file_string)
      end
    end

    def failed_file_path
      @failed_file_path ||= begin
        path = Rails.root
        output_dir = "#{path}/tmp"
        FileUtils.mkdir_p output_dir
        file_path = "#{output_dir}/#{failed_file_name}"
        file_path
      end
    end

    def failed_file_name
      "failed_#{@department_import_params[:file_name]}"
    end

    def failed_file_size
      File.size(failed_file_path)
    end

    def cleanup_file
      FileUtils.rm_f(failed_file_path) if @failure_array.present?
      CloudAdapter::Storage.delete(@department_import_params[:file_location], S3_CONFIG[:bucket])
    end

    def mailer_params(corrupted = false)
      hash = {
        user: @current_user,
        type: @type,
        created_count: @created,
        updated_count: @updated,
        failed_count: @failure_array.count,
        imported_file_name: @department_import_params[:file_name],
        total: @rows.count,
        msp_enabled: msp_enabled?,
        service_desk_url: WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('full_domain'),
        service_desk_name: WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('service_desk_name'),
      }
      hash[:corrupted] = corrupted
      hash.merge!(file_path: failed_file_path, file_name: failed_file_name) unless @failure_array.blank? || failed_file_size > 5000000
      hash[:import_success] = true if @failure_array.blank?
      hash
    end
  end
end
