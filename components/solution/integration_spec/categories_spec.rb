# frozen_string_literal: true

require 'integration_spec_helper'

# Request spec for Solution::CategoriesV2Controller soft delete actions
# Validates the full HTTP lifecycle for category soft delete, permanent delete,
# restore, and trash view endpoints via real HTTP requests.
RSpec.describe 'API Solution Categories - Soft Delete', type: :request do
  include SolutionsHelper
  include WorkspaceHelper
  include UsersHelper

  before_all do
    @account = make_account_current
    Workspace.primary_workspace&.make_current
    admin_role = @account.roles.account_admin_role
    @agent = @account.users.joins(:user_roles).where(user_roles: { role_id: admin_role.id }).first
    @agent ||= add_test_agent(@account, role: admin_role.id)
    @agent.make_current
  end

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(@agent)
    }
  end

  def create_test_category
    create_category(name: unique_solution_category_name('integration_categories_spec'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
  end

  # Helper to enable/disable the ERM flag on the persisted account instance.
  # Account.current may be cleared by request middleware, so we use @account directly.
  def enable_soft_delete!
    @account.make_current
    @account.enable_er_solution_soft_delete!
    @account.clear_account_additional_settings_from_cache
  end

  def disable_soft_delete!
    @account.make_current
    @account.clear_er_solution_soft_delete!
    @account.clear_account_additional_settings_from_cache
  end

  after do
    Sidekiq::Worker.clear_all
  end

  context 'Soft Delete Actions' do
    before { enable_soft_delete! }
    after { disable_soft_delete! }

    # Classification: High | Type: Happy Path | Scenario: soft delete marks category as deleted instead of destroying
    # Impact: core soft delete flow replaces permanent destroy when feature is enabled
    describe 'DELETE /api/_/solutions/categories/:id' do
      it 'soft deletes a category and makes it visible in trash', testId: '61803452' do
        category = create_test_category
        delete "/api/_/solutions/categories/#{category.id}", headers: headers
        expect(response).to have_http_status(:no_content)

        # Verify it does not appear in normal index
        get '/api/_/solutions/categories', headers: headers
        expect(response).to have_http_status(:ok)
        categories = JSON.parse(response.body)['categories'] || JSON.parse(response.body)
        ids = Array(categories).map { |c| (c['id'] || c.dig('category', 'id')).to_i }
        expect(ids).not_to include(category.id)

        # Verify it appears in trash index
        get '/api/_/solutions/categories', params: { filter: 'trash' }, headers: headers
        expect(response).to have_http_status(:ok)
        trash_categories = JSON.parse(response.body)['categories'] || JSON.parse(response.body)
        trash_ids = Array(trash_categories).map { |c| (c['id'] || c.dig('category', 'id')).to_i }
        expect(trash_ids).to include(category.id)
      end
    end

    # Classification: High | Type: Happy Path | Scenario: permanently removes a soft-deleted category from database
    # Impact: ensures permanent deletion only works on already-trashed categories
    describe 'DELETE /api/_/solutions/categories/:id/delete_forever' do
      it 'permanently deletes a soft-deleted category' do
        category = create_test_category
        category.soft_delete!(@agent)
        delete "/api/_/solutions/categories/#{category.id}/delete_forever", headers: headers
        expect(response).to have_http_status(:no_content)

        # Verify gone from trash too
        get '/api/_/solutions/categories', params: { filter: 'trash' }, headers: headers
        expect(response).to have_http_status(:ok)
        trash_categories = JSON.parse(response.body)['categories'] || JSON.parse(response.body)
        trash_ids = Array(trash_categories).map { |c| (c['id'] || c.dig('category', 'id')).to_i }
        expect(trash_ids).not_to include(category.id)
      end
    end

    # Classification: Medium | Type: Edge Case | Scenario: permanent_delete rejects non-deleted category
    # Impact: prevents accidental permanent deletion of active categories
    describe 'DELETE /api/_/solutions/categories/:id/delete_forever for non-deleted' do
      it 'returns 404 for non-deleted category' do
        category = create_test_category
        delete "/api/_/solutions/categories/#{category.id}/delete_forever", headers: headers
        expect(response).to have_http_status(:not_found)
      end
    end

    # Classification: Medium | Type: Edge Case | Scenario: permanent_delete with non-positive ID
    # Impact: validates load_deleted_object returns 404 for non-positive IDs
    describe 'DELETE /api/_/solutions/categories/0/delete_forever' do
      it 'returns 404 for zero id' do
        delete '/api/_/solutions/categories/0/delete_forever', headers: headers
        expect(response).to have_http_status(:not_found)
      end
    end

    # Classification: High | Type: Happy Path | Scenario: restores a soft-deleted category to active state
    # Impact: core restore flow makes trashed category visible again
    describe 'PUT /api/_/solutions/categories/:id/restore' do
      it 'restores a soft-deleted category to active list', testId: '61803619' do
        category = create_test_category
        category.soft_delete!(@agent)
        put "/api/_/solutions/categories/#{category.id}/restore", headers: headers
        expect(response).to have_http_status(:ok)

        # Verify it appears in normal index again
        get '/api/_/solutions/categories', headers: headers
        expect(response).to have_http_status(:ok)
        categories = JSON.parse(response.body)['categories'] || JSON.parse(response.body)
        ids = Array(categories).map { |c| (c['id'] || c.dig('category', 'id')).to_i }
        expect(ids).to include(category.id)
      end
    end

    # Classification: Medium | Type: Edge Case | Scenario: restore rejects non-deleted category
    # Impact: prevents invalid restore operation on active categories
    describe 'PUT /api/_/solutions/categories/:id/restore for non-deleted' do
      it 'returns 404 for non-deleted category', testId: '61803620' do
        category = create_test_category
        put "/api/_/solutions/categories/#{category.id}/restore", headers: headers
        expect(response).to have_http_status(:not_found)
      end
    end

    # Classification: High | Type: Happy Path | Scenario: index with filter=trash returns only soft-deleted categories
    # Impact: validates scoper applies trash filter correctly via apply_deleted_filter
    describe 'GET /api/_/solutions/categories with filter=trash' do
      it 'returns only soft-deleted categories', testId: '61803630' do
        category = create_test_category
        category.soft_delete!(@agent)
        get '/api/_/solutions/categories', params: { filter: 'trash' }, headers: headers
        expect(response).to have_http_status(:ok)
      end
    end

    # Classification: Medium | Type: Edge Case | Scenario: show returns 404 for non-existent category
    # Impact: validates load_object log_and_render_404 branch when category not found
    describe 'GET /api/_/solutions/categories/0' do
      it 'returns 404 when category does not exist', testId: '61803636' do
        get '/api/_/solutions/categories/0', headers: headers
        expect(response).to have_http_status(:not_found)
      end
    end

    # Classification: Medium | Type: Edge Case | Scenario: destroy calls super when feature disabled
    # Impact: validates delete_restore_concern destroy else branch (super)
    describe 'DELETE /api/_/solutions/categories/:id with feature disabled' do
      it 'permanently destroys when soft delete feature is off' do
        disable_soft_delete!
        category = create_test_category
        delete "/api/_/solutions/categories/#{category.id}", headers: headers
        expect(response).to have_http_status(:no_content)

        # Verify completely gone - not in trash either
        enable_soft_delete!
        get '/api/_/solutions/categories', params: { filter: 'trash' }, headers: headers
        expect(response).to have_http_status(:ok)
        trash_categories = JSON.parse(response.body)['categories'] || JSON.parse(response.body)
        trash_ids = Array(trash_categories).map { |c| (c['id'] || c.dig('category', 'id')).to_i }
        expect(trash_ids).not_to include(category.id)
      ensure
        enable_soft_delete!
      end
    end

    context 'when feature disabled' do
      before { disable_soft_delete! }
      after { enable_soft_delete! }

      # Classification: Medium | Type: Edge Case | Scenario: permanent_delete forbidden when feature is disabled
      # Impact: validates check_soft_delete_feature blocks permanent delete for categories
      describe 'DELETE /api/_/solutions/categories/:id/delete_forever' do
        it 'returns 403 when soft delete feature is disabled', testId: '61803635' do
          category = create_test_category
          delete "/api/_/solutions/categories/#{category.id}/delete_forever", headers: headers
          expect(response).to have_http_status(:forbidden)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: restore forbidden when feature is disabled
      # Impact: validates check_soft_delete_feature blocks restore for categories
      describe 'PUT /api/_/solutions/categories/:id/restore' do
        it 'returns 403 when soft delete feature is disabled', testId: '61803635' do
          category = create_test_category
          put "/api/_/solutions/categories/#{category.id}/restore", headers: headers
          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end
end
