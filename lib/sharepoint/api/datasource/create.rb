# frozen_string_literal: true

class Sharepoint::Api::Datasource::Create
  def initialize(params:)
    @params = params
    @account = Account.current
  end

  def call
    FederatedSearch::Datasource::Create.new(params: body).call
  end

  def body
    {
      type: 'sharepoint',
      config: {
        domain: @params[:domain].split('.').first,
        tenant_id: @params[:tenant_id],
        client_id: SHAREPOINT_CONFIG[:client_id],
        client_secret: SHAREPOINT_CONFIG[:client_secret]
      }
    }
  end
end


