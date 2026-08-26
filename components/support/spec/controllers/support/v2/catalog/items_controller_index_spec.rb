# frozen_string_literal: true

# Focused #index search args: when `params[:search_term]` is present, `#items` builds args for
# `Catalog::Item.search_item` and only adds `:applicable_to_workspace_id` when
# `WorkspaceStrategies::Helpers::AccountSignup.fetch('msp_account?')` is true (MSP account — see
# `AccountSignup#msp_msp_account?` vs `#itsm_msp_account?`). ITSM accounts omit that key.
#
# Kept separate from items_controller_spec.rb (heavy before_all) for faster loads.

require 'spec_helper'

describe Support::V2::Catalog::ItemsController, type: :controller do
  include Catalog::ItemHelper
  include UsersHelper
  include ClientHelper

  setup :activate_authlogic

  describe '#index' do
    before do
      @account.features.service_catalog.create unless @account.features_included?(:service_catalog)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      allow_any_instance_of(Account).to receive(:aurora_search_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      allow(Catalog::Item).to(receive(:search_items_v2).and_return(search_result))
    end

    let(:search_term) { 'adobe' }

    let(:search_result) { @account.catalog_items.where(id: item.id).paginate(page: 1, per_page: 30) }

    let(:request_params) do
      { search_term: search_term, category_id: category.id, popular: 'false' }
    end

    context 'when account mode is itsm' do
      before do
        user = add_new_user(@account)
        log_in(user)
      end

      let(:category) { create_service_category }
      let(:item) { create_service_item(category.id, name: 'Adobe Reader', short_description: 'adobe') }

      context 'when aurora search is enabled' do
        it 'should not use applicable_to_workspace_id to filter/search items' do
          expect(Catalog::Item).to receive(:search_item) do |_account, _cat, _term, args, *_rest|
            expect(args.keys).not_to include(:applicable_to_workspace_id)
          end.and_return(search_result)

          get :index, params: request_params, format: :json
          expect(response).to have_http_status(:ok)
        end

        it 'should list the items that are searched' do
          get :index, params: request_params, format: :json
          catalog_items = parsed_response.dig('items', 'catalog_items')
          expect(catalog_items).to be_present
          display_ids = catalog_items.map { |row| row['id'].to_i }
          expect(display_ids).to include(item.display_id)
        end
      end
    end

    context 'when account mode is msp', account_mode: :msp do
      before do
        user = add_new_user(@account, workspace_id: client.display_id)
        log_in(user)
      end

      let(:client) { create_client(@account, name: 'Client1', state: Workspace::WORKSPACE_STATE[:published]) }
      let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let(:item) do
        create_service_dummy_item_form(category.id, { name: 'Adobe Reader', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [client.display_id] })
      end

      context 'when aurora search is enabled' do
        it 'should use applicable_to_workspace_id to filter/search items' do
          expect(Catalog::Item).to receive(:search_item) do |_account, _cat, _term, args, *_rest|
            expect(args.keys).to include(:applicable_to_workspace_id)
            expect(args[:applicable_to_workspace_id]).to eq([client.display_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
          end.and_return(search_result)

          get :index, params: request_params, format: :json
          expect(response).to have_http_status(:ok)
        end

        it 'should list the items that are searched' do
          get :index, params: request_params, format: :json
          catalog_items = parsed_response.dig('items', 'catalog_items')
          expect(catalog_items).to be_present
          display_ids = catalog_items.map { |row| row['id'].to_i }
          expect(display_ids).to include(item.display_id)
        end
      end
    end
  end
end
