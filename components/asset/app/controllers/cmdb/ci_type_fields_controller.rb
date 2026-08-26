class Cmdb::CiTypeFieldsController < Admin::AdminController

  include Cmdb::CiTypesHelper
  include GlobalOnlyModuleValidationConcern

  before_action { |c| c.requires_feature :cmdb }
  before_action :load_ci, only: [:edit, :edit_ci_types, :update]
  before_action :load_cis, only: [:edit, :edit_ci_types]

  def edit
    respond_to do |format|
    format.html {
      @ancestors = ci_scoper.find_from_cache({id: params[:id]}).path
      @citype = @ancestors.last
      @form_field_json = Asset::CustomFields.group_fields(@ancestors)
      return @form_field_json
    }
    end
  end

  def edit_ci_types
  end

  def update
    store_deleted_field_ids(JSON.parse params[:jsonData]) if valid_reverse_sync?
    ci_type_field_obj = Asset::CustomFields.new(current_account, @ci_type, params)
    ci_type_field_obj.set_position('edit', params[:jsonData])
    enqueue_reverse_sync
    if ci_type_field_obj.invalid_fields.empty?
      flash[:notice] = t('cmdb.ci_type.update_success', :ci_type_name => @ci_type.label)
      redirect_to cmdb_ci_types_path 
    else
      err_str = custom_field_error_message (ci_type_field_obj.invalid_fields)
      flash[:error] = err_str unless err_str.blank?
      redirect_back(fallback_location: root_path)
    end
  end

  private

  def admin_module
    true
  end

  def custom_field_error_message(invalid_fields)
    err_str = ""
    invalid_fields.each do |tf|
      tf.errors.each do |error|
        msg = error.message
        if(!err_str.include? "#{tf.label} : #{msg}")
          err_str << " #{tf.label} : #{msg}" 
        end
      end
    end
    err_str
  end

  def scoper
    current_account.ci_type_fields
  end

  def ci_scoper
    current_account.ci_types
  end

  def load_ci
    @ci_type = ci_scoper.find_from_cache({id: params[:id]})
  end

  def load_cis
    @ci_types = get_select_options ci_scoper
  end

  def enqueue_reverse_sync
    SidekiqWorker.enqueue(Sandbox::ReverseSyncWorker, {
      table_name: 'Cmdb::CiTypeField',
      module_name: 'Cmdb::CiTypeField',
      deleted_record_ids: @deleted_field_ids,
      user_id: User.current.id,
      reorder_scope: { ci_type_id: @ci_type.id }
    }) if valid_reverse_sync?
  end

  def store_deleted_field_ids(fields)
    @deleted_field_ids = fields.select { |field| field['action'].eql?('delete') }
    @deleted_field_ids = @deleted_field_ids.map { |field| field['id'] }
  end

  def valid_reverse_sync?
    Workspace.multi_workspace_mode? && Workspace.current.global_workspace? && Account.current.has_sandbox?
  end
end
