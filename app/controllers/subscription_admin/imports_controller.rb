class SubscriptionAdmin::ImportsController < ApplicationController

include FreshopsAdminMethods
include Import::Constants
include AdminControllerMethods
include Import::CommonFunctions
include Import::Freshservice::EsmFileUtil

ITEMS_THRESHOLD = 2000
skip_around_action :select_shard, only: [:import_data], raise: false
before_action :verify_authenticity_token, only: [:import_data]
before_action :set_source
around_action :select_shard, only: [:import_data]
before_action :check_portal_access, :account_import_running, :set_import_key, :set_delta_import_key, :set_ticket_fields_mapping, only: [:import_data]
before_action :import_limit_exceeds, except: :index
def index
	redirect_to partner_import_imports_url and return  if is_partner_user?
	render "subscription_admin/imports/#{@source}/index" if params[:source] 
end

def import_data
 begin
	item = create_item
  if item.save
    item.attachments.create(content: params[@source][:file], description: "#{@source} data", skip_file_type_validation: true)
    check_attachment_for_virus(item.attachments.try(:last))
    handle_import
    flash[:notice] =  "Import has started"
  else
    flash[:notice] = "Import has failed"
  end
 rescue => e
 	 NewRelic::Agent.notice_error(e)
	 flash[:error] = e.message.eql?(VIRUS_ERROR) ? VIRUS_ERROR : "Please enter the Valid details to start the import : #{e.message}"
   BaseRedis::SpamWatcher.hdel(Import::Constants::IMPORT_SET, @account.id)
   BaseRedis::SpamWatcher.remove_key(field_mapping_key(@source)) unless csv_import? # No field_mapping_key for File to FS Migration
   @account.safe_send("#{@source}_import").try(:destroy)
 end
 redirect_to  admin_imports_path
end

protected

    def notify_email(no_of_items)
    	Rails.logger.info "~~~~ #{@source} - #{no_of_items} - #{queue_params} - #{current_user&.inspect} ~~~~"
    	import_type = (@source.to_sym == :csv) ? "csv - #{queue_params[:type_of_import]}" : @source
    	FreshdeskErrorsMailer.error_email(nil, {no_of_items: no_of_items}, nil,
    		{
    			recipients: (Rails.env.production? ? [Helpdesk::EMAIL[:devops_email], Helpdesk::EMAIL[:noc_email]].join(',') : Helpdesk::EMAIL[:devops_email]),
    			subject: "Freshservice Data Import Triggered (#{import_type}) for account_id #{queue_params[:account_id]} by #{current_user.email}"
    		}
    	).deliver_custom
    end

		def set_ticket_fields_mapping
			# Mapping stored in Redis
			BaseRedis::SpamWatcher.save_full_hash_in_key(field_mapping_key(@source), custom_fields_mapping.to_hash)
			BaseRedis::SpamWatcher.set_expiry(field_mapping_key(@source), 2.days.to_i)
		end

    def account_import_running
			running_import?(@account)
		end

	def set_import_key
		set_redis_import_key(get_account_id, get_count)
	end

	def set_delta_import_key
		if opted_for_delta? && account_eligible_for_delta?
			enable_delta_migration(get_account_id)
			return
		end
		disable_delta_migration(get_account_id) # delta disabled irrespective of opting
		raise ACCOUNT_DELTA_ERROR if opted_for_delta? # if account is ineligible for delta
	end

