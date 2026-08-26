# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('spec/support/channel/internal/auth_helper.rb')

module Channel
  module Internal
    RSpec.describe ContactFieldsController, type: :request do
      include Channel::Internal::AuthHelper

      let(:headers) { {} }

      before do
        @account.make_current
        headers['Authorization'] = auth_token
        Workspace.primary_workspace.make_current
      end

      describe 'GET /api/channel/internal/contact_fields' do
        it 'returns contact fields with internal_channel view' do
          host! @account.full_domain
          get '/api/channel/internal/contact_fields', headers: headers

          expect(response).to have_http_status(:ok)
          expect(response.content_type).to eq('application/json; charset=utf-8')

          json = JSON.parse(response.body)
          expect(json).to have_key('contact_fields')
          expect(json['contact_fields']).to be_an(Array)
          expect(json['contact_fields']).not_to be_empty

          field = json['contact_fields'].first
          expect(field).to have_key('id')
          expect(field).to have_key('name')
          expect(field).to have_key('type')
        end

        it 'strips cf_ prefix from custom field names' do
          host! @account.full_domain
          get '/api/channel/internal/contact_fields', headers: headers

          json = JSON.parse(response.body)
          custom_field = json['contact_fields'].find { |f| f['default'] == false }
          next unless custom_field

          db_field = @account.contact_fields.find(custom_field['id'])
          if db_field.name.starts_with?('cf_')
            expect(custom_field['name']).to eq(db_field.name[3..-1])
          else
            expect(custom_field['name']).to eq(db_field.name)
          end
        end

        it 'returns name as-is for default fields without cf_ prefix' do
          host! @account.full_domain
          get '/api/channel/internal/contact_fields', headers: headers

          json = JSON.parse(response.body)
          default_field = json['contact_fields'].find { |f| f['default'] == true }
          expect(default_field).to be_present
          expect(default_field['name']).not_to start_with('cf_')
        end

        it 'includes field_group_visibility in the response' do
          host! @account.full_domain
          get '/api/channel/internal/contact_fields', headers: headers

          json = JSON.parse(response.body)
          json['contact_fields'].each do |field|
            expect(field).to have_key('field_group_visibility')
          end
        end
      end
    end
  end
end
