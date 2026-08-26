# frozen_string_literal: true
class Integrations::PagerdutyController < ApplicationController

	include Integrations::Constants
	include HashUtil
	include Integrations::Marketplace::LayoutHelper

	before_action :set_selected_tab
	skip_before_action :select_shard, :check_session, :check_privilege, :verify_authenticity_token, :set_current_account, only: [:connect_to_pagerduty], raise: false
	skip_before_action :check_session, :verify_authenticity_token, except: [:edit_configuration, :configure]

	def connect_to_pagerduty
		run_on_shard do
			unless params[:error]
				installed_application = Integrations::Application.install_or_update(APP_NAMES[:pagerduty], @acc_id, @installed_params)
				add_or_update_service_key_hash(installed_application, @service_key, @service_name, @user_id, @pd_account)
				redirect_to redirect_to_portal('/integrations/pagerduty/edit')
			else
				flash[:notice] = I18n.t('flash.application.install.error')
				redirect_to redirect_to_portal('/integrations/applications')
			end
		end
	end

	def edit_configuration
		installed_app = current_account.installed_app_data(:pagerduty)
		@webhook_url = construct_webhook_url installed_app.configs[:inputs][:auth_key]
		@default_service = installed_app.configs[:inputs][:default_service]
		@api_key = installed_app.configs[:inputs][:api_key]
		@webhook_v2 = installed_app.configs[:inputs][:webhook_v2]
		@integration_keys = installed_app.configs[:inputs][:integration_keys]
		render 'configure'
	end

	def configure
		installed_app = current_account.installed_app_data(:pagerduty)
		installed_app[:configs][:inputs][:api_key] = params[:configs][:api_key]
		installed_app[:configs][:inputs][:webhook_v2] = params[:configs][:webhook_v2] unless params[:configs][:webhook_v2].nil?
		save_user_credential(installed_app, params[:configs][:integration_key]) unless installed_app.configs[:inputs][:default_service] == params[:configs]['integration_key']
		installed_app[:configs][:inputs][:default_service] = params[:configs][:integration_key]
		installed_app.save # updating the installed app with new token
		flash[:notice] = I18n.t('flash.application.install.success')
		redirect_to integrations_applications_path
	end

	private

	def marketplace_v2?
		current_account.freshid_org_v2_enabled?
	end

	def verify_user_in_current_account
		current_user = Account.current.users.find(@user_id)
		flash[:notice] = t(:'flash.application.install.error') and redirect_to redirect_to_portal('/integrations/applications') unless current_user
	end

	def fetch_account_details
		begin
			if params["account_params"]
				account_params = params["account_params"].split('!!')
				@acc_id = account_params[0].to_i
				@user_id = account_params[1]
				@version = 'v2'
			else
				@version = 'v1'
				@acc_id = current_account.id
				@user_id = current_user_session.user.id
			end
		rescue => e
			Rails.logger.error(e)
		end
	end

	def run_on_shard
		fetch_account_details
		flash[:notice] = t(:'flash.application.install.error') and redirect_to redirect_to_portal('/integrations/applications') unless @acc_id
		Sharding.select_shard_of(@acc_id) do
			@current_account = Account.fetch_by_id(@acc_id).make_current rescue nil if @acc_id && @acc_id.is_a?(Integer)
			flash[:notice] = t(:'flash.application.install.error') and redirect_to redirect_to_portal('/integrations/applications') unless @current_account
			verify_user_in_current_account
			construct_params_for_pagerduty
			yield
		end
	end

	def construct_params_for_pagerduty
		if @version == 'v2'
			return if params['config'].nil?
			pd_data = JSON.parse(params['config'])
			@pd_account = pd_data['account']['subdomain']
			default_service = pd_data['integration_keys'].first
			@service_key = default_service['integration_key']
			@service_name = default_service['name']
			@installed_params =
				{
					auth_key: digest_hash("#{@pd_account}#{Time.now.to_s}"),
					pd_domain: @pd_account,
					default_service: default_service['id'],
					integration_keys: pd_data['integration_keys'],
					webhook_v2: 'true'
				}
		else
			# This will execute when pd connect is used. if the db is not migrate we will be using old pd connect to install the app.
			auth_key = digest_hash("#{params['account']}#{Time.now.to_s}")
			@installed_params =
			{
				auth_key: auth_key,
				webhook_v2: 'true'
			}
			@service_name = params['service_name']
			@service_key = params['service_key']
			@pd_account = params['account']
		end
	end

	def save_user_credential(installed_app, service_key_id)
		user_creds_pg = Integrations::UserCredential.find_by(installed_application_id: installed_app.id)
		installed_app.configs[:inputs][:integration_keys].each do |service|
			if service["id"] == service_key_id
				@service_key = service['integration_key']
				@service_name = service['name']
			end
		end
		add_or_update_service_key_hash(installed_app, @service_key, @service_name, user_creds_pg.user_id, installed_app.configs[:inputs][:pd_domain])
	end

	def add_or_update_service_key_hash(installed_application, service_key, service_name, user_id = current_user.id, pd_account)
		config_hash = { account: pd_account, service_key: service_key, service_name: service_name }
		Integrations::UserCredential.add_or_update(installed_application, user_id, config_hash)
	end

	def set_selected_tab
			@selected_tab = :admin
	end

	def construct_webhook_url auth_key
		"#{current_account.url_protocol}://#{current_portal.host}/integrations/adapter/pagerduty?auth_key=#{auth_key}"
	end

	def redirect_to_portal(url)
		marketplace_v2? ? "https://#{@current_account.host}/a/admin/marketplace/gallery/rd#{url}" : "https://#{@current_account.host}#{url}"
	end
end
