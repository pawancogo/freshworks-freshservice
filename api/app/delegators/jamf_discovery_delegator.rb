# frozen_string_literal: true
class JamfDiscoveryDelegator < BaseDelegator
  attr_reader :credential_id

  validate :credentials_type

  def initialize(params, credential = nil, record = nil)
    @credential = credential
    super(record)
  end

  private

  def credentials_type
    errors.add(:base, code: :credential_not_found, message: :credential_not_found) and return if @credential.blank?
    errors.add(:base, code: :invalid_credential_type, message: :invalid_credential_type, cred_type: Itil::CredentialsConstants::TYPES[@credential.credential_type]) unless @credential.oauth2?
  end
end
