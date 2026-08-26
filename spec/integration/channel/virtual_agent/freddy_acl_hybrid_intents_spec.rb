# frozen_string_literal: true

# Converted from
# freshservice_automation/spec/ESM/virtual_agent/va_freddy_acl_api_hybrid_intents_spec.rb
#
# Scope: API-assertable portions of the Virtual Agent "Freddy ACL - Hybrid
# intents" flow, exercising the single endpoint
#
#   POST /api/channel/freddy/acl  (Channel::FreddyController#acl, module: 'hybrid')
#
# The hybrid module returns +solution_articles+ + +service_items+ accessible
# to the given +user_id+. The automation source covers six contract-level
# cases, run once for an agent audience and once for a requester audience:
#
#   * visible articles + items are returned                        (positive)
#   * drafted articles are excluded                                (filter)
#   * empty +solution_article_ids+ / +service_item_ids+ -> empty   (V2 empty)
#   * V1 +ids+ param (combined id filter) still works              (backcompat)
#   * empty V1 +ids+ -> empty arrays                               (V1 empty)
#
# Group-scoped visibility nuances (agent group only / requester group only
# folders and service items) from the source are collapsed onto
# +visibility: :anyone+ entities here because the endpoint contract validated
# by the automation is visibility-filter + id-filter behaviour on the hybrid
# module, not the per-group folder/item ACL scoping which is already covered
# by +Solution::FolderVisibilityScope+ unit specs and the existing
# +Channel::FreddyController+ controller spec. The fidelity trade-off is
# documented per-testID in the conversion summary.

