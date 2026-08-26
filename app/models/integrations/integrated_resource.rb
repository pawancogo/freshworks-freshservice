class Integrations::IntegratedResource < ApplicationRecord
  
  self.primary_key = :id  
  serialize :config_data, Hash

  belongs_to :installed_application, :class_name => 'Integrations::InstalledApplication'
  belongs_to :local_integratable, :polymorphic => true
  belongs_to_account

  before_create :set_integratable_type
  after_commit :destroy_sharepoint, on: :destroy
  after_commit :slack_workspace_deregister, on: :destroy
  after_commit_for_account :deregister_msteams, on: :destroy, mode: :msp

  def self.createResource(params)
    ir_params = params[:integrated_resource]
    ir_config = ir_params.delete(:config_data)
    ir_params.delete(:error)
    return if ir_params.blank?
    ir_params[:installed_application] ||= find_installed_application(ir_params[:account] || Account.current, params['application_id'])
    ir = new(ir_params)
    ir.config_data = ir_config
    ir.save!
    return ir
  end

  def self.get_resource(params)
    resource_params = params[:integrated_resource]
    return if resource_params.blank? || resource_params[:local_integratable_id].blank? || resource_params[:local_integratable_type].blank? || params['application_id'].blank?
    installed_app = find_installed_application(resource_params[:account], params['application_id'])
    return if installed_app.blank?
    resource_params[:installed_application] = installed_app
    Integrations::IntegratedResource.find_by(local_integratable_id: resource_params[:local_integratable_id], installed_application_id: resource_params[:installed_application], local_integratable_type: @@integratable_type_map[resource_params[:local_integratable_type].to_sym])
  end

=begin #Not using this part of code anywhere
  def self.updateResource(params)
    irParams = params[:integrated_resource]
    unless irParams.blank?
      ir = irParams[:account].integrated_resources.find(irParams[:id])
      ir.local_integratable_id  = irParams[:local_integratable_id] if irParams.has_key?(:local_integratable_id) and irParams[:local_integratable_id].present?
      ir.remote_integratable_id  = irParams[:remote_integratable_id] if irParams.has_key?(:remote_integratable_id) and  irParams[:remote_integratable_id].present?
      ir.save!
      return ir
    end
  end
=end

  def self.delete_resource_by_remote_integratable_id(params)
    irParams = params[:integrated_resource]
    remote_integratable_id = irParams['remote_integratable_id']
    remoteIdArray = Integrations::IntegratedResource.joins("INNER JOIN installed_applications ON integrated_resources.installed_application_id=installed_applications.id")
      .where('integrated_resources.remote_integratable_id=? and installed_applications.account_id=?',remote_integratable_id, irParams[:account]).ids
    Integrations::IntegratedResource.delete(remoteIdArray) unless remoteIdArray.blank?
  end

  def self.deleteResource(params)
    irParams = params[:integrated_resource]
    unless(irParams.blank?)
      ir = Integrations::IntegratedResource.joins("INNER JOIN installed_applications ON integrated_resources.installed_application_id=installed_applications.id")
        .where(['integrated_resources.id=? and installed_applications.account_id=?',irParams[:id],irParams[:account]]).ids
      Integrations::IntegratedResource.delete(ir) unless ir.blank?
    end
  end

  def application_name
    installed_application.application.name
  end

  def to_liquid
  {
    'remote_integratable_id'=>remote_integratable_id,
    'id'=>id
  }
  end

  private

  def deregister_msteams
    # deregister channels using channel_id stored in integrated_resource for msteams multi tenancy scenarios
    return unless local_integratable_type.eql?('MSTEAMS')
    SidekiqWorker.enqueue(ServiceBot::RegistrationWorker, {action: :uninstall, configs: config_data})
    Integrations::MsteamsRemoteId.find_by(remote_id: config_data.dig(:inputs, :tenant_id))&.destroy
  end

  def slack_workspace_deregister
    return unless local_integratable_type.eql?('SLACK')
    SidekiqWorker.enqueue(ServiceBot::ChannelDeregisterWorker, configs: config_data, channel: :slack)
  end

  def destroy_sharepoint
    return unless application_name.eql?('sharepoint')
    Sharepoint::Connector.new(resource: self).delete_datasource
  end

  def set_integratable_type
    self.local_integratable_type = @@integratable_type_map[local_integratable_type.try(:to_sym)] || local_integratable_type
  end

  @@integratable_type_map = {
    'timesheet': Helpdesk::TimeSheet.name,
    'issue-tracking-ticket': Helpdesk::Ticket.name,
    'issue-tracking-problem': Itil::Problem.name,
    'issue-tracking-change': Itil::Change.name,
    'issue-tracking-release': Itil::Release.name,
    'Problem': Itil::Problem.name,
    'Change': Itil::Change.name,
    'Release': Itil::Release.name,
    'freshbooks': Itil::ItTask.name,
    'harvest': Itil::ItTask.name,
  }.merge!(TicketConstants::ESM_TICKET_TYPES_BY_NAME.map { |type, _id| { type.to_sym => Helpdesk::Ticket.name } }.inject(:merge))

  def self.find_installed_application(account, installed_application_id)
    return if account.blank? || installed_application_id.blank?
    account.installed_applications.find_by(application_id: installed_application_id)
  end
end
