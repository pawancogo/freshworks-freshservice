# frozen_string_literal: true
class CredentialDelegator < BaseDelegator

  validate :name_uniqueness

  def initialize(record, name)
    super(record)
    @name = name
  end

  private

  def name_uniqueness
    return unless Workspace.bound_identifier.itil_credentials.where.not(id: id).exists?(name: @name.strip)
    errors.add(:credentials, 'duplicate_value', message: :ams_name_already_taken)
  end

end
