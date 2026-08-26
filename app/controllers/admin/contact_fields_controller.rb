class Admin::ContactFieldsController < Admin::AdminController

  inherits_custom_fields_controller
  
  include Cache::Memcache::ContactField
  include GlobalOnlyModuleValidationConcern

  before_action :validate_user_field_group, :validate_default_fields, only: :update, unless: -> { Account.current.old_sandbox? }

  ALLOWED_REQUESTER_FIELD_PROPERTIES_FOR_UPDATE = %w[id editable_in_signup required_in_portal field_options].freeze

  def index
   @fields_to_render = index_scoper
   fields = []
   respond_to do |format|
      format.html do
        if !current_account.old_sandbox?
          field_groups = current_account.user_field_groups_from_cache
          fields = { fields: final_fields_to_render, meta: { next_position: @fields_to_render.last.position }, user_field_groups: JSON.parse(UserFieldGroupBlueprint.render(field_groups, view: :private_api)) }
        else
          fields = { fields: final_fields_to_render, meta: { next_position: @fields_to_render.last.position } }
        end
        @fields_json =  fields.to_json
      end
      format.xml  { render xml:  @fields_to_render }
      format.json { render json: @fields_to_render }
    end
  end

  def update
    store_deleted_field_ids(JSON.parse params[:jsonData]) if valid_reverse_sync?
    super
    enqueue_reverse_sync
    clear_contact_fields_cache
    module_name = @fields_posted.first&.dig(:field_options, 'agent_field') ? "agentsField" : "requestersField"
    redirect_to admin_contact_fields_path(anchor: "#{module_name}")
  end
  
  private

    def scoper_class
      ContactField
    end

  def index_scoper
    if !current_account.old_sandbox?
      @index_scoper ||= (current_account.contact_form.all_freshid_fields + current_account.contact_form.all_non_freshid_fields)
    else
      @index_scoper ||= current_account.freshid_org_v2_enabled? ? (current_account.contact_form.freshid_fields + current_account.contact_form.non_freshid_fields) : current_account.contact_form.contact_fields
    end
  end

    def final_fields_to_render
      @fields_to_render.map do |field|
        field[:field_options] = { required_for_agent: field[:required_for_agent], required_in_portal: field[:required_in_portal],
                                  visible_in_portal: field[:visible_in_portal], editable_in_portal: field[:editable_in_portal],
                                  editable_in_signup: field[:editable_in_signup], required_for_admin: field[:required_for_admin],
                                  required_in_agent_portal: field[:required_in_agent_portal], 
                                  visible_in_agent_portal: field[:visible_in_agent_portal],
                                  editable_in_agent_portal: field[:editable_in_agent_portal],agent_field: false,
                                  freshid_field: field.freshid_field?
                                  }.to_json
        field = field.as_json({ methods: [:dom_type, :admin_choices, :action, :type, :type_as_token, :editable]}).values.first
        field = current_account.old_sandbox? ? field.except('user_field_group_id') : field
        field.merge!(agent_default_field: false )      
      end   
    end

    def flash_message(errors)
      unless errors.empty?
        flash[:error]  = errors
      else
        flash[:notice] = t(:'flash.cf.success')
      end
    end

    def store_deleted_field_ids(fields)
      @deleted_field_ids = fields.select { |field| field['action'].eql?('delete') }
      @deleted_field_ids = @deleted_field_ids.map { |field| field['id'] }
    end

    def valid_reverse_sync?
      Workspace.multi_workspace_mode? && Workspace.current.global_workspace? && Account.current.has_sandbox?
    end

    def enqueue_reverse_sync
      return unless valid_reverse_sync?
      SidekiqWorker.enqueue(Sandbox::ReverseSyncWorker, {
        table_name: 'ContactField',
        module_name: 'ContactField',
        deleted_record_ids: @deleted_field_ids,
        user_id: User.current.id
      })
    end

  def validate_user_field_group
    request_params = JSON.parse params[:jsonData]
    # check if user_field_group ids are valid / exists
    user_field_group_ids = request_params.map { |field| field['user_field_group_id'] }.uniq
    user_field_groups = Account.current.user_field_groups_from_cache.select { |group| user_field_group_ids.include?(group.id) }
    return unless user_field_groups.count != user_field_group_ids.count
    redirect_with_error(request_params, t(:'flash.cf.edit.invalid_user_field_group'))
  end

  def validate_default_fields
    request_params = JSON.parse params[:jsonData]
    request_params = remove_non_editable_fields(request_params)
    validate_additional_information_group_fields(request_params)
  end

  def remove_non_editable_fields(request_params)
    basic_information_group = Account.current.user_basic_info_field_group
    if request_params.first.dig('field_options', 'agent_field')
      # if agent fields are being updated, then basic information group fields are completely non-editable, so remove them from request.
      request_params = request_params.reject { |field| field['user_field_group_id'] == basic_information_group.id }
    else
      # if requester fields are being updated, then only few properties of basic information group fields are allowed to be updated.
      request_params.select { |field| field['user_field_group_id'] == basic_information_group.id }
                    .each { |field| field.slice!(*ALLOWED_REQUESTER_FIELD_PROPERTIES_FOR_UPDATE) }
    end
    params[:jsonData] = request_params.to_json
    request_params
  end

  # default fields from additional information group should not be moved to other groups
  def validate_additional_information_group_fields(request_params)
    additional_information_group = Account.current.user_additional_info_field_group
    default_contact_field_ids = additional_information_group.contact_fields.select(&:default_field?).map(&:id)
    request_params.each do |field|
      if default_contact_field_ids.include?(field['id']) && field['user_field_group_id'] != additional_information_group.id
        redirect_with_error(request_params, t(:'flash.cf.edit.default_fields_update_not_permitted'))
        return
      end
    end
  end

  def redirect_with_error(request_params, error)
    flash[:error] = error
    module_name = request_params.first.dig('field_options', 'agent_field') ? 'agentsField' : 'requestersField'
    redirect_to admin_contact_fields_path(anchor: "#{module_name}")
  end
end
