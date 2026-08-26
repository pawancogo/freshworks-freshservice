class MspPluginFeature < Features::Feature

  include ::UtilityConcerns::CentralService
	include Itil::OthersRedis
  include Reports::Freshvisuals::ConfigPublisher

  validate :business_agent_presence, on: :create
  after_commit :push_to_central_v2, :update_account_data_version

  def trigger_post_signup_callbacks
    push_to_central_v2
  end
	private

  def business_agent_presence
    errors.add(:base, 'Msp mode cannot be enabled if we have business agents Addons') if account.business_agent_type_addon?
    errors.add(:base, 'Msp mode cannot be enabled if account is in esm cloud') if account.esm_cloud_type?
  end

  def account_mode_changes(central_operation)
    (central_operation == :create) ? ['Service Desk', 'MSP'] : ['MSP', 'Service Desk']
  end

  def push_to_central_v2
    params = Account.current.collect_properties_v2
    params[:central_changes][:model_changes] = {mode: account_mode_changes(central_v2_operation)}
    super(params)
  end

  def should_hypertrail_consume?(action, model_changes)
    return false if action == :update && model_changes.blank?
    true
  end

  # when enabling/disabling this feature, ticket fields API response changes
  def update_account_data_version
    return if account.new_signup?
    DataVersion::Account.reset_field_versions(account_id: account_id)
  end
end
