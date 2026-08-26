# frozen_string_literal: true
class DepartmentsController < ApiApplicationController
  include StrongParams::Department
  include Search::V2::AbstractController
  include Itil::DepartmentsHelper
  include ExportHelper
  include DefaultLocaleConcern
  include DepartmentUtil

  around_replica_for(actions: %i[index show])
  before_action :department_delegator, only: [:create, :update]
  skip_before_action :load_object, only: [:es_search, :configure_export, :export, :get_department_by_ids]
  skip_before_action :initialize_search_parameters, :validate_filter_params, only: [:get_department_by_ids]
  before_action :set_locale, only: [:configure_export]

  def index
      render_options = {
        view: :public_api,
        root: :departments,
      }
      if private_api?
        @items = index_scoper.reorder(order_clause).paginate(page: page, per_page: per_page)
        render_options[:meta] = ListMetaBuilder.new(@items)
      else
        load_objects(index_scoper.reorder(order_clause))
      end
      render_view(Itil::DepartmentBlueprint, @items, 200, render_options)
  end

  def show
    super
    render_blueprint(@item,:department)
  end

  def create
    if @item.save
      render_blueprint(@item,:department)
    else
      render_custom_errors(@item) 
    end
  end

  def update
    if @item.update(params[cname])
      render_blueprint(@item,:department)
    else
      render_custom_errors(@item)
    end
  end

  def destroy
    @item.destroy
    head 204
  end

  def department_head
    @item.head_id ? render_view(Itil::DepartmentBlueprint, @item, 200, { view: :department_head }) : (head :no_content)
  end

  # to get results from search api and this is a private api
  def es_search
    begin
      search(esv2_department_models)
    rescue => e
      Rails.logger.error "es_search exception - acc_id #{Account.current.id} - #{e.message} - #{e.backtrace.first}"
      # db fallback
      @result_set = index_scoper.reorder(order_clause).paginate(page: page, per_page: per_page)
    end
      render_options = {
        view: :public_api,
        root: :departments,
      }
      render_options[:meta] = ListMetaBuilder.new(@result_set)
      render_view(Itil::DepartmentBlueprint, @result_set, 200, render_options)
  end

  def configure_export
    requester_fields = department_export_allowed_fields
    @json_response = { export_fields: requester_fields }.to_json
    render "/json_response"
  end

  def export
    allowed_fields = department_export_allowed_fields.map { |cf_fld| cf_fld[:value] }
    permit_export_params(params[cname], allowed_fields)
    additional_options = { current_user_id: current_user.id, msp_title: t('itil.departments.title') }
    @json_response = export_common(params[cname], Itil::ExportDepartments, additional_options)
    render '/json_response', status: :accepted
  end

  # To get department name based on id passed
  def get_department_by_ids
    ids = params[:q]
    ids_array = ids.is_a?(String) ? ids.split(',').map(&:strip) : Array(ids).flatten
    @department_list = department_names(ids_array)
    @json_response = { success: true, results: @department_list || [] }.to_json
    render "/json_response"
  end

  private


  def allowed_to_access?
      (action.eql?(:department_head) && ember_source?) ? api_current_user.privilege?(:helpdesk_actions) : super
    end

    def admin_module
      true
    end

    def mod
      :departments
    end

    def permissible(workspace_id, permissible_workspace_ids)
      return super unless [:index].include?(action)
      return permissible_workspace_ids.present?
    end

    def scoper
      scope = strategies_scoper
      return scope if current_action?('department_head')
      scope.includes(:flexifield_0, :department_domains, :head, :prime_user)
    end
    def account_scoper
      WorkspaceStrategies::Scoper::Base.new(mod: mod, workspace: Workspace.current, runtime_scope: :account).call
    end

    def strategies_scoper
			WorkspaceStrategies::Scoper::Base.new(mod: mod, workspace: Workspace.current).call
    end

    def name_mapping(fields)
      fields.each_with_object({}) { |cf, hash| hash[cf.name] = cf.name.starts_with?('cf_') ? cf.name[3..-1] : cf }
    end

    def accessible_permit_keys
      department_custom_fields = current_account.department_form_from_cache.custom_fields
      name_mapping = name_mapping(department_custom_fields)
      custom_fields = name_mapping.empty? ? [nil] : name_mapping.values
      fields = WorkspaceStrategies::Helpers::Department.fetch('permit_fields') | ['custom_fields' => custom_fields]
      fields
    end

    def validate_params
      department_custom_fields = current_account.department_form_from_cache.custom_fields
      @name_mapping = name_mapping(department_custom_fields)
      ParamsHelper.modify_custom_fields(params[cname][:custom_fields], @name_mapping.invert)
      ParamsHelper.assign_and_clean_params({domains: :domain_names,head_user_id: :head_id},params[cname])
      prepare_array_fields(params[cname].keys.map(&:to_sym) & [:domain_names])
      department_validator = DepartmentValidation.new(params[cname],@item)
      render_custom_errors(department_validator,true) unless department_validator.valid?
    end

    def validate_filter_params
      if params.key?(:query)
        params[:query] = params[:query].strip
        params[:query] = params[:query][1..- 2].strip if params[:query] =~ /\"(.*)\"/
      end
      permitted_params = [
        *ApiConstants::DEFAULT_INDEX_FIELDS,
        *DepartmentConstants::INDEX_FIELDS,
        *ApiConstants::DEFAULT_SEARCH_FIELDS
      ]
      params.permit(*permitted_params)
      dept_filter = DepartmentFilterValidation.new(params, nil, true)
      render_errors(dept_filter.errors, dept_filter.error_options) unless dept_filter.valid?
    end

    def department_delegator
      validate_custom_date
      params_hash = params[cname]
      custom_fields = params_hash[:custom_field]
      @item.assign_attributes(validatable_delegator_attributes)
      delegator_params = {head_id: params_hash[:head_id], prime_user_id: params_hash[:prime_user_id],custom_fields: custom_fields }
      department_delegator = DepartmentDelegator.new(delegator_params,@item)
      render_custom_errors(department_delegator,true) unless department_delegator.valid?
      @item.department_users_attributes = {}.tap do |user_attributes|
        user_attributes[:head_id] = params_hash.delete(:head_id) if params_hash.key?(:head_id)
        user_attributes[:prime_user_id] = params_hash.delete(:prime_user_id) if params_hash.key?(:prime_user_id)
      end
    end

    def sanitize_params
      params_hash = params[cname]
      ParamsHelper.assign_checkbox_value(
        params_hash[:custom_fields],
        current_account.department_form_from_cache.custom_checkbox_fields.map(&:name)
      ) if params_hash[:custom_fields]
      ParamsHelper.assign_and_clean_params({custom_fields: :custom_field},params_hash)
      params_hash[:domain_names] = (params_hash[:domain_names] || (@item.try(:department_domains).try(:map,&:name))).try(:join,',')
    end
    
    def validatable_delegator_attributes
      params[cname].select { |key, value| (params[cname].delete(key); true) if DepartmentConstants::VALIDATABLE_DELEGATOR_ATTRIBUTES.include?(key) }
    end

    def set_custom_errors(item = @item)
       ErrorHelper.concat_messages(DepartmentConstants::CONCAT_FIELDS,item)
       ErrorHelper.rename_error_fields(DepartmentConstants::FIELD_MAPPINGS.merge(@name_mapping), item)
    end

    def error_options_mappings
      @name_mapping.merge(DepartmentConstants::FIELD_MAPPINGS)
    end

    def render_blueprint(item, root)
      @json_response = Itil::DepartmentBlueprint.render(item, view: :public_api, root: root)
      render "/json_response"
    end

    def index_scoper
      # exact match search
      if params[:ids].present?
        ids = params[:ids].split(',').map(&:strip).reject(&:blank?).map(&:to_i)
        ids.present? ? scoper.where(id: ids) : scoper.none
      elsif params.key?(:query)
        name_value = params[:query].split(':', 2)[1]
        name_value = name_value[1..-2]
        escaped_name = RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(name_value).try(:gsub, '&amp;', '&'))
        scoper.where(name: escaped_name)
      elsif params[:q].present?
        # full text search
        search_term = RailsFullSanitizer.sanitize(params[:q].strip)
        scoper.where(["name LIKE ?", "%#{search_term}%"])
      else
        scoper
      end
    end

    def validate_custom_date
      return if params[cname][:custom_field].blank?
      param_custom_date_fields = ((current_account.department_forms.first.custom_date_fields.map { |cf| cf.name }) & params[cname][:custom_field].keys)
      return if param_custom_date_fields.blank?
      param_custom_date_fields.each { |custom_field_name| params[cname][:custom_field][custom_field_name] = params[cname][:custom_field][custom_field_name].to_s.split("T")[0] }
    end

    def order_clause
      order_by = (params[:order_by].to_s.strip.presence || WorkspaceStrategies::Helpers::Department.fetch('default_order_by')).to_s
      order_type = (params[:order_type].to_s.strip.presence || WorkspaceStrategies::Helpers::Department.fetch('default_order_type')).to_s
      { order_by => order_type }
    end

    def initialize_search_parameters
      super
      @klasses = ['Itil::Department']
      @search_context = :fullTextSearch
      @fallback = true
      @no_render = true
    end

    def construct_es_params
      super.tap do |es_params|
        es_params[:sort_by] = (params[:order_by].to_s.strip.presence || WorkspaceStrategies::Helpers::Department.fetch('default_order_by')).to_s
        es_params[:sort_direction] = (params[:order_type].to_s.strip.presence || WorkspaceStrategies::Helpers::Department.fetch('default_order_type')).to_s
        es_params[:size] = @size
        es_params[:from] = @offset
        es_params[:freshquery] = SearchUtil.construct_freshquery_with_workspace_id(params[:q], Workspace.current.display_id)
      end
    end

  def esv2_department_models
    { 'department' => { model: 'Itil::Department', associations: [:department_domains, :flexifield_0, :prime_user, :head] } }
  end
end