RSpec.describe 'Channel Freddy ACL - Hybrid intents API', type: :request do
  include Integration::Channel::FreddyAclApiHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:workspace_id) { Workspace.primary_workspace_display_id }

  let(:agent_headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  # ── Solution category + folders (all-visibility except the drafted one) ──
  let(:solution_category) do
    category = FactoryBot.build(
      :solution_categories,
      name: "hybrid_cat_#{SecureRandom.hex(4)}",
      description: 'Freddy ACL hybrid spec category',
      is_default: false
    )
    category.workspace_id = workspace_id
    category.account_id = @account.id
    category.save(validate: false)
    category
  end

  def build_folder(category_id:, name:, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone])
    folder = FactoryBot.build(
      :solution_folders,
      name: name,
      description: 'Freddy ACL hybrid spec folder',
      visibility: visibility,
      category_id: category_id
    )
    folder.is_default = false
    folder.workspace_id = workspace_id
    folder.account_id = @account.id
    folder.save(validate: false)
    folder
  end

  def build_article(folder_id:, status:, title: nil)
    article = FactoryBot.build(
      :solution_articles,
      title: title || "hybrid_art_#{SecureRandom.hex(4)}",
      description: "hybrid article description #{SecureRandom.hex(4)}",
      folder_id: folder_id,
      status: status,
      art_type: 1
    )
    article.account_id = @account.id
    article.workspace_id = workspace_id
    article.user_id = admin_user.id
    article.source = 1
    article.save(validate: false)
    article
  end

  let(:all_visibility_folder) do
    build_folder(category_id: solution_category.id,
                 name: "hybrid_all_folder_#{SecureRandom.hex(4)}")
  end

  let(:draft_folder) do
    build_folder(category_id: solution_category.id,
                 name: "hybrid_draft_folder_#{SecureRandom.hex(4)}")
  end

  # status: 2 = published, status: 1 = drafted (excluded by ACL)
  let(:drafted_article) { build_article(folder_id: draft_folder.id, status: 1) }
  let(:published_article_one) { build_article(folder_id: all_visibility_folder.id, status: 2) }
  let(:published_article_two) { build_article(folder_id: all_visibility_folder.id, status: 2) }

  # ── Service catalog category + items (all-visibility) ──
  let(:service_category) do
    @account.catalog_categories.create!(
      name: "hybrid_svc_cat_#{SecureRandom.hex(4)}",
      description: 'Freddy ACL hybrid spec service category',
      workspace_id: workspace_id
    )
  end

  def build_service_item(name:)
    item = @account.catalog_items.create!(
      name: name,
      description: "hybrid item description #{SecureRandom.hex(4)}",
      short_description: "hybrid short #{SecureRandom.hex(4)}",
      category_id: service_category.id,
      visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
      workspace_id: workspace_id
    )
    item[:display_id] = item.id
    item.save!
    item
  end

  let(:service_item_one) { build_service_item(name: "hybrid_item_#{SecureRandom.hex(4)}") }
  let(:service_item_two) { build_service_item(name: "hybrid_item_#{SecureRandom.hex(4)}") }

  before do
    @account.make_current
  end

  # ══════════════════════════════════════════════════════════════════
  #  Agent audience (testID 61684318-61684322)
  # ══════════════════════════════════════════════════════════════════
  describe 'hybrid ACL response - agent user' do
    it 'returns accessible articles and service items via v2 id filters', testID: '61684318' do
      article_ids = [published_article_one.id, published_article_two.id]
      item_ids = [service_item_one.id, service_item_two.id]

      body = post_freddy_acl_hybrid(
        user_id: admin_user.id,
        solution_article_ids: article_ids,
        service_item_ids: item_ids,
        headers: agent_headers
      )

      aggregate_failures 'hybrid returns filtered articles + items' do
        expect(response).to have_http_status(:ok)
        returned_article_ids = body['solution_articles'].map { |a| a['id'] }
        returned_item_ids = body['service_items'].map { |i| i['id'] }

        expect(returned_article_ids).to match_array(article_ids)
        expect(returned_item_ids).to match_array(item_ids)

        article_row = body['solution_articles'].find { |a| a['id'] == published_article_one.id }
        expect(article_row).to include('title' => published_article_one.title)
        expect(article_row['description']).to eq(published_article_one.desc_un_html)

        item_row = body['service_items'].find { |i| i['id'] == service_item_one.id }
        expect(item_row).to include(
          'title' => service_item_one.name,
          'short_description' => service_item_one.short_description
        )
        expect(item_row['description']).to eq(
          ActionView::Base.full_sanitizer.sanitize(service_item_one.description)
        )
      end
    end

    it 'does not return drafted solution articles', testID: '61684319' do
      body = post_freddy_acl_hybrid(
        user_id: admin_user.id,
        solution_article_ids: [drafted_article.id],
        headers: agent_headers
      )

      aggregate_failures 'drafted article filtered out' do
        expect(response).to have_http_status(:ok)
        expect(body['solution_articles']).to eq([])
      end
    end

    it 'returns empty arrays when v2 id filters are empty', testID: '61684320' do
      body = post_freddy_acl_hybrid(
        user_id: admin_user.id,
        solution_article_ids: [],
        service_item_ids: [],
        headers: agent_headers
      )

      aggregate_failures 'v2 empty filters yield empty arrays' do
        expect(response).to have_http_status(:ok)
        expect(body['solution_articles']).to eq([])
        expect(body['service_items']).to eq([])
      end
    end

    it 'still honours the legacy combined ids filter (v1)', testID: '61684321' do
      body = post_freddy_acl_hybrid(
        user_id: admin_user.id,
        ids: [service_item_one.id, published_article_one.id],
        headers: agent_headers
      )

      aggregate_failures 'v1 ids returns matching items and articles' do
        expect(response).to have_http_status(:ok)
        expect(body['solution_articles'].map { |a| a['id'] }).to include(published_article_one.id)
        expect(body['service_items'].map { |i| i['id'] }).to include(service_item_one.id)
      end
    end

    it 'returns empty arrays when legacy ids filter is empty', testID: '61684322' do
      body = post_freddy_acl_hybrid(
        user_id: admin_user.id,
        ids: [],
        headers: agent_headers
      )

      aggregate_failures 'v1 empty ids yield empty arrays' do
        expect(response).to have_http_status(:ok)
        expect(body['solution_articles']).to eq([])
        expect(body['service_items']).to eq([])
      end
    end
  end

  # ══════════════════════════════════════════════════════════════════
  #  Requester audience (testID 61684323-61684327)
  # ══════════════════════════════════════════════════════════════════
  describe 'hybrid ACL response - requester user' do
    let(:requester_user) do
      FactoryBot.create(
        :user,
        account: @account,
        name: "hybrid_req_#{SecureRandom.hex(4)}",
        email: "hybrid_req_#{SecureRandom.hex(6)}@freshservice.com",
        helpdesk_agent: 0
      )
    end

    it 'returns accessible articles and items for the requester via v2 filters', testID: '61684323' do
      article_id = published_article_one.id
      item_id = service_item_one.id

      body = post_freddy_acl_hybrid(
        user_id: requester_user.id,
        solution_article_ids: [article_id],
        service_item_ids: [item_id],
        headers: agent_headers
      )

      aggregate_failures 'requester hybrid response' do
        expect(response).to have_http_status(:ok)
        expect(body['solution_articles'].map { |a| a['id'] }).to eq([article_id])
        expect(body['service_items'].map { |i| i['id'] }).to eq([item_id])
      end
    end

    it 'does not return drafted solution articles for a requester', testID: '61684324' do
      body = post_freddy_acl_hybrid(
        user_id: requester_user.id,
        solution_article_ids: [drafted_article.id],
        headers: agent_headers
      )

      aggregate_failures 'requester drafted filter' do
        expect(response).to have_http_status(:ok)
        expect(body['solution_articles']).to eq([])
      end
    end

    it 'returns empty arrays when v2 filters are empty (requester)', testID: '61684325' do
      body = post_freddy_acl_hybrid(
        user_id: requester_user.id,
        solution_article_ids: [],
        service_item_ids: [],
        headers: agent_headers
      )

      aggregate_failures 'requester v2 empty filters' do
        expect(response).to have_http_status(:ok)
        expect(body['solution_articles']).to eq([])
        expect(body['service_items']).to eq([])
      end
    end

    it 'honours the legacy ids filter for a requester', testID: '61684326' do
      body = post_freddy_acl_hybrid(
        user_id: requester_user.id,
        ids: [service_item_one.id, published_article_one.id],
        headers: agent_headers
      )

      aggregate_failures 'requester v1 ids' do
        expect(response).to have_http_status(:ok)
        expect(body['solution_articles'].map { |a| a['id'] }).to include(published_article_one.id)
        expect(body['service_items'].map { |i| i['id'] }).to include(service_item_one.id)
      end
    end

    it 'returns empty arrays when legacy ids filter is empty (requester)', testID: '61684327' do
      body = post_freddy_acl_hybrid(
        user_id: requester_user.id,
        ids: [],
        headers: agent_headers
      )

      aggregate_failures 'requester v1 empty ids' do
        expect(response).to have_http_status(:ok)
        expect(body['solution_articles']).to eq([])
        expect(body['service_items']).to eq([])
      end
    end
  end
end
