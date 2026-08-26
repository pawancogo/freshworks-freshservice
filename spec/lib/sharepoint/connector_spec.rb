# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Sharepoint::Connector do

  def resource_double
    instance_double(Integrations::IntegratedResource, config_data: {
      datasource_id: 1,
      domain: 'suryadavinci.sharepoint.com',
      tenant_id: '1234'
    })
  end

  def sharepoint_integration_double
    instance_double(Integrations::InstalledApplication,
                    integrated_resources: [resource_double]
    )
  end

  CRAWLABLE_RESPONSE = [{
                          'identifier' => 'https://suryadavinci.sharepoint.com/sites/Policies',
                          'url' => 'https://suryadavinci.sharepoint.com/sites/Policies',
                          'display_name' => 'B Policies',
                          'personal' => false
                        },
                        {
                          'identifier' => 'https://suryadavinci.sharepoint.com/sites/Policies',
                          'url' => 'https://suryadavinci.sharepoint.com/sites/Policies',
                          'display_name' => 'A Policies',
                          'personal' => false
                        },
                        {
                          'identifier' => 'https://suryadavinci.sharepoint.com/sites/SolutionArticles',
                          'url' => 'https://suryadavinci.sharepoint.com/sites/SolutionArticles',
                          'display_name' => 'Solution Articles',
                          'personal' => true
                        }].map(&:with_indifferent_access)
  describe '#self.all' do
    context 'when sharepoint is not integrated' do
      it 'returns empty' do
        allow(Account.current).to receive(:sharepoint_integration).and_return(nil)
        expect(Sharepoint::Connector.all).to eq([])
      end
    end
    context 'when sharepoint is integrated' do
      it 'returns empty' do
        allow(Account.current).to receive(:sharepoint_integration).and_return(sharepoint_integration_double)
        Sharepoint::Connector.all.each do |connector|
          expect(connector).to be_a(Sharepoint::Connector)
        end
      end
    end
  end

  describe '#self.all_datasources' do
    it 'returns all datasources' do
      allow(FederatedSearch::Datasource::Index).to receive(:new).and_return(double('Index', call: [{ id: 1 }]))
      expect(Sharepoint::Connector.all_datasources).to eq([{ id: 1 }])
    end
  end

  describe '#installed?' do
    context 'when resource is present' do
      it 'returns true' do
        resources_double = double('resources')
        allow(Account.current).to receive(:sharepoint_integration).and_return(instance_double(Integrations::InstalledApplication,
                                                                                              integrated_resources: resources_double
                                                                              ))
        allow(resources_double).to receive(:find_by).with(id: 1).and_return(resource_double)
        expect(Sharepoint::Connector.new(id: 1).installed?).to eq(true)
      end
    end
    context 'when resource is not present' do
      it 'returns false' do
        resources_double = double('resources')
        allow(Account.current).to receive(:sharepoint_integration).and_return(instance_double(Integrations::InstalledApplication,
                                                                                              integrated_resources: resources_double
                                                                              ))
        allow(resources_double).to receive(:find_by).with(id: 1).and_return(nil)
        expect(Sharepoint::Connector.new(id: 1).installed?).to eq(false)
      end
    end
  end

  describe '#update_datasource' do
    it 'calls Datasource Update API with valid params' do
      allow(Sharepoint::Api::Datasource::Update).to receive(:new).with(
        params: {
          site_ids: ['https://sample.sharepoint.com'],
          datasource_id: 1
        }
      ).and_return(double('Update', call: 'updated'))
      allow(FederatedSearch::Datasource::Activate).to receive(:new).with(datasource_id: 1).and_return(double('Activate', call: 'activated'))
      expect(
        Sharepoint::Connector
          .new(resource: resource_double)
          .update_datasource(site_ids: ['https://sample.sharepoint.com'])
      ).to eq('activated')
    end
  end

  describe '#selected_sites' do
    context 'when allowed_list has only one site' do
      it 'returns the allowed list as an array' do
        datasource_double = double('GetDatasource', call: { params: { allowed_list: "https://domain.sharepoint.com/sites/site1" } })
        allow(FederatedSearch::Datasource::GetDatasource).to receive(:new)
                                                               .with(datasource_id: 1)
                                                               .and_return(datasource_double)
        expect(
          Sharepoint::Connector
            .new(resource: resource_double)
            .selected_sites
        ).to eq(['https://domain.sharepoint.com/sites/site1'])
      end
    end
    context 'when allowed_list has multiple sites' do
      it 'escapes the allowed list string and returnsan array' do
        datasource_double = double('GetDatasource', call: { params: { allowed_list: "https://domain.sharepoint.com/sites/site1\",\"https://domain.sharepoint.com/sites/site2\",\"https://domain.sharepoint.com/sites/site3" } })
        allow(FederatedSearch::Datasource::GetDatasource).to receive(:new)
                                                               .with(datasource_id: 1)
                                                               .and_return(datasource_double)
        expect(
          Sharepoint::Connector
            .new(resource: resource_double)
            .selected_sites
        ).to eq(['https://domain.sharepoint.com/sites/site1',
                 'https://domain.sharepoint.com/sites/site2',
                 'https://domain.sharepoint.com/sites/site3'
                ])
      end
    end
  end

  describe '#datasource' do
    it 'returns datasource' do
      datasource_double = double('GetDatasource', call: { id: 1, params: { allowed_list: "https://domain.sharepoint.com/sites/site1" } })
      allow(FederatedSearch::Datasource::GetDatasource).to receive(:new)
                                                             .with(datasource_id: 1)
                                                             .and_return(datasource_double)
      expect(
        Sharepoint::Connector
          .new(resource: resource_double)
          .datasource
      ).to eq({ id: 1, params: { allowed_list: "https://domain.sharepoint.com/sites/site1" } })
    end
  end
  describe '#create_datasource' do
    context 'when create datasource api is failure' do
      it 'returns false' do
        dummy_config_data = {
          tenant_id: '1234',
          installed_by: 1234,
          domain: 'suryadavinci.sharepoint.com'
        }.with_indifferent_access
        create_double = double('CreateDouble', call: double('Response', success?: false))
        allow(Sharepoint::Api::Datasource::Create).to receive(:new).with(params: dummy_config_data).and_return(create_double)
        dummy_resource = instance_double(Integrations::IntegratedResource, remote_integratable_id: '1234', config_data: dummy_config_data)
        expect(Sharepoint::Connector.new(resource: dummy_resource).create_datasource).to eq(false)
      end
    end
    context 'when create datasource api is success' do
      it 'creates remote integration and saves' do
        dummy_config_data = {
          tenant_id: '1234',
          installed_by: 1234,
          domain: 'suryadavinci.sharepoint.com'
        }.with_indifferent_access
        create_double = double('CreateDouble', call: double('Response', success?: true, body: { id: 1 }))
        allow(Sharepoint::Api::Datasource::Create).to receive(:new).with(params: dummy_config_data).and_return(create_double)
        dummy_resource = instance_double(Integrations::IntegratedResource, remote_integratable_id: '1234', config_data: dummy_config_data, save: true)
        allow(dummy_resource).to receive(:config_data=)
        allow_any_instance_of(Integrations::SharepointRemoteIntegration).to receive(:save).and_return(true)
        expect(Sharepoint::Connector.new(resource: dummy_resource).create_datasource).to eq(true)
      end
    end
  end

  describe '#activate_datasource' do
    it 'calls active datasource api' do
      allow(FederatedSearch::Datasource::Activate).to receive(:new).with(datasource_id: 1).and_return(double('Activate', call: 'activated'))
      expect(Sharepoint::Connector.new(resource: resource_double).activate_datasource).to eq('activated')
    end
  end

  describe '#sync_history' do
    it 'calls sync_history api' do
      allow(FederatedSearch::Datasource::SyncHistory).to receive(:new).with(datasource_id: 1).and_return(double('SyncHistory', call: 'SyncHistory'))
      expect(Sharepoint::Connector.new(resource: resource_double).sync_history).to eq('SyncHistory')
    end
  end

  describe '#datasource_id=' do
    it 'calls config_data on the resource' do
      resource = Integrations::IntegratedResource.new
      connector = Sharepoint::Connector.new(resource: resource)
      connector.datasource_id = 1
      expect(resource.config_data).to eq(datasource_id: 1)
    end
  end

  describe '#delete_datasource' do
    context 'when datasource id is not present' do
      it 'returns nil' do
        resource = instance_double(Integrations::IntegratedResource, config_data: { datasource_id: nil })
        expect(Sharepoint::Connector.new(resource: resource).delete_datasource).to eq(nil)
      end
    end
    context 'when datasource is present' do
      it 'calls delete api & deleted remote integration' do
        delete_service = instance_double(FederatedSearch::Datasource::Delete)
        expect(FederatedSearch::Datasource::Delete).to receive(:new).with(datasource_id: 1).and_return(delete_service)
        expect(delete_service).to receive(:call).and_return('DeleteResponse')
        connector = Sharepoint::Connector.new(resource: resource_double)
        connector.delete_datasource
      end
    end
  end

  describe '#non_personal_sites' do
    it 'returns only non personal sites, sorts the response by display name' do
      allow(FederatedSearch::Datasource::Crawlable).to receive(:new).with(datasource_id: 1, skip_token: nil).and_return(double('crawlable', call: double('Faraday::Response', status: 200, body: CRAWLABLE_RESPONSE)))
      expect(Sharepoint::Connector.new(resource: resource_double).non_personal_sites).to eq(CRAWLABLE_RESPONSE.first(2).reverse)
    end
  end

  describe '#sites' do
    it 'returns calls the crawlable api' do
      allow(FederatedSearch::Datasource::Crawlable).to receive(:new).with(datasource_id: 1, skip_token: nil).and_return(double('crawlable', call: double('Faraday::Response', status: 200, body: CRAWLABLE_RESPONSE)))
      expect(Sharepoint::Connector.new(resource: resource_double).sites.body).to eq(CRAWLABLE_RESPONSE)
    end
  end

  describe '#domain' do
    it 'calls domain on resource' do
      expect(Sharepoint::Connector.new(resource: resource_double).domain).to eq('suryadavinci.sharepoint.com')
    end
  end

  describe '#datasource_id' do
    it 'calls datasource_id on resource' do
      expect(Sharepoint::Connector.new(resource: resource_double).datasource_id).to eq(1)
    end
  end

  describe '#tenant_id' do
    it 'calls tenant_id on resource' do
      expect(Sharepoint::Connector.new(resource: resource_double).tenant_id).to eq('1234')
    end
  end

  describe '#method-missing' do
    context 'when method is not defined in integrated resource' do
      it 'raises NoMethodError' do
        connector = Sharepoint::Connector.new(resource: resource_double)
        expect { connector.undefined_method }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#next_page_skip_token' do
    it 'returns the skip_token from the sites headers' do
      sites_double = double('Sites', headers: { 'skip_token' => 'some_token' })
      connector = Sharepoint::Connector.new(resource: resource_double)
      allow(connector).to receive(:sites).and_return(sites_double)
      expect(connector.next_page_skip_token).to eq('some_token')
    end

    it 'does not returns the skip_token from the sites headers' do
      sites_double = double('Sites', headers: { 'skip_token' => nil })
      connector = Sharepoint::Connector.new(resource: resource_double)
      allow(connector).to receive(:sites).and_return(sites_double)
      expect(connector.next_page_skip_token).to be nil
    end
  end
end
