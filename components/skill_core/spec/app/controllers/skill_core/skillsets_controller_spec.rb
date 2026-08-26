# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe SkillCore::SkillsetsController, type: :controller, v2_controller: true do
  routes { SkillCore::Engine.routes }

  include ControllerHelper

  setup :activate_authlogic

  let(:workspace) { @account.workspaces.primary_workspace }
  let(:workspace_id) { workspace.display_id }

  def wrap_cname(params)
    { skillset: params }
  end

  before do
    @account = Account.fetch_by_id(@account.id).make_current
    login_admin
    @account.features.freddy_skillsets.create
    allow(controller).to receive(:requires_temp_feature).and_return(true)
    stub_private_api
  end

  let(:workspace) { Workspace.current }
  let(:workspace_id) { workspace.try(:display_id) }

  describe '#index' do
    context 'published filter' do
      it 'lists published active, archived and default', testID: %w[61805706 61805707 61805716 61805718 61805729 61805731 61806786 61807208 61807270 61807273 61807277 61805708] do
        active = FactoryBot.create(:skillset, account_id: @account.id, workspace_id: workspace_id,
                                              name: "Published Active #{SecureRandom.hex(4)}")
        archived = FactoryBot.create(:skillset, :archived, account_id: @account.id, workspace_id: workspace_id,
                                                          name: "Published Archived #{SecureRandom.hex(4)}")
        default_skillset = FactoryBot.create(:skillset, :default, account_id: @account.id, workspace_id: workspace_id,
                                                                  name: "Default Published #{SecureRandom.hex(4)}")

        get :index, params: controller_params(workspace_id: workspace_id)[:params]

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        ids = json['skillsets'].map { |s| s['id'] }
        expect(ids).to include(active.id)
        expect(ids).to include(archived.id)
        expect(ids).to include(default_skillset.id)
        expect(json['meta']['total']).to eq(3)
        expect(json['meta']['deleted']).to eq(0)
        expect(json['meta']['archived']).to eq(1)
      end

      it 'excludes published deleted' do
        FactoryBot.create(:skillset, :deleted, account_id: @account.id, workspace_id: workspace_id,
                                               name: "Published Deleted #{SecureRandom.hex(4)}",
                                               status: SkillCore::Skillsets::Constants::STATUS[:published])

        get :index, params: controller_params(workspace_id: workspace_id)[:params]

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['skillsets']).to eq([])
        expect(json['meta']['total']).to eq(0)
        expect(json['meta']['deleted']).to eq(0)
        expect(json['meta']['archived']).to eq(0)
      end

      it 'excludes draft skillsets', testID: %w[61805732] do
        FactoryBot.create(:skillset, :draft, account_id: @account.id, workspace_id: workspace_id,
                                            name: "Draft #{SecureRandom.hex(4)}")

        get :index, params: controller_params(workspace_id: workspace_id)[:params]

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['skillsets']).to eq([])
        expect(json['meta']['total']).to eq(0)
        expect(json['meta']['deleted']).to eq(0)
        expect(json['meta']['archived']).to eq(0)
      end
    end

    context '#archived filter' do
      it 'lists published archived and excludes default', testID: %w[61805716 61807208 61807198 61807199 61807190] do
        archived_skillset = FactoryBot.create(:skillset, :archived, account_id: @account.id, workspace_id: workspace_id,
                                                               name: "Published Archived #{SecureRandom.hex(4)}")
        default_skillset = FactoryBot.create(:skillset, :default, account_id: @account.id, workspace_id: workspace_id,
                                                                  name: "Default Active #{SecureRandom.hex(4)}")

        get :index, params: controller_params(workspace_id: workspace_id, archived: 'true')[:params]

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        ids = json['skillsets'].map { |s| s['id'] }
        expect(ids).to include(archived_skillset.id)
        expect(ids).not_to include(default_skillset.id)
        expect(json['meta']['total']).to eq(1)
        expect(json['meta']['deleted']).to eq(0)
        expect(json['meta']['archived']).to eq(1)
      end
    end

    context '#latest filter' do
      it 'lists latest active, archived, draft deleted, default and published (excludes published deleted)', testID: %w[61811226 61807208 61811212 61811859] do
        active = FactoryBot.create(:skillset, account_id: @account.id, workspace_id: workspace_id,
                                              name: "Latest Active #{SecureRandom.hex(4)}",
                                              is_latest_version: true,
                                              status: SkillCore::Skillsets::Constants::STATUS[:published])
        archived = FactoryBot.create(:skillset, :archived, account_id: @account.id, workspace_id: workspace_id,
                                                          name: "Latest Archived #{SecureRandom.hex(4)}",
                                                          is_latest_version: true)
        draft_deleted = FactoryBot.create(:skillset, :draft, :deleted, account_id: @account.id, workspace_id: workspace_id,
                                                      name: "Latest Draft Deleted #{SecureRandom.hex(4)}",
                                                      is_latest_version: true)
        default_skillset = FactoryBot.create(:skillset, :default, account_id: @account.id, workspace_id: workspace_id,
                                                                   name: "Default Latest #{SecureRandom.hex(4)}",
                                                                   is_latest_version: true)
        published_deleted = FactoryBot.create(:skillset, :deleted, account_id: @account.id, workspace_id: workspace_id,
                                                      name: "Latest Published Deleted #{SecureRandom.hex(4)}",
                                                      is_latest_version: true)
        standalone_draft = FactoryBot.create(
          :skillset,
          :draft,
          account_id: @account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Standalone draft #{SecureRandom.hex(4)}",
          is_latest_version: true
        )

        get :index, params: controller_params(workspace_id: workspace_id, latest: 'true')[:params]

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        ids = json['skillsets'].map { |s| s['id'] }

        expect(ids).to eql([active.id, archived.id, draft_deleted.id, default_skillset.id, standalone_draft.id])
        expect(ids).not_to include(published_deleted.id)

        expect(json['meta']['total']).to eq(5)
        expect(json['meta']['deleted']).to eq(1)
        expect(json['meta']['archived']).to eq(1)

        by_id = json['skillsets'].index_by { |s| s['id'] }
        expect(by_id[active.id]['state_changes']).to eq([])
        expect(by_id[standalone_draft.id]['state_changes']).to eq(
          [SkillCore::Skillsets::Constants::STATE_CHANGES[:new]]
        )
      end

      it 'count excludes latest deleted' do
        active = FactoryBot.create(:skillset, account_id: @account.id, workspace_id: workspace_id,
                                              name: "Latest Active #{SecureRandom.hex(4)}",
                                              is_latest_version: true)
        draft_deleted = FactoryBot.create(:skillset, :draft, :deleted, account_id: @account.id, workspace_id: workspace_id,
                                                        name: "Latest Deleted #{SecureRandom.hex(4)}",
                                                        is_latest_version: true)

        get :index, params: controller_params(workspace_id: workspace_id, latest: 'true')[:params]

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        ids = json['skillsets'].map { |s| s['id'] }
        expect(ids).to include(active.id)
        expect(ids).to include(draft_deleted.id)
        expect(json['meta']['total']).to eq(2)
        expect(json['meta']['deleted']).to eq(1)
        expect(json['meta']['archived']).to eq(0)
      end
    end

    context 'latest=true and archived=true' do
      it 'lists latest archived' do
        skillset = FactoryBot.create(:skillset, :archived, account_id: @account.id, workspace_id: workspace_id,
                                                           name: "Latest Archived #{SecureRandom.hex(4)}",
                                                           is_latest_version: true)

        get :index, params: controller_params(workspace_id: workspace_id, latest: 'true', archived: 'true')[:params]

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['skillsets'].map { |s| s['id'] }).to include(skillset.id)
        expect(json['meta']['total']).to eq(1)
        expect(json['meta']['deleted']).to eq(0)
        expect(json['meta']['archived']).to eq(1)
      end
    end

    context 'search_term filter' do
      it 'filters by name substring', testID: %w[61805715] do
        token = SecureRandom.hex(4)
        matching = FactoryBot.create(:skillset, account_id: @account.id, workspace_id: workspace_id,
                                                name: "Alpha #{token.upcase} Beta")
        other = FactoryBot.create(:skillset, account_id: @account.id, workspace_id: workspace_id,
                                             name: "Other #{SecureRandom.hex(4)}")

        get :index, params: controller_params(workspace_id: workspace_id, search_term: token.downcase)[:params]

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        ids = json['skillsets'].map { |s| s['id'] }
        expect(ids).to include(matching.id)
        expect(ids).not_to include(other.id)
        expect(json['meta']['total']).to eq(1)
        expect(json['meta']['deleted']).to eq(0)
        expect(json['meta']['archived']).to eq(0)
      end

      it 'combines with archived filter', testID: %w[61805717 61805719] do
        token = SecureRandom.hex(4)
        archived = FactoryBot.create(:skillset, :archived, account_id: @account.id, workspace_id: workspace_id,
                                                            name: "Archived #{token} #{SecureRandom.hex(4)}")
        FactoryBot.create(:skillset, account_id: @account.id, workspace_id: workspace_id,
                                     name: "Active #{token} #{SecureRandom.hex(4)}")

        get :index, params: controller_params(workspace_id: workspace_id, archived: 'true', search_term: token)[:params]

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['skillsets'].map { |s| s['id'] }).to eq([archived.id])
        expect(json['meta']['total']).to eq(1)
        expect(json['meta']['deleted']).to eq(0)
        expect(json['meta']['archived']).to eq(1)
      end

      it 'ignores blank search_term' do
        s = FactoryBot.create(:skillset, account_id: @account.id, workspace_id: workspace_id,
                                         name: "Listed #{SecureRandom.hex(4)}")

        get :index, params: controller_params(workspace_id: workspace_id, search_term: '   ')[:params]

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['skillsets'].map { |s| s['id'] }).to include(s.id)
        expect(json['meta']['total']).to eq(1)
        expect(json['meta']['deleted']).to eq(0)
        expect(json['meta']['archived']).to eq(0)
      end
    end

    context 'ordering' do
      it 'returns list ordered by position when search term is not present' do
        s1 = FactoryBot.create(:skillset, account_id: @account.id, workspace_id: workspace_id,
                                           name: "Position 2 #{SecureRandom.hex(4)}")
        s2 = FactoryBot.create(:skillset, account_id: @account.id, workspace_id: workspace_id,
                                           name: "Position 0 #{SecureRandom.hex(4)}")
        s3 = FactoryBot.create(:skillset, account_id: @account.id, workspace_id: workspace_id,
                                           name: "Position 1 #{SecureRandom.hex(4)}")

        # before_create :add_position overwrites position; set explicit order after insert
        s1.update_column(:position, 2)
        s2.update_column(:position, 0)
        s3.update_column(:position, 1)

        get :index, params: controller_params(workspace_id: workspace_id)[:params]

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        ids = json['skillsets'].map { |s| s['id'] }
        expect(ids).to eq([s2.id, s3.id, s1.id])
        expect(json['meta']['total']).to eq(3)
        expect(json['meta']['deleted']).to eq(0)
        expect(json['meta']['archived']).to eq(0)
      end
    end

    context 'when filter params are invalid' do
      it 'returns bad request when per_page is negative value' do
        get :index, params: controller_params(workspace_id: workspace_id, per_page: -1)[:params]

        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)).to have_key('errors')
      end
    end

    context 'when feature is disabled' do
      before do
        allow(controller).to receive(:requires_temp_feature).and_call_original
        allow_any_instance_of(Account).to receive(:account_additional_settings_from_cache).and_return(
          double(flags: { 'freddy_skillsets' => false })
        )
      end

      it 'returns 403' do
        get :index, params: controller_params(workspace_id: workspace_id)[:params]

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe '#presets' do
    it 'calls Presets.presets_for with current workspace' do
      expect(SkillCore::Skillsets::Presets).to receive(:presets_for).with(workspace).and_call_original

      get :presets, params: controller_params(workspace_id: workspace_id)[:params]

      expect(response).to have_http_status(:ok)
    end

    it 'returns presets with expected structure' do
      get :presets, params: controller_params(workspace_id: workspace_id)[:params]

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json).to have_key('presets')
      expect(json['presets']).to be_an(Array)
      expect(json['presets'].first).to include('id', 'name', 'description', 'keywords')
    end

    context 'when feature is disabled' do
      before do
        allow(controller).to receive(:requires_temp_feature).and_call_original
        allow_any_instance_of(Account).to receive(:account_additional_settings_from_cache).and_return(
          double(flags: { 'freddy_skillsets' => false })
        )
      end

      it 'returns 403' do
        get :presets, params: controller_params(workspace_id: workspace_id)[:params]

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe '#changes' do
    it 'returns only latest drafts with id, name, and state_changes', testID: %w[61811847] do
      FactoryBot.create(
        :skillset,
        account_id: @account.id,
        workspace_id: workspace_id,
        name: "Published only #{SecureRandom.hex(4)}"
      )
      FactoryBot.create(
        :skillset,
        :draft,
        account_id: @account.id,
        workspace_id: workspace_id,
        parent_id: nil,
        name: "Standalone draft #{SecureRandom.hex(4)}",
        is_latest_version: true
      )

      get :changes, params: controller_params(workspace_id: workspace_id)[:params]

      expect(response).to have_http_status(:ok)
      standalone = JSON.parse(response.body)['skillsets'].first
      expect(standalone.keys).to contain_exactly('id', 'name', 'parent_id', 'state', 'state_changes')
      expect(standalone['state_changes']).to eq([SkillCore::Skillsets::Constants::STATE_CHANGES[:new]])
    end

    it 'includes deleted latest drafts with deleted in state_changes', testID: %w[61811858 61811862] do
      parent = FactoryBot.create(
        :skillset,
        account_id: @account.id,
        workspace_id: workspace_id,
        name: "Parent #{SecureRandom.hex(4)}"
      )
      FactoryBot.create(
        :skillset,
        :draft,
        :deleted,
        account_id: @account.id,
        workspace_id: workspace_id,
        parent_id: parent.id,
        name: parent.name,
        description: parent.description,
        is_latest_version: true
      )

      get :changes, params: controller_params(workspace_id: workspace_id)[:params]

      expect(response).to have_http_status(:ok)
      deleted = JSON.parse(response.body)['skillsets'].first
      expect(deleted['state_changes']).to eq([SkillCore::Skillsets::Constants::STATE_CHANGES[:deleted]])
    end
  end

  describe '#show' do
    let(:skillset) do
      FactoryBot.create(
        :skillset,
        account_id: @account.id,
        workspace_id: workspace_id,
        name: "Show #{SecureRandom.hex(4)}",
        description: 'Show body'
      )
    end

    it 'returns the skillset under skillset root', testID: %w[61807038] do
      get :show, params: controller_params(workspace_id: workspace_id, id: skillset.id)[:params]

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json).to have_key('skillset')
      expect(json['skillset']['id']).to eq(skillset.id)
      expect(json['skillset']['name']).to eq(skillset.display_name)
      expect(json['skillset']['description']).to eq(skillset.description)
    end

    it 'returns 404 when id does not exist' do
      get :show, params: controller_params(workspace_id: workspace_id, id: 0)[:params]

      expect(response).to have_http_status(:not_found)
    end

    context 'when feature is disabled' do
      before do
        allow(controller).to receive(:requires_temp_feature).and_call_original
        allow_any_instance_of(Account).to receive(:account_additional_settings_from_cache).and_return(
          double(flags: { 'freddy_skillsets' => false })
        )
      end

      it 'returns 403' do
        get :show, params: controller_params(workspace_id: workspace_id, id: skillset.id)[:params]

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe '#create' do
    let(:valid_skillset_params) do
      {
        name: "Test Skillset #{Faker::Lorem.word}",
        description: Faker::Lorem.sentence
      }
    end

    context 'with valid params' do
      it 'creates a skillset and returns success', testID: %w[61806760 61806761 61806777 61806782 61806799] do
        post :create, params: construct_params(
          { workspace_id: workspace_id },
          valid_skillset_params
        )[:params], as: :json

        expect(response).to have_http_status(:created)
        json = JSON.parse(response.body)
        expect(json).to include('id', 'name', 'description', 'workspace_id', 'state', 'status')
        expect(json['name']).to eq(valid_skillset_params[:name])
      end
    end

    context 'when another skillset already has the same name' do
      let(:taken_name) { "Taken Skillset #{SecureRandom.hex(4)}" }

      before do
        FactoryBot.create(
          :skillset,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: taken_name
        )
      end

      it 'returns validation error', testID: %w[61806795 61807017] do
        post :create, params: construct_params(
          { workspace_id: workspace_id },
          { name: taken_name, description: Faker::Lorem.sentence }
        )[:params], as: :json

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json).to have_key('errors')
      end
    end

    context 'when keywords conflict with an existing skillset in the workspace' do
      let(:shared_keyword) { "integration-kw-#{SecureRandom.hex(4)}" }
      let!(:existing_skillset) do
        FactoryBot.create(
          :skillset,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: "Existing conflict peer #{SecureRandom.hex(4)}",
          meta: { keywords: [shared_keyword], sample_ticket_ids: [] }
        )
      end
      let(:conflicting_create_params) do
        {
          name: "New with conflict #{SecureRandom.hex(4)}",
          description: Faker::Lorem.sentence,
          keywords: [shared_keyword]
        }
      end

      it 'returns validation with conflict payload when override is not true', testID: %w[61808645 61808639 61808640 61808647] do
        post :create, params: construct_params(
          { workspace_id: workspace_id },
          conflicting_create_params
        )[:params], as: :json

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json).to have_key('errors')
        conflict_error = json['errors'].find { |e| e['code'].to_s == 'conflicting_keywords_and_sample_data' }
        expect(conflict_error).to be_present
        expect(conflict_error['conflicts']).to be_present
        expect(conflict_error['conflicts']['keywords']).to include(
          hash_including('keyword' => shared_keyword, 'skillset_name' => existing_skillset.display_name)
        )
      end

      it 'creates the skillset when override is true and creates a draft on the conflicting peer with stripped meta', testID: %w[61808661 61808662 61808668 61808669 61808679] do
        expect do
          post :create, params: construct_params(
            { workspace_id: workspace_id, override: true },
            conflicting_create_params
          )[:params], as: :json
        end.to change {
          SkillCore::Skillset.where(account_id: @account.id, workspace_id: workspace_id, name: conflicting_create_params[:name]).count
        }.by(1).and change {
          SkillCore::Skillset.where(account_id: @account.id, workspace_id: workspace_id, parent_id: existing_skillset.id).count
        }.by(1)

        expect(response).to have_http_status(:created)
        json = JSON.parse(response.body)
        expect(json['name']).to eq(conflicting_create_params[:name])
        expect(json['keywords']).to include(shared_keyword)

        existing_skillset.reload
        expect(existing_skillset.is_latest_version).to be(false)

        peer_draft = SkillCore::Skillset.find_by!(
          account_id: @account.id,
          workspace_id: workspace_id,
          parent_id: existing_skillset.id,
          status: SkillCore::Skillsets::Constants::STATUS[:draft]
        )
        expect(peer_draft.is_latest_version).to be(true)
        expect(peer_draft.meta[:keywords]).to eq([])
      end
    end

    context 'when feature is disabled' do
      before do
        allow(controller).to receive(:requires_temp_feature).and_call_original
        allow_any_instance_of(Account).to receive(:account_additional_settings_from_cache).and_return(
          double(flags: { 'freddy_skillsets' => false })
        )
      end

      it 'returns 403' do
        post :create, params: construct_params(
          { workspace_id: workspace_id },
          valid_skillset_params
        )[:params], as: :json

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe '#update' do
    let(:new_name) { "Updated skillset #{SecureRandom.hex(4)}" }

    context 'when target is published' do
      let(:skillset) do
        FactoryBot.create(
          :skillset,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: "Published #{SecureRandom.hex(4)}",
          description: 'Original description',
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          is_latest_version: true
        )
      end

      it 'creates a draft child with the updated attributes and marks the published row as not latest', testID: %w[61806996 61811218] do
        patch :update, params: construct_params(
          { workspace_id: workspace_id, id: skillset.id },
          { name: new_name, description: skillset.description, version: skillset.lock_version }
        )[:params], as: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['name']).to eq(new_name)
        expect(json['status']).to eq(SkillCore::Skillsets::Constants::STATUS[:draft])
        expect(json['parent_id']).to eq(skillset.id)

        skillset.reload
        expect(skillset.is_latest_version).to be(false)
      end
    end

    context 'when target is a standalone draft' do
      let(:skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: @account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Draft #{SecureRandom.hex(4)}",
          description: 'Draft description',
          is_latest_version: true
        )
      end

      it 'updates the draft in place', testID: %w[61807013 61807038 61811211] do
        patch :update, params: construct_params(
          { workspace_id: workspace_id, id: skillset.id },
          { name: new_name, description: skillset.description, version: skillset.lock_version }
        )[:params], as: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['id']).to eq(skillset.id)
        expect(json['name']).to eq(new_name)

        skillset.reload
        expect(skillset.name).to eq(new_name)
      end
    end

    context 'when target is archived' do
      let(:skillset) do
        FactoryBot.create(
          :skillset,
          :archived,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: "Archived #{SecureRandom.hex(4)}",
          description: 'Archived description',
          is_latest_version: true
        )
      end

      it 'returns validation error', testID: %w[61811219 61807189] do
        patch :update, params: construct_params(
          { workspace_id: workspace_id, id: skillset.id },
          { name: new_name, description: skillset.description, version: skillset.lock_version }
        )[:params], as: :json

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json).to have_key('errors')
      end
    end

    it 'returns 404 when id does not exist' do
      patch :update, params: construct_params(
        { workspace_id: workspace_id, id: 0 },
        { name: new_name, description: 'Desc' }
      )[:params], as: :json

      expect(response).to have_http_status(:not_found)
    end

    context 'when feature is disabled' do
      let(:skillset) do
        FactoryBot.create(:skillset, account_id: @account.id, workspace_id: workspace_id,
                                     name: "Published #{SecureRandom.hex(4)}", description: 'Desc')
      end

      before do
        allow(controller).to receive(:requires_temp_feature).and_call_original
        allow_any_instance_of(Account).to receive(:account_additional_settings_from_cache).and_return(
          double(flags: { 'freddy_skillsets' => false })
        )
      end

      it 'returns 403' do
        patch :update, params: construct_params(
          { workspace_id: workspace_id, id: skillset.id },
          { name: new_name, description: skillset.description, version: skillset.lock_version }
        )[:params], as: :json

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe '#archive' do
    it 'archives an active skillset', testID: %w[61811215 61811213 61807270 61807273 61807277] do
      skillset = FactoryBot.create(
        :skillset,
        :draft,
        account_id: @account.id,
        workspace_id: workspace_id,
        parent_id: nil,
        name: "Draft #{SecureRandom.hex(4)}",
        description: 'Body',
        is_latest_version: true
      )

      patch :archive, params: construct_params(
        { workspace_id: workspace_id, id: skillset.id },
        { version: skillset.lock_version }
      )[:params], as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['state']).to eq(SkillCore::Skillsets::Constants::STATE[:archived])
      skillset.reload
      expect(skillset).to be_archived
    end

    it 'returns bad request when skillset is not active' do
      skillset = FactoryBot.create(
        :skillset,
        :draft,
        :archived,
        account_id: @account.id,
        workspace_id: workspace_id,
        name: "Archived #{SecureRandom.hex(4)}",
        description: 'Body',
        is_latest_version: true
      )

      patch :archive, params: construct_params(
        { workspace_id: workspace_id, id: skillset.id },
        { version: skillset.lock_version }
      )[:params], as: :json

      expect(response).to have_http_status(:bad_request)
    end

    it 'returns 404 when id does not exist' do
      patch :archive, params: controller_params(workspace_id: workspace_id, id: 0)[:params], as: :json

      expect(response).to have_http_status(:not_found)
    end
  end

  describe '#restore' do
    it 'restores an archived skillset', testID: %w[61811217 61811225] do
      skillset = FactoryBot.create(
        :skillset,
        :draft,
        :archived,
        account_id: @account.id,
        workspace_id: workspace_id,
        name: "Archived #{SecureRandom.hex(4)}",
        description: 'Body',
        is_latest_version: true
      )

      patch :restore, params: construct_params(
        { workspace_id: workspace_id, id: skillset.id },
        { version: skillset.lock_version }
      )[:params], as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['state']).to eq(SkillCore::Skillsets::Constants::STATE[:active])
      skillset.reload
      expect(skillset).to be_active
    end

    it 'returns bad request when skillset is not archived' do
      skillset = FactoryBot.create(
        :skillset,
        account_id: @account.id,
        workspace_id: workspace_id,
        name: "Active #{SecureRandom.hex(4)}",
        description: 'Body',
        is_latest_version: true
      )

      patch :restore, params: construct_params(
        { workspace_id: workspace_id, id: skillset.id },
        { version: skillset.lock_version }
      )[:params], as: :json

      expect(response).to have_http_status(:bad_request)
    end

    it 'returns 404 when id does not exist' do
      patch :restore, params: controller_params(workspace_id: workspace_id, id: 0)[:params], as: :json

      expect(response).to have_http_status(:not_found)
    end
  end

  describe '#destroy' do
    it 'hard-deletes a standalone draft', testID: %w[61807003 61811215] do
      skillset = FactoryBot.create(
        :skillset,
        :draft,
        account_id: @account.id,
        workspace_id: workspace_id,
        parent_id: nil,
        name: "Draft #{SecureRandom.hex(4)}",
        description: 'To remove'
      )

      expect do
        delete :destroy, params: controller_params(workspace_id: workspace_id, id: skillset.id)[:params]
      end.to change { SkillCore::Skillset.exists?(skillset.id) }.from(true).to(false)

      expect(response).to have_http_status(:no_content)
    end

    it 'soft-deletes a published archived skillset by creating a deleted draft and demoting the published row', testID: %w[61807003 61811212 61811219 61807198 61807199] do
      skillset = FactoryBot.create(
        :skillset,
        :archived,
        account_id: @account.id,
        workspace_id: workspace_id,
        name: "Published #{SecureRandom.hex(4)}",
        description: 'To delete',
        status: SkillCore::Skillsets::Constants::STATUS[:published],
        is_latest_version: true
      )

      delete :destroy, params: controller_params(workspace_id: workspace_id, id: skillset.id)[:params]

      expect(response).to have_http_status(:no_content)
      skillset.reload
      expect(skillset.is_latest_version).to be(false)
      deleted_draft = SkillCore::Skillset.find_by(parent_id: skillset.id, is_latest_version: true)
      expect(deleted_draft).to be_present
      expect(deleted_draft.deleted?).to be(true)
    end

    it 'deletes an archived published skillset with max sample_ticket_ids in meta (no count-based block on destroy)', testID: %w[61807179] do
      sample_ids = (1..SkillCore::Skillsets::Constants::SAMPLE_TICKETS_MAX_COUNT).map { |i| 10_000 + i }
      skillset = FactoryBot.create(
        :skillset,
        :archived,
        account_id: @account.id,
        workspace_id: workspace_id,
        name: "Published #{SecureRandom.hex(4)}",
        description: 'To delete',
        status: SkillCore::Skillsets::Constants::STATUS[:published],
        is_latest_version: true,
        meta: { sample_ticket_ids: sample_ids, keywords: [] }
      )

      delete :destroy, params: controller_params(workspace_id: workspace_id, id: skillset.id)[:params]

      expect(response).to have_http_status(:no_content)
      skillset.reload
      expect(skillset.is_latest_version).to be(false)
      deleted_draft = SkillCore::Skillset.find_by(parent_id: skillset.id, is_latest_version: true)
      expect(deleted_draft).to be_present
      expect(deleted_draft.deleted?).to be(true)
    end

    it 'returns bad request when published skillset is not archived', testID: %w[61807160 61807177] do
      skillset = FactoryBot.create(
        :skillset,
        account_id: @account.id,
        workspace_id: workspace_id,
        name: "Published #{SecureRandom.hex(4)}",
        description: 'Active',
        status: SkillCore::Skillsets::Constants::STATUS[:published],
        is_latest_version: true
      )

      delete :destroy, params: controller_params(workspace_id: workspace_id, id: skillset.id)[:params]

      expect(response).to have_http_status(:bad_request)
    end

    it 'returns 404 when id does not exist' do
      delete :destroy, params: controller_params(workspace_id: workspace_id, id: 0)[:params]

      expect(response).to have_http_status(:not_found)
    end

    it 'returns not found when destroy targets a skillset in deleted state (no longer in non_deleted scope)', testID: %w[61807191] do
      already_deleted = FactoryBot.create(
        :skillset,
        :deleted,
        account_id: @account.id,
        workspace_id: workspace_id,
        name: "Deleted only #{SecureRandom.hex(4)}",
        description: 'Gone',
        status: SkillCore::Skillsets::Constants::STATUS[:published],
        is_latest_version: true
      )

      delete :destroy, params: controller_params(workspace_id: workspace_id, id: already_deleted.id)[:params]

      expect(response).to have_http_status(:not_found)
    end

    context 'when feature is disabled' do
      let(:skillset) do
        FactoryBot.create(:skillset, :draft, account_id: @account.id, workspace_id: workspace_id,
                                            parent_id: nil, name: "Draft #{SecureRandom.hex(4)}", description: 'Desc')
      end

      before do
        allow(controller).to receive(:requires_temp_feature).and_call_original
        allow_any_instance_of(Account).to receive(:account_additional_settings_from_cache).and_return(
          double(flags: { 'freddy_skillsets' => false })
        )
      end

      it 'returns 403' do
        delete :destroy, params: controller_params(workspace_id: workspace_id, id: skillset.id)[:params]

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe '#discard' do
    it 'returns ok and removes draft skillsets when discard succeeds' do
      allow(SkillCore::Skillsets::OperationTracker).to receive(:mutation_in_progress?).with(workspace).and_return(false)
      allow(::BaseRedis).to receive(:with_lock).and_yield

      draft = FactoryBot.create(
        :skillset,
        :draft,
        account_id: @account.id,
        workspace_id: workspace_id,
        parent_id: nil,
        name: "Discard draft #{SecureRandom.hex(4)}",
        default: false
      )

      expect do
        post :discard, params: controller_params(workspace_id: workspace_id)[:params], as: :json
      end.to change { SkillCore::Skillset.exists?(draft.id) }.from(true).to(false)

      expect(response).to have_http_status(:ok)
    end

    context 'when a publish or discard operation is already in progress' do
      it 'returns bad request' do
        allow(SkillCore::Skillsets::OperationTracker).to receive(:mutation_in_progress?).with(workspace).and_return(true)

        post :discard, params: controller_params(workspace_id: workspace_id)[:params], as: :json

        expect(response).to have_http_status(:bad_request)
        response_body = JSON.parse(response.body)
        expect(response_body['code']).to eql('discard_or_publish_in_progress')
      end
    end
  end

  describe '#publish' do
    it 'returns ok when the publish service succeeds', testID: %w[61807340 61807341 61807342 61811866] do
      publish_service = double('publish_service', call: true)
      expect(SkillCore::Skillsets::PublishService).to receive(:new).with(options: { workspace: workspace }).and_return(publish_service)

      post :publish, params: controller_params(workspace_id: workspace_id)[:params], as: :json

      expect(response).to have_http_status(:ok)
    end

    context 'when publish migration is in progress' do
      it 'returns bad request with publish_migration_in_progress from PublishDelegator', testID: %w[61807294 61808757] do
        allow(SkillCore::Skillsets::OperationTracker).to receive(:publish_in_progress?).with(workspace).and_return(true)

        post :publish, params: controller_params(workspace_id: workspace_id)[:params], as: :json

        expect(response).to have_http_status(:bad_request)
        response_body = JSON.parse(response.body)
        expect(response_body['errors'][0]['code']).to eql('publish_migration_in_progress')
      end
    end
  end
end
