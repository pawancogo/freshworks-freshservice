# frozen_string_literal: true

class ApiEmailConfigsController < ApiApplicationController
  before_action :sanitize_query_hash_params, :validate_query_hash_params, only: [:index], if: :query_hash_present?
  before_action :assign_query_params, only: [:index]

  def index
    # As maximum number of email config across prod is around 348 so limiting to return 400 records for safe side.
    render_view(EmailConfigBlueprint, filtered_email_configs, :ok, view: view, root: :email_configs)
  end

  private

  def scoper
    # Web follows customized order and default order by is name(which is not indexed). Hence falling back to to_emails which is indexed.
    if params[:workspace_ids].present?
      Account.current.email_configs.where(workspace_id: params[:workspace_ids].split(',').map(&:to_i).reject(&:zero?))
    else
      WorkspaceStrategies::Scoper::Base.new(mod: :all_email_configs, workspace: current_context).call
    end
  end

  def sanitize_query_hash_params
    params[:query_hash] = JSON.parse(params[:query_hash])
    render_errors( { query_hash: :invalid_value} ) and return unless params[:query_hash].is_a?(Array)
  rescue JSON::ParserError
    render_errors( { query_hash: :invalid_value} )
  end

  def validate_query_hash_params
    params[:query_hash].each do |query|
      query_validator = EmailConfigFilterQueryHashValidation.new(query)
      render_errors(query_validator.errors, query_validator.error_options) and return unless query_validator.valid?
    end
  end

  def filtered_email_configs
    base_scoper = params[:all_workspaces].to_s.to_bool ? scoper.exclude_archived_ws : scoper
    base_scoper.filter_records(params: params, filter: filter_class.to_s).records
  end

  def filter_class
    EmailConfigFilter
  end

  def validate_filter_params
    params.permit(*ApiConstants::DEFAULT_PARAMS, *permitted_params)
  end

  def assign_query_params
    ParamsHelper.assign_and_clean_params({ query_hash: :data_hash }, params)
  end

  def query_hash_present?
    params[:query_hash].present?
  end

  def permitted_params
    %i(workspace_id query_hash all_workspaces workspace_ids)
  end

  def view
    :private_api_index
  end

  # Set workspace context only if all_workspaces is set as false or nil
  # When current_context is nil, account_scope is used
  def current_context
    return if params[:all_workspaces].to_s.to_bool

    super
  end
end
