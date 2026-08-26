class Cmdb::AdUserFieldMappingsController < Admin::AdminController
	include GlobalOnlyModuleValidationConcern
	include StrongParams::User
	include ProbeAdUserSyncParentFeatureConcern

	before_action :load_item, only: [:new, :edit, :update, :destroy]
	before_action :load_mappings, only: :index

	def create
		handle_request({:success => 'index', :failure => 'new'}) {
			# if there is error while creating, we need this instance var in the new page
			@ad_user_field_mapping = Cmdb::AdUserFieldMapping.new(params[:cmdb_ad_user_field_mapping])
			@ad_user_field_mapping.save
		}
	end

	def update
		handle_request({:success => 'index', :failure => 'edit'}) {
			@ad_user_field_mapping.update(params[:cmdb_ad_user_field_mapping])
		}
	end

	def destroy
		handle_request({:success => 'index', :failure => 'index'}) {
			res = @ad_user_field_mapping.destroy
			unless res
				load_mappings
				flash.now[:notice] = @ad_user_field_mapping.errors.full_messages.to_sentence
			end
			res
		}
	end

	private

	def allowed_permit_action?
		[:create, :update].include?(action_name.to_sym)
	end

	def accessible_permit_keys
		[:name, :description, fields_map: AgentConstants::USER_DEFAULT_FIELDS | custom_fields | [:department, :reporting_manager]]
	end

	def permit_cname
		:cmdb_ad_user_field_mapping
	end

		def load_item
			@ad_user_field_mapping ||= params[:id].blank? ? Cmdb::AdUserFieldMapping.new : Cmdb::AdUserFieldMapping.find(params[:id])
		end

		def handle_request(action_hash)
			res = yield if block_given?
			if res
				flash[:notice] = t("#{cname}.#{action.to_s}.success")
				redirect_to :action => action_hash[:success]
			else
				render :action => action_hash[:failure]
			end
		rescue => e
			flash.now[:notice] = t("#{cname}.#{action.to_s}.failure", :error => e.message)
			render :action => action_hash[:failure]
		end

		def cname
		  @cname ||= controller_name.singularize
		end

		def load_mappings
			@ad_user_field_mappings ||= Cmdb::AdUserFieldMapping.order('is_default desc, name')
		end
end
