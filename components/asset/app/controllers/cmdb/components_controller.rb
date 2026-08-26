class Cmdb::ComponentsController < ApplicationController
	include Asset::ComponentConstants

	before_action { |c| c.requires_feature :cmdb }
	before_action :load_parent
	before_action :load_component, only: [:edit, :update, :destroy]

	def list_components
		components = Cmdb::CiType.components params[:ref_id].to_i
		@component_options = components.each_with_object({}) { |component, result| result[COMP_CONFIG[component][:id]] = COMP_CONFIG[component][:label] }
		@component_fields= COMP_CONFIG[components.first][:fields] 
		load_component_by_type COMP_CONFIG[components.first][:id]
		render :partial => "list_components", :locals => {:selected => 1}
	end

	def new
		@fields = COMP_CONFIG[COMP_KEY_BY_TYPE[params[:component_type].to_i]]
		@component = @config_item.cmdb_components.new
		render :partial => "new_form", :locals => {:component_type => params[:component_type]}
	end

	def create
		build_component
		if @component.save
			respond_to do |format|
				@components = scoper
				format.js{render(partial: "update_list", locals: {selected: @component.component_type, action: params[:action]})}
			end
		end
	end

	def edit
		@component_fields = @component.config
		render :partial => "edit_form", :locals => {:edit_component => @component.data_set[params[:key]].with_indifferent_access, :key => params[:key]}
	end

	def update
		@component.data_set.delete(params[:key])
		@component.data_set_attr = params[:cmdb_component][:data_set_attr]
		if @component.save
			@components = scoper
			respond_to do |format|
				format.js{render(partial: "update_list", locals: {selected: @component.component_type, action: params[:action]})}
			end
		end
	end

	def destroy
		@component.data_set.delete(params[:key])
		@component.data_set.empty? ? @component.destroy : @component.save
		render body: t("cmdb.destroyed")
	end

	def get_component_elements
		@component = scoper.find_by(component_type: params[:component_type])
		@component_fields = @component.config[:fields]
		render :partial => "render_elements"
	end

	private

	def load_parent
		@config_item = current_account.config_items.find_by(display_id: params[:item_id])
		render partial: 'errors/error_page', locals: { title: t(:'wrong_portal.title'), description: t(:'wrong_portal.content_not_available') } and return unless @config_item && privilege_check(action_name.to_sym)
		@config_item
	end

	def scoper
		@config_item.cmdb_components
	end

	def load_component
		@component = scoper.find(params[:id])
	end

	def load_component_by_type component_type
		@component = scoper.find_by(component_type: component_type)
	end

	def build_component
		@component = scoper.find_by(component_type: params[:cmdb_component][:component_type])
		if @component
			@component.data_set_attr = params[:cmdb_component][:data_set_attr]
		else
			@component = scoper.build(params[:cmdb_component])
		end
	end

	def allowed_permit_action?
		[:create, :update].include?(action_name.to_sym)
	end

	def accessible_permit_keys
		[:component_type, data_set_attr: data_set_attr_permit_keys]
	end

	def data_set_attr_permit_keys
		comp_config = COMP_CONFIG[COMP_KEY_BY_TYPE[params[:cmdb_component][:component_type].to_i]]
		comp_config[:fields].keys if comp_config
	end

	def permit_cname
		:cmdb_component
	end

	def privilege_check(action)
		[:create, :edit, :update, :destroy].include?(action) ? privilege?(:manage_ci, @config_item, options: { workspace_id: @config_item.workspace_id }) : current_user.has_asset_permission?(@config_item)
	end
end
