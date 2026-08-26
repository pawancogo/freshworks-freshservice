# frozen_string_literal: true

RSpec.describe PortalVersionsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include PortalVersionsHelpers

  before do
    setup
    stub_private_api
    allow_any_instance_of(PortalVersionsController).to receive(:allowed_to_access?).and_return(true)
  end

  def request_params
    { version: '_' }
  end

  describe '#download' do
    it 'returns a zip file' do
      login_as(admin)
      get(:download, params: request_params.merge({ portal_id: @account.main_portal.id }))
      expect(response.header['Content-Type']).to include 'application/zip'
    end

    context 'when portal id is present in params' do
      context 'when the portal id valid' do
        context 'when portal is in legacy' do
          it 'download the legacy portal customization' do
            login_as(admin)
            portal_version = Account.current.support_v2_enabled? ? :v2 : :v1
            portal = create_child_portal
            get(:download, params: request_params.merge({portal_id: portal.id }))
            legacy_content_with_portal = legacy_customized_content(@account.main_portal, portal_version)
            response_content = extract_files_from_zip(@response.body)
            (legacy_content_with_portal.keys - [:preferences]).each do |key|
              expect(response_content["#{key}.txt"]).to eq(legacy_content_with_portal[key])
            end
            destroy_child_portal(portal.id)
          end
        end

        context 'when portal is in versioned' do
          it 'download the portal versioned customization' do
            login_as(admin)
            allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
            allow_any_instance_of(Account).to receive(:portal_designer?).and_return(true)
            portal = create_portal_with_customized_version(admin)
            get(:download, params: request_params.merge({ portal_id: portal.id }))
            versioned_content_with_portal = versioned_customized_content(portal)
            response_content = extract_files_from_zip(@response.body)
            (versioned_content_with_portal.keys - %w[preferences translations portal]).each do |key|
              expect(response_content["#{key}.txt"]).to eq(versioned_content_with_portal[key])
            end
            destroy_child_portal(portal.id)
          end
        end
      end

      context 'when the portal id is not valid' do
        it 'sends the validation failure' do
          allow_any_instance_of(PortalVersionsController).to receive(:render_base_error).with(:validation_failed, :unprocessable_entity) do
            @controller.response.status = :unprocessable_entity
            @controller.render plain: 'Validation failed', status: :unprocessable_entity
          end
          get(:download, params: request_params.merge({ portal_id: Faker::Number.number(digits: 10)}))
          expect(response).to have_http_status(:unprocessable_entity)
          expect(response.body).to eq('Validation failed')
        end
      end
    end

    context 'when portal id is not present in params' do
      context 'when main_portal version is not empty' do
        it 'download the versioned customization' do
          allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
          allow_any_instance_of(Account).to receive(:portal_designer?).and_return(true)
          portal = create_portal_with_customized_version(admin)
          version = create_customized_version_in_portal(admin, portal)
          allow_any_instance_of(Account).to receive(:main_portal_from_cache).and_return(portal)
          allow_any_instance_of(Portal).to receive(:current_version).and_return(version)
          get(:download, params: request_params)
          versioned_content_with_portal = versioned_customized_content(portal)
          response_content = extract_files_from_zip(@response.body)
          (versioned_content_with_portal.keys - %w[preferences translations portal]).each do |key|
            expect(response_content["#{key}.txt"]).to eq(versioned_content_with_portal[key])
          end
          destroy_child_portal(portal.id)
        end
      end

      context 'when main_portal version is empty' do
        it 'download the legacy customization' do
          login_as(admin)
          portal = create_child_portal
          portal_version = Account.current.support_v2_enabled? ? :v2 : :v1
          allow_any_instance_of(Account).to receive(:main_portal_from_cache).and_return(portal)
          get(:download, params: request_params)
          legacy_content_with_portal = legacy_customized_content(portal, portal_version)
          response_content = extract_files_from_zip(@response.body)
          (legacy_content_with_portal.keys - [:preferences]).each do |key|
            expect(response_content["#{key}.txt"]).to eq(legacy_content_with_portal[key])
          end
          destroy_child_portal(portal.id)
        end
      end
    end
  end
end
