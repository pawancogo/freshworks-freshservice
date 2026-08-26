# frozen_string_literal:true
module CredentialStoreHelper
  def create_credential(params = {})
    create_params = {
      name: params[:name] || Faker::Name.name,
      credential_type: params[:credential_type] || Itil::CredentialsConstants::TYPES.keys.sample,
      active: params[:active] || 1,
      credential_data: params[:credential_data] || {}
    }
    create_params.merge!('oauth_token' => {}) if create_params[:credential_type] == Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0']
    credential = Account.current.itil_credentials.new(create_params)
    credential.save
    credential
  end
end
