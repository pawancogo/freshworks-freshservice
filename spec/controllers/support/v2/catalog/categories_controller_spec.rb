# frozen_string_literal: true

require 'spec_helper'
describe Support::V2::Catalog::CategoriesController, type: :controller do
  include GroupHelper
  include APIAuthHelper
  include Catalog::ItemHelper
  include Itil::RequesterGroupHelper
  include AttachmentHelper
  include WorkspaceHelper
  include UsersHelper
  include ClientHelper

  setup :activate_authlogic

  before_all do
    @account.features.service_catalog.create
    @category = create_service_category
    @package = create_service_item_with_additional_items(@category.id)
    @item = create_service_item(@category.id)
    @error_keys = ['error']
    @show_keys = %w[
      id display_id name description quantity_visibility requested_for icon_url
      short_description attachment_visibility cc_enabled? cc_only_company? ci_type_id
      package loaned? fields locations attachment_mandatory category
    ]
    @additional_items_keys = %w[
      id name display_id short_description description quantity_visibility icon_url
      mandatory attachment_mandatory attachment_visibility
    ]
    @service_request_keys = %w[id subject human_display_id workspace_id]
    @business_rules_key = %w[business_rules user items_data]
    @user = create_dummy_customer
    @sd_agent_role = @account.roles.find_by(name: 'IT Agent')
    @admin_agent = get_admin
    @requester_group = create_requester_group(@account)
    @requester_group_user = add_new_user(
      @account,
      requester_group_ids: [@requester_group.id]
    )
    @requester_group_item = create_service_item(
      @category.id,
      group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
      requester_group_visibilities: { group_id: @requester_group.id }
    )
    Integrations::Application.install_or_update(
      'freshdesk',
      @account.id,
      { fd_domain: @account.full_domain, integration_id: Random.rand(100) }
    )
  end

  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  describe '#Fetch Children For Multi Level Hierarchy' do
    before do
      allow_any_instance_of(Account).to receive(:current).and_return(@account)
      allow_any_instance_of(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:should_show_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    context 'With valid logged in user' do
      before(:each) do
        log_in(@user)
      end

      it 'lists all child categories with category hierarchy enabled' do
        parent_category = create_service_category
        parent_category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        parent_category.save!
        second_level_parent_category = create_service_category
        second_level_parent_category.ancestry = parent_category.id
        second_level_parent_category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        second_level_parent_category.save!
        second_level_parent_category.reload
        parent_category.reload
        allow_any_instance_of(ServiceObjects::Catalog::FetchCategoryChildrenService)
          .to receive(:admin_in_agent_portal?)
          .and_return(false)
        get :children, params: { id: parent_category.id.to_i }, format: :json
        expect(response).to be_successful
        response_content = parse_json(response)
        expect(response_content['data'].first['id']).to eq(second_level_parent_category.id)
        expect(response_content['meta']['show_more']).to be false
      end

      it 'lists child categories without hierarchy info if none exists' do
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        category.save!
        second_level_parent_category = create_service_category
        second_level_parent_category.ancestry = category.id
        second_level_parent_category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        second_level_parent_category.save!
        second_level_parent_category.category_hierarchy.destroy
        second_level_parent_category.reload
        get :children, params: { id: category.id.to_i }, format: :json
        expect(response).to be_successful
        expect(parse_json(response)['data'].first['id']).to eq(second_level_parent_category.id)
      end

      it 'returns empty when invalid parent category is passed' do
        category = create_service_category

        get :children, params: { id: category.id + 1000 }, format: :json
        expect(response).to be_successful
        expect(parse_json(response)).to be_empty
      end

      it 'returns pagination values correctly when fetching less than 30 children' do
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        category.save!
        20.times { create_child_service_category(parent_id: category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s) }

        get :children, params: { id: category.id }, format: :json

        expect(response).to be_successful
        response_content = parse_json(response)
        expect(response_content['data'].size).to eq(category.descendants.count)
        expect(response_content['meta']['show_more']).to be false
      end

      it 'invokes pagination when fetching more than 30 children' do
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        category.save!
        31.times { create_child_service_category(parent_id: category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s) }

        get :children, params: { id: category.id }, format: :json

        expect(response).to be_successful
        response_content = parse_json(response)
        expect(response_content['meta']['show_more']).to be true
        expect(response_content['data'].size).to eq(30)
      end

      it 'traverses next page when fetching more than 30 children' do
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        category.save!
        category.reload
        65.times { create_child_service_category(parent_id: category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s) }
        category.reload

        get :children, params: { id: category.id, page: 1 }, format: :json
        expect(response).to be_successful
        response_content = parse_json(response)
        expect(response_content['meta']['show_more']).to be true
        expect(response_content['data'].size).to eq(30)
      end

      it 'returns show_more as false when third page is unavailable' do
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        category.save!
        35.times { create_child_service_category(parent_id: category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s) }

        get :children, params: { id: category.id, page: 2 }, format: :json

        expect(response).to be_successful
        response_content = parse_json(response)
        expect(response_content['meta']['show_more']).to be false
        expect(response_content['data'].size).to eq(5)
      end

      it 'returns show_more as true when third page is available from second pagination' do
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        category.save!
        65.times { create_child_service_category(parent_id: category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s) }

        get :children, params: { id: category.id, page: 2 }, format: :json

        expect(response).to be_successful
        response_content = parse_json(response)
        expect(response_content['meta']['show_more']).to be true
        expect(response_content['data'].size).to eq(30)
      end
    end

    context 'when account mode is msp', account_mode: :msp do
      before(:each) do
        log_in(@agent)
      end

      let(:parent_category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

      # All client
      let(:all_client_child_category) { create_child_service_category(parent_id: parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:all_client_catalog_item) { create_service_item(all_client_child_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }

      # Specific client
      let(:workspace1) { create_client }
      let(:workspace2) { create_client }
      let(:specific_client_child_category) { create_child_service_category(parent_id: parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:specific_client_catalog_item) { create_service_item(specific_client_child_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace1.display_id], visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }

      # None client
      let(:none_client_child_category) { create_child_service_category(parent_id: parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:none_client_catalog_item) { create_service_item(none_client_child_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [], visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }

      # Draft
      let(:draft_child_category) { create_child_service_category(parent_id: parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:draft_catalog_item) { create_service_item(draft_child_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]) }

      let(:params) { { id: parent_category.id } }

      context 'when applicable to workspace is all clients' do
        before do
          allow_any_instance_of(User).to receive(:tagged_workspace_id).and_return(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        end

        it 'should list all client child categories' do
          get :children, params: params, format: :json
          expect(response).to have_http_status(:ok)
          response_category_names = parsed_response['data'].map { |category| category['name'] }
          expect(response_category_names).to include(all_client_child_category.name)
        end

        it 'should not list specific client child category' do
          get :children, params: params, format: :json
          expect(response).to have_http_status(:ok)
          response_category_names = parsed_response['data'].map { |category| category['name'] }
          expect(response_category_names).not_to include(specific_client_child_category.name)
        end

        it 'should not list none client child category' do
          get :children, params: params, format: :json
          expect(response).to have_http_status(:ok)
          response_category_names = parsed_response['data'].map { |category| category['name'] }
          expect(response_category_names).not_to include(none_client_child_category.name)
        end

        it 'should not list draft child category' do
          get :children, params: params, format: :json
          expect(response).to have_http_status(:ok)
          response_category_names = parsed_response['data'].map { |category| category['name'] }
          expect(response_category_names).not_to include(draft_child_category.name)
        end
      end

      context 'when applicable to workspace is specific clients' do
        before do
          allow_any_instance_of(User).to receive(:tagged_workspace_id).and_return(workspace1.display_id)
        end

        it 'should list all and specific client child categories', testID: %w(61770782) do
          get :children, params: params, format: :json
          expect(response).to have_http_status(:ok)
          response_category_names = parsed_response['data'].map { |category| category['name'] }
          expect(response_category_names).to include(all_client_child_category.name)
          expect(response_category_names).to include(specific_client_child_category.name)
        end

        it 'should not list none client child category', testID: %w(61770782) do
          get :children, params: params, format: :json
          expect(response).to have_http_status(:ok)
          response_category_names = parsed_response['data'].map { |category| category['name'] }
          expect(response_category_names).not_to include(none_client_child_category.name)
        end

        it 'should not list draft child category', testID: %w(61770782) do
          get :children, params: params, format: :json
          expect(response).to have_http_status(:ok)
          response_category_names = parsed_response['data'].map { |category| category['name'] }
          expect(response_category_names).not_to include(draft_child_category.name)
        end

        context 'when second workspace id is passed' do
          before do
            allow_any_instance_of(User).to receive(:tagged_workspace_id).and_return(workspace2.display_id)
          end

          it 'should list all client child categories' do
            get :children, params: params, format: :json
            expect(response).to have_http_status(:ok)
            response_category_names = parsed_response['data'].map { |category| category['name'] }
            expect(response_category_names).to include(all_client_child_category.name)
          end

          it 'should not list first client child categories', testID: %w(61770783) do
            get :children, params: params, format: :json
            expect(response).to have_http_status(:ok)
            response_category_names = parsed_response['data'].map { |category| category['name'] }
            expect(response_category_names).not_to include(specific_client_child_category.name)
          end
        end

        context 'when invalid workspace id is passed' do
          before do
            allow_any_instance_of(User).to receive(:tagged_workspace_id).and_return(Faker::Number.number(digits: 4))
            Account.current.catalog_items.delete_all
            Account.current.catalog_categories.where.not(id: parent_category.id).delete_all
          end

          it 'should not list any child categories', testID: %w(61770784) do
            get :children, params: params, format: :json
            expect(response).to have_http_status(:ok)
            expect(parsed_response).to be_empty
          end
        end
      end

      context 'when applicable to workspace is none' do
        before do
          allow_any_instance_of(User).to receive(:tagged_workspace_id).and_return(-1)
        end

        it 'should not list all client child category', testID: %w(61770785) do
          get :children, params: params, format: :json
          expect(response).to have_http_status(:ok)
          response_category_names = parsed_response['data'].map { |category| category['name'] }
          expect(response_category_names).not_to include(all_client_child_category.name)
        end

        it 'should not list specific client child category', testID: %w(61770785) do
          get :children, params: params, format: :json
          expect(response).to have_http_status(:ok)
          response_category_names = parsed_response['data'].map { |category| category['name'] }
          expect(response_category_names).not_to include(specific_client_child_category.name)
        end

        it 'should list none client child category', testID: %w(61770785) do
          get :children, params: params, format: :json
          expect(response).to have_http_status(:ok)
          response_category_names = parsed_response['data'].map { |category| category['name'] }
          expect(response_category_names).to include(none_client_child_category.name)
        end

        it 'should not list draft child category', testID: %w(61770785) do
          get :children, params: params, format: :json
          expect(response).to have_http_status(:ok)
          response_category_names = parsed_response['data'].map { |category| category['name'] }
          expect(response_category_names).not_to include(draft_child_category.name)
        end
      end
    end
  end
end
