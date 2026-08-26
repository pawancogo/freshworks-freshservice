# frozen_string_literal: true
class InstanceService < ApplicationRecord
  include ::InstanceManagement::InstanceServiceApiConcern

  not_sharded
  self.primary_key = :id

  has_many :instance_service_modules, class_name: 'InstanceServiceModuleMapping'

  validates :name, uniqueness: true
  validate :check_verified_status, on: [:create, :update]

  before_create :generate_primary_token

  scope :verified_services, -> { where(verified: true) }

  scope :itil_desk_service, -> { where(name: 'Freshservice') }

  def promote_secondary_token
    raise 'Secondary token is not present' if secondary_token.blank?

    update!(primary_token: secondary_token, secondary_token: nil)
  end

  def decrypted_primary_token
    decrypt_token(primary_token)
  end

  def decrypted_secondary_token
    secondary_token.present? ? decrypt_token(secondary_token) : nil
  end

  def valid_token?(token)
    decrypted_primary_token.eql?(token) || (secondary_token.present? && decrypted_secondary_token.eql?(token))
  rescue StandardError => e
    Rails.logger.error("Error validating token: #{e.message} :: #{e.backtrace.join("\n")}")
    false
  end

  private

  def make_api_request(request_params, path_key, path_params = nil)
    raise "#{name} Service not verified" unless verified

    if name == Rails.configuration.sandbox_core[:service_name]
      InstanceServiceApiClient.invoke_internal_request(request_params, path_key)
    else
      InstanceServiceApiClient.invoke_api_request(self, request_params, path_key, path_params)
    end
  end

  def check_verified_status
    errors.add(:verified, 'Cannot set verified status') if verified_was && verified_changed?
  end

  def generate_primary_token
    self.primary_token ||= generate_token
  end

  def generate_secondary_token
    update!(secondary_token: generate_token)
  end

  def generate_token
    TokenUtil.encrypt(SecureRandom.hex(20), encryption_algorithm, encryption_secret_key)
  end

  def decrypt_token(token)
    TokenUtil.decrypt(token, encryption_algorithm, encryption_secret_key)
  end

  def encryption_algorithm
    SANDBOX_SDK_CONFIG[:encryption][:algorithm]
  end

  def encryption_secret_key
    SANDBOX_SDK_CONFIG[:encryption][:secret_key]
  end
end
