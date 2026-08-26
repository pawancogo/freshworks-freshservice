# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Sharepoint::Api::Datasource::Create do

  describe '#call' do
    it 'calls Datasource Create API with valid values' do
      body = {
        type: 'sharepoint',
        config: {
          domain: 'suryadavinci',
          tenant_id: '1234',
          client_id: SHAREPOINT_CONFIG[:client_id],
          client_secret: SHAREPOINT_CONFIG[:client_secret]
        }
      }
      allow(FederatedSearch::Datasource::Create).to receive(:new).with(params: body).and_return(double('Create', call: 'success'))
      expect(Sharepoint::Api::Datasource::Create.new(params: {
        tenant_id: '1234', 
        domain: 'suryadavinci.sharepoint.com'
      }).call).to eq('success')
    end
  end
end
