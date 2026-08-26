class Cmdb::LocationsController < ApplicationController
  include Demo::RestrictActions
  include Cmdb::LocationsHelper
  include GlobalOnlyModuleValidationConcern

	around_replica_for(actions: %i[hierarchy])
	before_action :set_current_workspace, :check_user_workspace
	skip_before_action :check_privilege, only: :hierarchy

	before_action :load_location, only: [:edit, :update, :destroy]
	before_action :check_account_state, except: [:index, :destroy]
	before_action :check_associated_cis, only: [:destroy]
	before_action :check_associated_buildings, only: [:destroy], if: -> { current_account.itam_powered_from_device42? }
	before_action :sanitize_params, only: [:create, :update]
	before_action :set_selected_tab
	before_action :require_user, only: :hierarchy

	def new
		@item = scoper.new
		@locations_tree = get_location_options params[:parent_id].to_i, true
	end

	def edit
		@locations_tree = get_location_options @item.parent_id, true
	end
	
	def create
		@item = scoper.build(params[:cmdb_location])
		if @item.save
			flash[:notice] =  t(:'locations.general.success', :item_name => @item.name)
			redirect_to cmdb_locations_path
		else
			flash[:error] = @item.errors.messages.values.join(" ")
			redirect_to new_cmdb_location_path
		end
  	end

	def update
		if @item.update(params[:cmdb_location])
			flash[:notice] = t(:'locations.update.success', :item_name => @item.name)
			redirect_to cmdb_locations_path
		else
			flash[:error] = @item.errors.messages.values.join(" ")
			redirect_to edit_cmdb_location_path(@item)
		end
	end

	def destroy
			SidekiqWorker.enqueue(DestroyLocationWorker, {location_id:  @item.id} )
			render json: { status: true, message: t(:'locations.destroy.initiated', item_name: @item.name) }
	end

	def index
		@items = location_tree(scoper.arrange(order: :name), current_user.manage_locations_privilege?).to_json.html_safe
	end

	def hierarchy
		workspace = current_account.workspaces_from_cache_by_display_ids[params[:workspace_id].to_i] if params[:workspace_id].present?
		locations = WorkspaceStrategies::Scoper::Base.new(mod: :cmdb_locations, workspace: workspace).call
		render json: location_tree(locations.arrange(order: :name)).to_json
	end

	private
 
	def scoper
		current_account.cmdb_locations
	end

	def allowed_permit_action?
		[:create, :update].include?(action_name.to_sym)
	end

	def accessible_permit_keys
		[
			:name, :email, :contact_name, :phone, :parent_id,
			address_attributes: [:first_name, :last_name, :address1, :address2, :city, :state, :country, :zip]
		]
	end

	def permit_cname
		:cmdb_location
	end

	def load_location
		@item = scoper.find(params[:id])
	end

	def set_selected_tab
		@selected_tab = :admin
	end

  def sanitize_params
    clean_empty_params(params[:cmdb_location])
  end

	def require_user
		return if current_user || current_account.portal_config?(:anonymous_tickets)
		render json: { access_denied: true }, status: :unauthorized
	end

	def check_associated_cis
		@item.check_for_associated_cis
	rescue
		render json: {status: false, errors: @item.errors.full_messages }.to_json
	end

	def check_associated_buildings
		@item.check_for_associated_buildings
	rescue
		render json: {status: false, errors: @item.errors.full_messages }.to_json
	end
end
