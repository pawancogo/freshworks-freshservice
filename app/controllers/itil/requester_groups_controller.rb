# encoding: utf-8
class Itil::RequesterGroupsController < Admin::AdminController
	include Itil::RequesterGroupsHelper
	include StrongParams::RequesterGroup

	verify_workspace_access! mod: :requester_groups
	before_action :validate_params, only: [:create]
	before_action :build_object, only: [:new, :create]
	before_action :load_requester_group, only: [:edit, :update, :destroy, :show_members]
	before_action :load_config, only: [:new]
	before_action :load_init_data, only: [:edit]
	before_action :set_filter_data, only: [:create, :update]
	before_action :build_requesters, only: [:update]
	before_action :fetch_group_members, only: [:show_members]
	before_action :filter_records, only: [:index]
	before_action :validate_restricted_placeholders, only: [:create, :update], if: -> { !Account.current.old_sandbox? && !User.current.privilege?(:manage_restricted_field_group_placeholders) }
	before_action :validate_edit_placeholders, only: [:edit], unless: -> { Account.current.old_sandbox? }
	before_action :validate_update_placeholders, only: [:update], if: -> { !Account.current.old_sandbox? && !User.current.privilege?(:manage_restricted_field_group_placeholders) }

	def index
		redirect_to(workspaces_requester_groups_path(params[:workspace_id])) if request.url.eql?('itil/requester_groups')
	end

	def create
		respond_to do |format|
			if @requester_group.save
				flash[:highlight] = dom_id(@requester_group)
				format.html { redirect_to (admin_requester_group_path), notice: t('itil.requester_groups.created', name: @requester_group.name) }
			else
				unless @requester_group.manual_addition
					load_config
					load_init_data
					@filter_input = ActiveSupport::JSON.encode(parse_requester_group_filter)
				end
				flash[:error] = @requester_group.errors.full_messages.join("<br/>").html_safe
				format.html {render :action => :new}
			end
		end
	end

	def edit
		return if @requester_group.manual_addition
		load_config
		@filter_input = ActiveSupport::JSON.encode(filter_restricted_fields(parse_requester_group_filter))
	end

	def update
		respond_to do |format|
			#Deleting the keys incase form_type is changed.
			params['itil_requester_group'].delete('manual_addition')
			params['itil_requester_group'].delete('requesters_list')
			if @requester_group.update(params[:itil_requester_group])
				flash[:highlight] = dom_id(@requester_group)
				format.html { redirect_to (admin_requester_group_path), notice: t('itil.requester_groups.updated', name: @requester_group.name) }
			else
				flash[:error] = @requester_group.errors.full_messages.join("<br/>").html_safe
				format.html { redirect_to edit_workspaces_requester_group_path(current_workspace.display_id, @requester_group.id) }
			end
		end
	end

	def show_members
		render json: { group_requesters: @requesters }.to_json
	end

	def destroy
		respond_to do |format|
			if @requester_group.destroy
				format.html { redirect_to (admin_requester_group_path), notice: t('itil.requester_groups.destroyed', name: @requester_group.name) }
			else
				format.html { redirect_to (admin_requester_group_path), errors: @requester_group.errors.full_messages.join(", ") }
			end
		end
	end

	def fetch_groups
		@requester_groups = scoper.order_by_name
		render :partial => "requester_group"
	end

	private

	def validate_params
		params[permit_cname][:requester_ids] = params[permit_cname].delete(:requesters_list).split(',').map(&:strip).map(&:to_i) if params[permit_cname].key?(:requesters_list)
	end

	def admin_requester_group_path
		workspaces_admin_requester_groups_path(current_workspace.display_id)
	end

	def permissible(workspace_id, permissible_workspace_ids)
    return super unless [:index].include?(action)
    return permissible_workspace_ids.present? if workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  	permissible_workspace_ids.include?(workspace_id)
	end

	def scoper
		WorkspaceStrategies::Scoper::Base.new(mod: :requester_groups, workspace: current_workspace, include_global: false).call
	end

	def build_object
		redirect_to new_workspaces_requester_group_path(current_workspace.display_id) if request.url.include?('itil/requester_groups/new')
		@requester_group = params[:itil_requester_group].nil? ? scoper.new : scoper.build(params[:itil_requester_group])
	end

	def load_requester_group
		redirect_to edit_workspaces_requester_group_path(current_workspace.display_id) if request.url.include?('itil/requester_groups')
		@requester_group = scoper.find(params[:id])
	end

	def load_config
		@filter_defs = ActiveSupport::JSON.encode get_filter_config_data
    end

    def set_filter_data
    	# part of optimization. enqueue worker only if filter conditions change
    	# to enable dirty model checking of serialized column : assign a value-hash to serialized column	
    	filter_data = {}

    	filter_data[:match_type] = params["match_type"] ? params["match_type"] : 'all'
    	filter_data[:filters] = params[:filter_data].blank? ? [] : ActiveSupport::JSON.decode(params[:filter_data])

      # sanitize email domain input value from user.
      filter_data[:filters].each do |filter|
        next unless filter['name'].eql?('email_domains')
        filter['value'] = RailsFullSanitizer.sanitize(filter['value'].strip)
      end

    	@requester_group.filter_data = filter_data
    end

    def fetch_group_members
    	@requesters_hash = @requester_group.requesters.includes(:member_workspaces).paginate(page: params[:page], per_page: 20)
    	@requesters = []
    	@requesters_hash.each do |requester|
    		@requesters << {
    			"id" => requester.id,
    			"name" => requester.name,
    			"email" => requester.email,
    			"avatar_url" => requester.avatar.try(:expiring_url, :thumb, 300),
    			"vip_user" => requester.vip_user,
    			"workspaces" => WorkspaceBlueprint.render_as_hash(requester.member_workspaces, view: :autocomplete)
    		}
    	end
    	@requesters.flatten!
    end

    def load_init_data
		@saved_meta_data = ActiveSupport::JSON.encode(get_saved_data) unless @requester_group.manual_addition
	end

    def get_saved_data
      meta_data_hash = {}
      unless @requester_group.nil? or @requester_group.filter_data.blank?
        reporting_manager_arr = get_value_arr_from_filter("reporting_manager_id")
        meta_data_hash[:reporting_manager_id] = ActiveRecord::Base.execute("select id, CONCAT_WS(' ',name, #{User.last_name}) from users where account_id = ? and deleted = false and id in (?)", current_account.id, reporting_manager_arr).collect { |u| { id: u[0], name: u[1] } } unless reporting_manager_arr.blank?
        departments_arr = get_value_arr_from_filter("departments")
        meta_data_hash[:departments] = Itil::Department.get_departments_by_ids(departments_arr.join(',')).collect { |u| {id: u[0], name: u[1] } } unless departments_arr.blank?
        workspaces_arr = get_value_arr_from_filter("belongs_to_workspace_ids").map(&:to_i)
        meta_data_hash[:belongs_to_workspace_ids] =  client_hash_data(workspaces_arr) if workspaces_arr.present?
      end
      meta_data_hash
    end

    def build_requesters
    	return unless params.dig(:itil_requester_group, :requesters_list).present?
			requester_list_arr = params[:itil_requester_group].delete(:requesters_list).split(",").map(&:strip).map(&:to_i)
    	req_groups = @requester_group.requester_group_mappings
    	exclude_list = req_groups.select { |req| requester_list_arr.include?(req.requester_id) }
    	exclude_list.map(&:destroy)
    	exclude_list.map! { |req| req.requester_id }
    	include_list = requester_list_arr - exclude_list
    	include_list.each do|req_id|
    		@requester_group.requester_group_mappings.find_or_initialize_by(requester_id: req_id)
    	end
		end

		def filter_records
			@requester_groups = scoper.order_by_name.paginate(per_page: 20, page: [params[:page].to_i, 1].max)
		end

	def client_hash_data(workspaces_arr)
		workspaces_arr.filter_map do |id|
			ws = current_account.workspaces_from_cache_by_display_ids[id]
			{ id: ws.display_id, name: ws.name } if ws
		end
	end

	def filter_restricted_fields(filter_data)
		return filter_data unless !Account.current.old_sandbox? && !User.current.privilege?(:manage_restricted_field_group_placeholders)
		restricted_private_fields = (Account.current.contact_form.all_contact_fields - Account.current.contact_form.contact_fields).map(&:name)
		filter_data.map { |filter| filter unless restricted_private_fields.include?(filter.with_indifferent_access[:name]) }.compact
	end

	def validate_restricted_placeholders
		return if params[:filter_data].blank?
		fields_in_filter = JSON.parse(params[:filter_data]).map { |key| key['name'] }
		validate_placeholders(fields_in_filter)
	end

	def validate_update_placeholders
		current_requester_group = scoper.find_by(id: params[:id])
		return if current_requester_group&.filter_data&.dig(:filters).blank?
		fields_in_filter = current_requester_group.filter_data[:filters].map { |key| key.with_indifferent_access[:name] }
		validate_placeholders(fields_in_filter)
	end

	def validate_placeholders(fields_in_filter)
		return unless restricted_fields?(fields_in_filter)
		flash[:error] = t('admin.workflow.restricted_fields_present', restricted_fields: fields_in_filter.join(', '))
		redirect_back(fallback_location: root_path)
	end

	def validate_edit_placeholders
		requester_groups_filter_data = @requester_group.filter_data
		return if requester_groups_filter_data.blank?
		fields_in_filter = requester_groups_filter_data[:filters].map { |key| key.with_indifferent_access[:name] }
		@has_restricted_fields = restricted_fields?(fields_in_filter)
	end

	def restricted_fields?(fields_in_filter)
		restricted_private_fields = Account.current.contact_form.all_contact_fields - Account.current.contact_form.contact_fields
		restricted_placeholder_fields = restricted_private_fields.map(&:name)
		restricted_placeholder_fields.any? { |field_name| fields_in_filter.include?(field_name) }
	end
end
