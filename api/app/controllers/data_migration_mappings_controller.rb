class DataMigrationMappingsController < ApiApplicationController
  before_action :delegator_validation, only: [:create, :update]
  before_action :validate_filter_params, only: :index
  def index
    super
    request_params_operation
    render_view(DataMigrationMappingBlueprint, @items, :ok, {view: :private_index, root: :data_migration_mappings})
  end

  def show
    super
    render_private_response(:ok)
  end

  def create
    @item.save ? render_private_response(:created) : render_custom_errors
  end

  def update
    @item.update(params_hash(params[cname])) ? render_private_response(:ok) : render_custom_errors(@item)
  end

  private

  def scoper
    current_account.data_migration_mappings.un_archieved_workspace
  end

  def validate_filter_params
    additional_fields = [:agent_group_id, :workspace_id]
    super(additional_fields)
  end

  def request_params_operation
    group_id = params['agent_group_id']
    workspace_id = params['workspace_id']
    workspace_group_mapping(group_id, workspace_id)
  end

  def workspace_group_mapping(group_id, workspace_id)
    if group_id && workspace_id
      workspace_ids = filter_by_workspace_id(workspace_id)
      @items = filter_by_group_id(group_id, workspace_ids)
    elsif group_id
      @items = filter_by_group_id(group_id, scoper)
    elsif workspace_id
      @items = filter_by_workspace_id(workspace_id)
    end
  end

  def filter_by_group_id(group_id, data_mappings)
    data_mappings.select do |mapping|
      mapping.group_mappings.any? { |group_mapping| group_mapping['source_group_id'] == group_id.to_i || group_mapping['target_group_id'] == group_id.to_i }
    end
  end

  def filter_by_workspace_id(workspace_id)
    [scoper.find_by(target_workspace_id: workspace_id)].compact
  end

  def validate_params
    data_migration_mapping_validator = DataMigrationMappingValidation.new(params[cname].merge({ id: params[:id] }))
    render_errors(data_migration_mapping_validator.errors, data_migration_mapping_validator.error_options) unless data_migration_mapping_validator.valid?
  end

  def permit_params
    params[cname][:group_mappings] = params[cname][:group_mappings]&.map { |m| m.except(:id) }
    params[cname].permit([:source_workspace_id, :target_workspace_id, group_mappings: [:source_group_id, :target_group_id]])
  end

  def render_private_response(status)
    render_view(DataMigrationMappingBlueprint, @item, status, {view: :private_index, root: :data_migration_mapping})
  end

  def delegator_validation
    delegator_params = params[cname].slice(:source_workspace_id, :target_workspace_id, :group_mappings)
    delegator = DataMigrationMappingDelegator.new(delegator_params)
    render_errors(delegator.errors, delegator.error_options) unless delegator.valid?
  end
end
