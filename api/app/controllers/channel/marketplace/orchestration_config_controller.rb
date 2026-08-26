# frozen_string_literal: true
class Channel::Marketplace::OrchestrationConfigController < Itil::CredentialsController
  include Workflow::OrchestrationData
  include CredentialStoreHelper

  skip_before_action :check_privilege, :load_object
  before_action :sanitize_params, :validate_params, only: :seedable_data

  SEEDABLE_MODULES = %w(workflows service_items)

  def seedable_data
    seed_data = send(params[:type]).dig(params[:app_name].to_sym)
    items = seed_data.class.eql?(Hash) ? [{name: seed_data[:name]}] : seed_data.map { |x| {name: x[:name]} }
    @response_data = { seedable_data: { "#{params[:type]}" => items } }
    render '/response'
  end

  def get_credential
    credential = Account.current.itil_credentials.active_credentials.find_by(id: params[:credential_id])
    if credential.present?
      @response_data = get_auth_details(credential)
      render '/response'
    else
      @response_data = { status: 404, body: 'Not Found' }
      render '/response', status: :not_found
    end
  end

  private

  # rubocop:disable Metrics/AbcSize
  def validate_params
    params.permit(*[:type, :app_name], *ApiConstants::DEFAULT_INDEX_FIELDS)
    errors = {}
    error_options = {}
    if params.key?(:type) && SEEDABLE_MODULES.exclude?(params[:type])
      errors[:type] = :not_included
      error_options[:type] = { list: SEEDABLE_MODULES.join(', ') }
    end
    if params.key?(:app_name) && errors.empty? && send(params[:type]).keys.exclude?(params[:app_name].to_sym)
      errors[:app_name] = :not_included
      error_options[:app_name] = {list: send(params[:type]).keys}
    end
    render_errors(errors, error_options) if errors.present?
  end
  # rubocop:enable Metrics/AbcSize

  def sanitize_params
    @wf_position = 0
    @data_ids = {}
  end

  def data_ids
    @data_ids
  end

  def scoper
    Workspace.primary_workspace::itil_credentials.includes(:last_updated_user)
  end

  def admin_module
    false
  end

  def force_jwt_auth_except_actions
    %i[search]
  end
end