private

    def get_account_id
		@account ? @account.id : params["account_id"]
	end

	def get_count
		params["no_of_items"] ? params["no_of_items"] : params[@source]["no_of_items"]
	end

	def opted_for_fields_mapping? # toggle has to be enabled AND atleast 1 mapping has to be provided
		params[@source] && custom_fields_mapping.present? # true/false/nil
	end

  def custom_fields_mapping
    mapping = params['custom_field'] || {}
    mapping = mapping.keep_if { |_, v| v.present? }
    mapping
  end

	def opted_for_delta?
		params['filter'] && (params['filter']['delta_migration'].to_s == 'true')
	end

	def check_attachment_for_virus(attachment)
		return unless attachment.present? and (error_msg = attachment.errors.messages).present?
		raise error_msg[:base].try(:[], 0)
	end

	def set_source
		 @source = params[:source].to_sym if params[:source]
	end

	def create_item
		return @account.send("build_#{@source.to_s}_import", {:status=>true })
	end

	def find_domain
		params[@source][:fs_domain]
	end

	def select_shard(&block)
    begin
  		Sharding.select_shard_of(find_domain) do 
  			yield 
  		end
    rescue => e
      flash[:error] = e.message.eql?(ACCOUNT_DELTA_ERROR) ? ACCOUNT_DELTA_ERROR : 'Please enter the Valid freshservice domain to start'
      Rails.logger.info "#{@source} import failed because of #{e.message} for #{get_account_id} - #{e.backtrace.join(',')}"
      routing_url = partner_sub_domain? ? partner_import_imports_url  : admin_imports_url
      routing_url = admin_imports_path(source: 'validate_csv') if params[:action] == 'validate_csv'
      BaseRedis::SpamWatcher.hdel(Import::Constants::IMPORT_SET, @account.id) if @account
     	@account.safe_send("#{@source}_import").try(:destroy) if @account
      redirect_to routing_url
    end
  end

  def set_current_account
    @account = Account.find_by(full_domain: find_domain)
    @account.make_current if @account
  end

  def handle_import
    set_included_files unless fs_esm_enabled?(@source.to_s)
    notify_email params[@source][:no_of_items]
    fiter_params_to_redis(filter_params, get_account_id) if @source.eql?(:freshdesk) || @source.eql?(:freshservice)
    parameters = queue_params
    parameters[:ws_display_id] = params['selected_ws'] if params['selected_ws'] && (freshdesk_import? || zendesk_import?)
    Rails.logger.info "~~~~~~~ #{parameters} ~~~~~~~~"
    enqueue_import_job(parameters)
  end

	def enqueue_import_job(parameters)
		case @source
		when :freshdesk
			SidekiqWorker.enqueue(Import::Freshdesk::FreshdeskImport, parameters)
		when :zendesk
			SidekiqWorker.enqueue(Import::Zen::ZendeskImport, parameters)
		when :freshservice
			SidekiqWorker.enqueue(Import::Freshservice::EsmFreshserviceImport, queue_params)
		end
	end

	def queue_params
	{ :account_id => @account.id,
	  :admin_user_id => current_user.id,
	  @source => params[@source].except(:file),
	  :domain => params[@source][:fs_domain],
	  mapping_opted: opted_for_fields_mapping?,
	  alternate_email: params[@source][:alternate_email]
	}
	end

	def set_included_files
		case @source
		when :freshdesk
			import_files = %w(department user group ticket solution ticket_fields)
		when :zendesk
			import_files = %w(organization user group tickets)
		when :freshservice
			import_files = %w(ticket problems changes releases)
		end
		BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash,'nodes', import_files.to_json)
  end

	def check_admin_user_privilege
		check_user_previlege(:imports)
	end

	def filter_params
		case @source
    when :freshdesk
      {
        filtered_grp_groups: params[@source].delete("limited_grp_groups"),
        filtered_tkt_groups: params[@source].delete("limited_tkt_groups"),
        filtered_tkt_status: params[@source].delete("limited_tkt_status")
      }
    when :freshservice
  		{
        filtered_grp_groups: params[@source].delete("limited_grp_groups"),
        filtered_tkt_groups: params[@source].delete("limited_tkt_groups"),
        filtered_chg_groups: params[@source].delete("limited_chg_groups"),
        filtered_pbm_groups: params[@source].delete("limited_pbm_groups"),
        filtered_rel_groups: params[@source].delete("limited_rel_groups"),
        filtered_tkt_status: params[@source].delete("limited_tkt_status"),
        filtered_chg_status: params[@source].delete("limited_chg_status"),
        filtered_pbm_status: params[@source].delete("limited_pbm_status"),
        filtered_rel_status: params[@source].delete("limited_rel_status"),
        filtered_tkt_category: params[@source].delete("limited_tkt_category"),
        filtered_chg_category: params[@source].delete("limited_chg_category"),
        filtered_pbm_category: params[@source].delete("limited_pbm_category"),
        filtered_rel_category: params[@source].delete("limited_rel_category")
      }
    end
	end

	def check_portal_access
		portal_user = false
		@account = Account.find_by(full_domain: find_domain).make_current
		return false unless @account
		if @current_user
			user = @account.users.find_by(email: @current_user.email)
			portal_user = user.agent? || user.occasional_agent?  if user
		end
		return if portal_user
		flash[:notice] = "You dont have access to Freshservice Portal : #{@account.full_domain} to perform migration"
		redirect_to(admin_imports_path)
	end

  IMPORTS_SUPPORTED.each do |type| # freshservice_import?/freshdesk_import?/zendesk_import?/csv_import?/servicenow_import?
    define_method :"#{type}_import?" do
      (@source || set_source) == type.to_sym
    end
  end

  def whitelisted_account?
    BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::DELTA_WHITELISTED_ACCOUNTS, get_account_id)
  end

  def account_eligible_for_delta?
    NewFeature.greater_than?(:delta_migration, get_account_id) || whitelisted_account?
  end
end
