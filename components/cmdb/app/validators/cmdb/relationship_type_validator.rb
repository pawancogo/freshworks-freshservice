# frozen_string_literal: true
class Cmdb::RelationshipTypeValidator < ApiValidator
  private

  def invalid?
    !valid?
  end

  def valid?
    Account.current.relationship_types.exists?(id: value)
  end

  def custom_error_options
    {relationship_type: value}
  end
end
