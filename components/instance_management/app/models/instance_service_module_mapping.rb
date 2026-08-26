# frozen_string_literal: true
class InstanceServiceModuleMapping < ApplicationRecord
  not_sharded
  self.primary_key = :id

  belongs_to :instance_service, class_name: 'InstanceService'

  before_save :validate_service_id
  after_commit :clear_im_caches

  enum status: { inactive: 0, initiated: 1, in_progress: 2, active: 3, error: 4 }

  scope :active_modules, -> { where(status: InstanceServiceModuleMapping.statuses[:active]) }

  scope :inactive_modules, -> { includes(:instance_service).where.not(status: InstanceServiceModuleMapping.statuses[:active]) }

  scope :remote_modules, -> { includes(:instance_service).where(instance_services: { is_remote: true }) }

  scope :active_remote_modules, -> { active_modules.remote_modules }

  scope :live_modules, -> { includes(:instance_service).where.not(status: %w(inactive error)) }

  def validate_service_id
    raise(ActiveRecord::Rollback, 'Invalid instance_service_id value') unless InstanceService.exists?(instance_service_id)
  end

  def active?
    status.eql?('active')
  end

  def global_module
    module_config_data['global']
  end

  def local_module
    module_config_data['local']
  end

  # TO-DO: uncomment after implementing the onboarding flow from SDK is implemented
  # def initiate_module_onboarding
  #   update!(status: :initiated)
  #   response = instance_service.initiate_module_onboarding(module_onboarding_params)
  #   handle_onboarding_response(response[:code], response[:body])
  # end

  def set_active_status
    update!(status: :active)
  end

  private

  def clear_im_caches
    Cache::Memcache::InstanceModulesConfiguration.clear_all_caches
  end

  # TO-DO: uncomment after implementing the onboarding flow from SDK is implemented
  # def module_onboarding_params
  #   {
  #     module_configuration: module_config_name,
  #     module_name: module_name,
  #     global_module: global_module
  #   }
  # end

  # TO-DO: uncomment after implementing the onboarding flow from SDK is implemented
  # def handle_onboarding_response(response_code, response_body)
  #   if response_code == 200
  #     update!(status: :in_progress)
  #   else
  #     update!(status: :error)
  #     Rails.logger.error "Error while onboarding module: #{response_body}"
  #   end
  # end
end
