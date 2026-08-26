# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Sharepoint::Api::Datasource::Update do

  describe '#call' do
    context 'when 1 site id is passed in site_ids param' do
      it 'calls Datasource Update API with single site' do
        update_params = {
          datasource_id: 1,
          body: {
            params: {
              allowed_list: 'https://suryadavinci.sharepoint.com/sites/site1'
            }
          }
        }
        allow(FederatedSearch::Datasource::Update).to receive(:new).with(params: update_params).and_return(double('Update', call: 'success'))
        expect(Sharepoint::Api::Datasource::Update.new(params: {
          datasource_id: 1, 
          site_ids: ['https://suryadavinci.sharepoint.com/sites/site1']
        }).call).to eq('success')
      end
    end
    context 'when more than 1 site id is passed in site_ids param' do
      it 'calls Datasource Update API with site id escaped as a string' do
        update_params = {
          datasource_id: 1,
          body: {
            params: {
              allowed_list: "https://suryadavinci.sharepoint.com/sites/site1\",\"https://suryadavinci.sharepoint.com/sites/site2"
            }
          }
        }
        allow(FederatedSearch::Datasource::Update).to receive(:new).with(params: update_params).and_return(double('Update', call: 'success'))
        expect(Sharepoint::Api::Datasource::Update.new(params: {
          datasource_id: 1, 
          site_ids: ['https://suryadavinci.sharepoint.com/sites/site1', 'https://suryadavinci.sharepoint.com/sites/site2']
        }).call).to eq('success')
      end
    end
  end
  
  describe '#body' do
    context 'when site_ids is passed as empty' do
      it 'passes empty string' do
        update = Sharepoint::Api::Datasource::Update.new(params: {datasource_id: 1, site_ids: []})
        expect(update.send(:body)).to eq({
          params: {
            allowed_list: ''
          }
        })
      end
    end
  end
end
