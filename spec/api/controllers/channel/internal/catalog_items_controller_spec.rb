
# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))

module Channel
  module Internal
    RSpec.describe CatalogItemsController, type: :controller do
      include JsonPattern
      include Channel::Internal::AuthHelper

      let(:catalog_item) { double('Catalog::Item', id: 1) }
      let(:scoper) { double('Scoper') }

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
        allow(controller).to receive(:scoper).and_return(scoper)
        allow(Catalog::ItemBlueprint).to receive(:render_as_hash).and_return({ id: 1 })
      end

      describe '#show' do
        context 'when item is found by id' do
          before do
            allow(scoper).to receive(:find_by).with(id: '1').and_return(catalog_item)
          end

          it 'renders the catalog item with 200' do
            get :show, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: '1' }, format: :json
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when item is not found by id' do
          before do
            allow(scoper).to receive(:find_by).with(id: '10001').and_return(nil)
          end

          it 'returns 404 not found' do
            get :show, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: '10001' }, format: :json
            expect(response).to have_http_status(:not_found)
          end
        end

        context 'with lookup_by=display_id query param' do
          context 'when item is found by display_id' do
            before do
              allow(scoper).to receive(:find_by).with(display_id: '100').and_return(catalog_item)
            end

            it 'renders the catalog item with 200' do
              get :show, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: '100', lookup_by: 'display_id' }, format: :json
              expect(response).to have_http_status(:ok)
            end
          end

          context 'when item is not found by display_id' do
            before do
              allow(scoper).to receive(:find_by).with(display_id: '999').and_return(nil)
            end

            it 'returns 404 not found' do
              get :show, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: '999', lookup_by: 'display_id' }, format: :json
              expect(response).to have_http_status(:not_found)
            end
          end
        end
      end
    end
  end
end
