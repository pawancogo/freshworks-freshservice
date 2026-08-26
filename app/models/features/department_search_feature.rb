# frozen_string_literal: true

class DepartmentSearchFeature < Features::Feature
  after_commit :update_account_data_version

  private

  # when enabling/disabling this feature, ticket fields API response changes
  def update_account_data_version
    return true if account.new_signup?
    DataVersion::Account.reset_field_versions(account_id: account_id)
  end
end
