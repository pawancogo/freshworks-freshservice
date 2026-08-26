# frozen_string_literal: true
class CredentialsDelegator < BaseDelegator
  attr_accessor :credential

  validate :credentials_type

  def initialize(credential_data, record = nil)
    @credential = Account.current.itil_credentials.active_credentials.find_by(id: credential_data[:credential_id])
    super(record)
  end

  private

  def credentials_type
    errors.add(:base, code: :credential_not_found, message: :credential_not_found) and return if @credential.blank?
    errors.add(:base, code: :invalid_credential_type, message: :invalid_credential_type, cred_type: Itil::CredentialsConstants::TYPES[@credential.credential_type]) unless @credential.api_key_auth?
  end
end
