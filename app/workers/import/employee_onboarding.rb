class Import::EmployeeOnboarding < BaseWorker
	sidekiq_options queue: :employee_onboarding_import

	include ImportUtil
  include Export::Util
  include SupportOnboardingControllerMethods
  include Import::EmployeeOnboarding::ImportMethods
  include Itil::OthersRedis
  include Support::EmployeeOnboarding::ImportHelper
  include FormatDates

 	def perform(args)
    @current_account = Account.current
    set_current_user(args)
    @actor_id = FormService::EmpOnboardingConstants::INITIATOR
    load_form
    @fields = ActiveSupport::JSON.decode(@fields)
    @items = ActiveSupport::JSON.decode(@items.to_json) if @items.present? # processes existing accs without kit flag
    @date_format = args[:date_format]

    begin
      @redis_key = Redis::RedisKeys.key(:employee_onboarding_import, @current_account.id)
      @onboarding_params = {fields: args[:fields].deep_symbolize_keys!, items: (args[:items] || {}).deep_symbolize_keys! }
      @type = args[:type].to_sym
      @hr = User.current
      @s3_file_path = args[:file_path]
      read_file @s3_file_path
      @unmapped_fields = @onboarding_params[:fields].select { |_key, value| value.blank? }.keys
      mapped_fields
    rescue Exception => e
      Rails.logger.info "Employee Onboarding Import error: #{e.message} \n" + e.backtrace.join("\n")
      NewRelic::Agent.notice_error(e,{:custom_params => {:description => "Employee Onboarding import exception", :account_id => @current_account.id}})
    ensure
      set_others_hash_key(@redis_key, :import_in_progress, false)
      @current_account.employee_onboarding_import && @current_account.employee_onboarding_import.destroy
    end
  end

  def current_account
    @account ||= Account.current
  end

  def current_user
    @user ||= User.current
  end

	def mapped_fields
    @failure_array = []
    failed_count = 0
		@csv_headers = @rows.shift
    failure_redis_key = Redis::RedisKeys.key(:employee_onboarding_import_failure, @current_account.id)
    begin
  		@rows.each.with_index(ROW_NUM) do |row,row_index|
  		  @failed_items = {}
  		  assign_field_values row
  		  unless @failed_items.present?
  		    save_item
  		  else
          increment_redis_key(@redis_key, :failed)

          if failed_count < ImportUtil::MAX_FAILED_DISPLAY_COUNT
            @failed_items.each do |field, error_msg|
              set_others_redis_rpush(failure_redis_key, "#{field}~#{row_index}~#{error_msg}", 3600)
            end
          end

          failed_count+= 1
          @failed_items[:row_index] = row_index
          @failure_array.push(@failed_items)

  		  end
  		end
    rescue Exception => e
       Rails.logger.info "Employee Onboarding Import error: #{e.message} \n" + e.backtrace.join("\n")
       NewRelic::Agent.notice_error(e,{:custom_params => {:description => "Employee Onboarding import Mapping error", :account_id => @current_account.id}})
    ensure
      cleanup_file(@s3_file_path)
    end  
	end

  def assign_field_values row # type => employee_onboarding
    item_params, field_params = {}, {}
    @onboarding_params[:fields].map { |field| field_params.merge!(:"#{field[0]}" => (field[1].blank? ? "" : row[field[1].to_i])) }
    @onboarding_params[:items].map { |field| item_params.merge!(:"#{field[0]}" => (field[1].blank? ? "" : row[field[1].to_i])) }
    @params_hash = { :"#{@type}" => { field_params: field_params, item_params: item_params} }
    validate_fields
    validate_items
  end

  private

  def save_item
  	begin
      onb_request = @current_account.employee_onboardings.build
      req_data = @form_field_data.select { |item| item if MANDATORY_FIELDS.include?(item[:name].to_sym) } || []
      req_data << populate_actors_info(@actor_field_data)
      onb_request.request_data = req_data
      onb_request.actor_data_attributes = {field_data: @form_field_data, item_data: @item_data }.merge(actor_id: INITIATOR)

	  	onb_request.requester = User.current
	  	onb_request.save!
      increment_redis_key(@redis_key, :added)

	  rescue Exception => e
	  	Rails.logger.info "Employee Onboarding Import exception: #{e.message} \n" + e.backtrace.join("\n")
	  	NewRelic::Agent.notice_error(e,{:custom_params => {:description => "Employee Onboarding import: Error saving record", :account_id => @current_account.id}}) 
	    increment_redis_key(@redis_key, :failed)
    end

  end

  def increment_redis_key(redis_hash, hash_key)
    increment_others_hash_key(redis_hash, hash_key)
  end
end