# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'Entities private API (CRUD, gating, validation)', type: :request do
  include Integration::Entity::EntityApiHelpers
  include EntityHelpers
  include RolesHelper
  include UsersHelper
  include WorkspaceHelper

  let!(:primary_ws) { Workspace.primary_workspace }
  let(:primary_entity) { Entity::Entity.primary_entity }
  before do
    allow(Account).to receive(:current).and_return(@account)
  end

  def reset_single_entity_mode!(flag)
    addl = @account.account_additional_settings.additional_settings || {}
    @account.account_additional_settings.update!(additional_settings: addl.merge(single_entity_mode: flag))
    @account.clear_account_additional_settings_from_cache
  end

  describe 'when multi_entity_ui is disabled' do
    let(:multi_entity_disabled_create_entity_name) { "#{Faker::Lorem.word.parameterize}_#{Faker::Internet.uuid.delete('-').first(8)}" }
    let(:multi_entity_disabled_update_entity_name) { "#{Faker::Adjective.positive.parameterize}_#{Faker::Internet.uuid.delete('-').first(8)}" }

    before do
      @account.enable_multi_entity_ui!
      @account.clear_multi_entity_ui!
    end

    it 'rejects private entity index', testID: 'TC-61821884' do
      get_entities(user: @agent)
      expect(response).to have_http_status(:forbidden)
    end

    it 'rejects private entity create', testID: 'TC-61821884' do
      post_entity({ name: multi_entity_disabled_create_entity_name, status: 'draft' }, user: @agent)
      expect(response).to have_http_status(:forbidden)
    end

    it 'rejects private entity update via PUT', testID: 'TC-61821884' do
      put "#{Integration::Entity::EntityApiHelpers::ENTITIES_BASE_PATH}/#{primary_entity.display_id}",
          params: { entity: { name: multi_entity_disabled_update_entity_name } },
          headers: entity_headers(@agent),
          as: :json
      expect(response).to have_http_status(:forbidden)
    end

    it 'rejects private entity update via PATCH', testID: 'TC-61821884' do
      patch_entity(
        primary_entity.display_id,
        { name: multi_entity_disabled_update_entity_name },
        user: @agent
      )
      expect(response).to have_http_status(:forbidden)
    end

    context 'with a non-primary entity' do
      let(:multi_entity_disabled_existing_entity_name) { "#{Faker::Construction.material.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(10)}" }

      let!(:existing_entity) do
        create_test_entity(name: multi_entity_disabled_existing_entity_name, status: :draft)
      end

      it 'rejects private entity show', testID: 'TC-61821884' do
        get_entity(existing_entity.display_id, user: @agent)
        expect(response).to have_http_status(:forbidden)
      end

      it 'rejects private entity delete', testID: 'TC-61821884' do
        delete_entity(existing_entity.display_id, user: @agent)
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe 'when entity data exists then flag is cleared' do
    let(:flag_off_seed_entity_name) { "#{Faker::Construction.material.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(10)}" }

    before do
      @account.enable_multi_entity_ui!
      create_test_entity(name: flag_off_seed_entity_name, status: :draft)
      @account.clear_multi_entity_ui!
    end

    after { @account.enable_multi_entity_ui! }

    it 'blocks list API consistently', testID: 'TC-61821886' do
      get_entities(user: @agent)
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'with multi_entity_ui enabled' do
    before { @account.enable_multi_entity_ui! }

    let(:unauthenticated_payload_entity_name) { Faker::Alphanumeric.alpha(number: 1).downcase }
    let(:insufficient_privilege_entity_name) { "#{Faker::Lorem.word.parameterize}_#{Faker::Internet.uuid.delete('-').first(8)}" }
    let(:view_only_create_entity_name) { "#{Faker::Verb.base.parameterize}_#{Faker::Internet.uuid.delete('-').first(8)}" }
    let(:view_only_patch_entity_name) { "#{Faker::Adjective.positive.parameterize}_#{Faker::Internet.uuid.delete('-').first(8)}" }

    describe 'authentication' do
      it 'rejects unauthenticated list', testID: 'TC-61821888' do
        get Integration::Entity::EntityApiHelpers::ENTITIES_BASE_PATH, headers: headers.slice('Accept', 'Content-Type')
        expect(response).to have_http_status(:forbidden)
      end

      it 'rejects unauthenticated create', testID: 'TC-61821888' do
        post Integration::Entity::EntityApiHelpers::ENTITIES_BASE_PATH,
             params: { entity: { name: unauthenticated_payload_entity_name, status: 'draft' } },
             headers: headers.slice('Accept', 'Content-Type'),
             as: :json
        expect(response).to have_http_status(:forbidden)
      end
    end

    describe 'authorization' do
      context 'when the user lacks view_entities' do
        let!(:role_without_entity_access) do
          create_role(privilege_list: %w[view_workspace])
        end
        let!(:ws_info) do
          {
            workspace_info: [
              { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role_without_entity_access.id, role_type: Role::ROLE_TYPES[:admin]  }] }
            ]
          }
        end
        let!(:restricted_agent) { add_test_agent(@account, ws_info) }

        it 'returns 403 for index', testID: 'TC-61821974' do
          get_entities(user: restricted_agent)
          expect(response).to have_http_status(:forbidden)
        end

        it 'returns 403 for show', testID: 'TC-61821975' do
          get_entity(primary_entity.display_id, user: restricted_agent)
          expect(response).to have_http_status(:forbidden)
        end

        it 'returns 403 for create when the user lacks entity privileges', testID: 'TC-61821960' do
          post_entity({ name: insufficient_privilege_entity_name, status: 'draft' }, user: restricted_agent)
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when the user has view_entities but not manage_entities' do
        let(:view_only_role) do
          create_role(name: "role_view_entities_#{Time.now.to_i}", privilege_list: %w[view_entities])
        end
        let(:global_ws) { @account.global_workspace_from_cache }
        let!(:view_only_agent) do
          add_agent(@account, workspace_info: [{ workspace_id: global_ws.display_id, roles: [{ role_id: view_only_role.id }] }])
        end

        it 'allows list for view-only entity privilege', testID: 'TC-61821957' do
          get_entities(user: view_only_agent)
          expect(response).to have_http_status(:ok)
        end

        it 'allows show for view-only entity privilege', testID: 'TC-61821957' do
          get_entity(primary_entity.display_id, user: view_only_agent)
          expect(response).to have_http_status(:ok)
        end

        it 'returns 403 for create when the user has view_entities only', testID: 'TC-61821909' do
          post_entity({ name: view_only_create_entity_name, status: 'draft' }, user: view_only_agent)
          expect(response).to have_http_status(:forbidden)
        end

        it 'returns 403 for patch when the user has view_entities only', testID: 'TC-61821909' do
          patch_entity(
            primary_entity.display_id,
            { name: view_only_patch_entity_name },
            user: view_only_agent
          )
          expect(response).to have_http_status(:forbidden)
        end

        it 'returns 403 for delete when the user has view_entities only', testID: 'TC-61821909' do
          delete_entity(primary_entity.display_id, user: view_only_agent)
          expect(response).to have_http_status(:forbidden)
        end
      end
    end

    describe 'READ' do
      describe 'GET /api/_/entities' do
        let(:unknown_entity_status_filter) { "#{Faker::Lorem.word.parameterize}_#{Faker::Internet.uuid.delete('-').first(6)}" }

        it 'allows Account Admin to list entities', testID: 'TC-61821959' do
          get_entities(user: @agent)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['entities'].map { |entity| entity['id'] }).to include(primary_entity.display_id)
        end

        it 'returns 200 with entities array', testID: 'TC-61821889' do
          get_entities(user: @agent)
          expect(response).to have_http_status(:ok)
          expect(parsed_response).to include('entities')
          expect(parsed_response['entities'].map { |entity| entity['id'] }).to include(primary_entity.display_id)
        end

        context 'when an additional entity exists' do
          let(:newly_listed_entity_name) { "#{Faker::Company.name.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(8)}" }
          let!(:newly_listed_entity) { create_test_entity(name: newly_listed_entity_name, status: :draft) }

          it 'lists the newly created entity' do
            get_entities(user: @agent)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['entities'].map { |entity| entity['id'] }).to include(newly_listed_entity.display_id)
          end
        end

        it 'excludes global entity from index', testID: 'TC-61821895' do
          get_entities(user: @agent)
          expect(parsed_response['entities'].map { |entity| entity['id'] }).not_to include(
            Entity::Constants::GLOBAL_ENTITY_DISPLAY_ID
          )
        end

        context 'when filtering by status' do
          let(:draft_entity_name) { "#{Faker::Team.name.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(8)}" }
          let!(:draft_entity) { create_test_entity(name: draft_entity_name, status: :draft) }

          it 'includes draft entities when filtering by draft status', testID: 'TC-61821890' do
            get_entities(params: { status: 'draft' }, user: @agent)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['entities'].map { |entity| entity['id'] }).to include(draft_entity.display_id)
          end

          context 'when the draft entity is activated' do
            before { draft_entity.update!(status: :active) }

            it 'includes the entity when filtering by active status', testID: 'TC-61821890' do
              get_entities(params: { status: 'active' }, user: @agent)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['entities'].map { |entity| entity['id'] }).to include(draft_entity.display_id)
            end
          end
        end

        it 'renders error for an unknown status filter value', testID: 'TC-61821893' do
          get_entities(params: { status: unknown_entity_status_filter }, user: @agent)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'status', 'message' => 'not_included_in_list')
        end
      end

      describe 'GET /api/_/entities/:id' do
        it 'returns 200 for a visible entity', testID: 'TC-61821891' do
          get_entity(primary_entity.display_id, user: @agent)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['entity']).to include('id', 'name', 'status')
        end

        it 'returns 404 for unknown id', testID: 'TC-61821892' do
          get_entity(Faker::Number.number(digits: 10), user: @agent)
          expect(response).to have_http_status(:not_found)
        end

        it 'returns 404 for global entity id', testID: 'TC-61821894' do
          get_entity(Entity::Constants::GLOBAL_ENTITY_DISPLAY_ID, user: @agent)
          expect(response).to have_http_status(:not_found)
        end

        it 'uses display_id as external id in JSON (no raw internal PK leak)', testID: 'TC-61821911' do
          get_entity(primary_entity.display_id, user: @agent)
          expect(parsed_response['entity']['id']).to eq(primary_entity.display_id)
        end

        context 'when an entity exists without optional locale fields' do
          let(:fixture_entity_name) { "#{Faker::Address.city.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(10)}" }
          let!(:entity_without_locale) { create_test_entity(name: fixture_entity_name) }

          it 'returns 200 on show for that entity', testID: 'TC-61821924' do
            get_entity(entity_without_locale.display_id, user: @agent)
            expect(response).to have_http_status(:ok)
          end
        end
      end
    end

    describe 'CREATE' do
      describe 'POST without optional locale fields' do
        let(:fixture_entity_name) { "#{Faker::Address.city.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(10)}" }
        let!(:entity_params) { { name: fixture_entity_name, status: 'draft', workspace_ids: [] } }

        it 'creates entity without language/timezone in the create response', testID: 'TC-61821924' do
          post_entity(entity_params, user: @agent)
          expect(response).to have_http_status(:created)
          expect(parsed_response['entity']['language']).to be_nil
        end
      end

      describe 'POST /api/_/entities' do
        let(:malformed_json_root_entity_name) { Faker::Alphanumeric.alpha(number: 1).downcase }
        let(:overlong_description_entity_name) { "#{Faker::Restaurant.name.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(8)}" }
        let(:overlong_description_body) { Faker::Lorem.characters(number: 2001) }
        let(:invalid_email_domain_entry) { "#{Faker::Lorem.characters(number: 4)}%%%invalid%%%#{Faker::Alphanumeric.alphanumeric(number: 8)}" }
        let(:invalid_create_status_value) do
          (Entity::Entity.statuses.keys.map(&:to_s) - Entity::Constants::API_ALLOWED_ENTITY_STATUSES).first ||
            Entity::Entity.statuses.keys.map(&:to_s).last
        end
        let(:invalid_workspace_ids) { [Faker::Number.number(digits: 10)] }

        context 'with minimal valid payload' do
          let(:entity_name) { "#{Faker::Commerce.vendor.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(8)}" }

          it 'creates with minimal valid body and returns 201', testID: 'TC-61821896' do
            post_entity({ name: entity_name, status: 'draft', workspace_ids: [] }, user: @agent)
            expect(response).to have_http_status(:created)
            expect(parsed_response['entity']['name']).to eq(entity_name)
          end
        end

        context 'with duplicate entity name' do
          let(:entity_name) { "#{Faker::Company.catch_phrase.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(8)}" }

          let!(:existing_entity_with_name) { create_test_entity(name: entity_name) }

          it 'rejects duplicate name', testID: 'TC-61821897' do
            post_entity({ name: entity_name, status: 'draft', workspace_ids: [] }, user: @agent)
            expect(response).to have_http_status(:conflict)
            expect(parsed_response['errors']).to include('code' => 'duplicate_value', 'field' => 'name', 'message' => 'It should be a unique value')
          end
        end

        it 'rejects empty name', testID: 'TC-61821900' do
          post_entity({ name: '', status: 'draft' }, user: @agent)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'name', 'message' => 'It should not be blank as this is a mandatory field')
        end

        it 'rejects whitespace-only name', testID: 'TC-61821901' do
          post_entity({ name: "   \t  ", status: 'draft' }, user: @agent)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'name', 'message' => 'It should not be blank as this is a mandatory field')
        end

        context 'with surrounding whitespace in name' do
          let(:trimmed_name) { "#{Faker::Coffee.blend_name.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(8)}" }

          it 'trims surrounding whitespace from name', testID: 'TC-61821902' do
            post_entity({ name: "  #{trimmed_name}  ", status: 'draft', workspace_ids: [] }, user: @agent)
            expect(response).to have_http_status(:created)
            expect(parsed_response['entity']['name']).to eq(trimmed_name)
          end
        end

        let(:name_exceeding_max_length) { Faker::Alphanumeric.alphanumeric(number: 256) }
        let(:max_length_name) { Faker::Alphanumeric.alphanumeric(number: 255) }

        it 'rejects name longer than 255 characters', testID: 'TC-61821903' do
          post_entity({ name: name_exceeding_max_length, status: 'draft' }, user: @agent)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'name', 'message' => "Has #{name_exceeding_max_length.length} characters, it should have minimum of 1 characters and can have maximum of 255 characters")
        end

        it 'accepts name of exactly 255 characters', testID: 'TC-61821903' do
          post_entity({ name: max_length_name, status: 'draft', workspace_ids: [] }, user: @agent)
          expect(response).to have_http_status(:created)
        end

        context 'with unicode name' do
          let(:entity_name) { "#{Faker::Name.first_name}#{[0x3042].pack('U')}_#{Faker::Internet.uuid.delete('-').first(8)}" }

          it 'accepts unicode in name', testID: 'TC-61821904' do
            post_entity({ name: entity_name, status: 'draft', workspace_ids: [] }, user: @agent)
            expect(response).to have_http_status(:created)
            expect(parsed_response['entity']['name']).to eq(entity_name)
          end
        end

        it 'rejects invalid status on create', testID: 'TC-61821905' do
          post_entity(
            { name: "bad_st_#{Faker::Internet.uuid.delete('-').first(8)}", status: invalid_create_status_value },
            user: @agent
          )
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'status', 'message' => 'not_included_in_list')
        end

        context 'with max length description' do
          let(:description) { "#{Faker::Lorem.characters(number: 1990)}\n#{Faker::Lorem.characters(number: 9)}" }
          let(:entity_name) { "#{Faker::Book.title.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(8)}" }

          it 'accepts description at 2000 chars', testID: 'TC-61821906' do
            expect(description.length).to eq(2000)
            post_entity(
              { name: entity_name, status: 'draft', description: description, workspace_ids: [] },
              user: @agent
            )
            expect(response).to have_http_status(:created)
          end
        end

        it 'rejects description over 2000 chars', testID: 'TC-61821907' do
          post_entity(
            { name: overlong_description_entity_name, status: 'draft', description: overlong_description_body, workspace_ids: [] },
            user: @agent
          )
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'description', 'message' => "Has #{overlong_description_body.length} characters, it can have maximum of 2000 characters")
        end

        it 'rejects malformed JSON root', testID: 'TC-61821908' do
          post Integration::Entity::EntityApiHelpers::ENTITIES_BASE_PATH,
               params: { not_entity: { name: malformed_json_root_entity_name, status: 'draft' } },
               headers: entity_headers(@agent),
               as: :json
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include('code' => 'invalid_field', 'field' => 'not_entity', 'message' => 'Unexpected/invalid field in request')
        end

        it 'creates with empty workspace_ids', testID: 'TC-61821913' do
          post_entity({ name: "ws_empty_#{Faker::Internet.uuid.delete('-').first(8)}", status: 'draft', workspace_ids: [] }, user: @agent)
          expect(response).to have_http_status(:created)
          expect(parsed_response['entity']['workspace_ids']).to be_empty
        end

        it 'rejects unknown workspace display_id', testID: 'TC-61821915' do
          post_entity(
            { name: "bad_ws_#{Faker::Internet.uuid.delete('-').first(8)}", status: 'draft', workspace_ids: invalid_workspace_ids },
            user: @agent
          )
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'workspace_ids', 'message' => "There are no records matching the ids: '#{invalid_workspace_ids.join(', ')}'")
        end

        context 'with valid email domains' do
          let!(:domain_one) { "e1-#{Faker::Internet.uuid.delete('-').first(6)}.example.com" }
          let!(:domain_two) { "e2-#{Faker::Internet.uuid.delete('-').first(6)}.example.com" }

          it 'syncs email_domains to helpdesk_permissible_domains', testID: 'TC-61821917' do
            post_entity(
              { name: "dom_#{Faker::Internet.uuid.delete('-').first(8)}", status: 'draft', workspace_ids: [], email_domains: [domain_one, domain_two] },
              user: @agent
            )
            expect(response).to have_http_status(:created)
            created_email_domains_count = @account.helpdesk_permissible_domains.where(entity_id: parsed_response['entity']['id']).where(
              domain: [domain_one, domain_two]
            ).count
            expect(created_email_domains_count).to eq(2)
          end
        end

        context 'with duplicate domains in payload' do
          let!(:duplicate_domain) { "dupin-#{Faker::Internet.uuid.delete('-').first(6)}.example.com" }

          it 'does not duplicate domain strings in email_domains', testID: 'TC-61821918' do
            post_entity(
              {
                name: "dupdom_#{Faker::Internet.uuid.delete('-').first(8)}",
                status: 'draft',
                workspace_ids: [],
                email_domains: [duplicate_domain, duplicate_domain]
              },
              user: @agent
            )
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'email_domains', 'message' => "Duplicate email domain(s) in input: #{duplicate_domain}. Please provide unique values.")
          end
        end

        context 'when email_domains param format fails' do
          # DOMAIN_REGEX-valid shape but 256 characters (ApiConstants::MAX_LENGTH_STRING is 255 per array element).
          let(:email_domain_over_max_string_length) { "#{'a' * 244}.example.com" }

          it 'rejects email_domains when the payload is not an array' do
            post_entity(
              {
                name: "typed_em_#{Faker::Internet.uuid.delete('-').first(8)}",
                email_domains: Faker::Internet.email
              },
              user: @agent
            )
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include('code' => 'invalid_field', 'field' => 'email_domains', 'message' => 'Unexpected/invalid field in request')
          end

          it 'rejects email_domains when an entry is not a string' do
            post_entity(
              {
                name: "nonstr_em_#{Faker::Internet.uuid.delete('-').first(8)}",
                email_domains: [Faker::Number.number(digits: 10)]
              },
              user: @agent
            )
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'email_domains', 'message' => "It should be in the 'valid email domain' format", 'nested_field' => 'email_domains.[0]')
          end

          it 'rejects email_domains when a value does not match DOMAIN_REGEX' do
            post_entity(
              {
                name: "badregex_em_#{Faker::Internet.uuid.delete('-').first(8)}",
                email_domains: [Faker::Lorem.word]
              },
              user: @agent
            )
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'email_domains', 'message' => "It should be in the 'valid email domain' format", 'nested_field' => 'email_domains.[0]')
          end

          it 'rejects email_domains when a domain string exceeds the per-element maximum length' do
            post_entity(
              {
                name: "long_em_#{Faker::Internet.uuid.delete('-').first(8)}",
                email_domains: [email_domain_over_max_string_length]
              },
              user: @agent
            )
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'email_domains', 'message' => "Has #{email_domain_over_max_string_length.length} characters, it can have maximum of #{ApiConstants::MAX_LENGTH_STRING} characters", 'nested_field' => 'email_domains.[0]')
          end

          it 'throws error email_domains as null on create' do
            post_entity(
              {
                name: "null_em_#{Faker::Internet.uuid.delete('-').first(8)}",
                email_domains: nil
              },
              user: @agent
            )
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include('code' => 'invalid_field', 'field' => 'email_domains', 'message' => 'Unexpected/invalid field in request')
          end
        end

        it 'rejects invalid email domain strings', testID: 'TC-61821919' do
          post_entity(
            { name: "invdom_#{Faker::Internet.uuid.delete('-').first(8)}", status: 'draft', workspace_ids: [], email_domains: [invalid_email_domain_entry] },
            user: @agent
          )
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'email_domains', 'message' => "It should be in the 'valid email domain' format", 'nested_field' => 'email_domains.[0]')
        end

        context 'when POSTing an email_domain already used by another entity' do
          let!(:shared_domain) { "shared-#{Faker::Internet.uuid.delete('-').first(8)}.example.com" }
          let!(:existing_entity) do
            create_test_entity(
              name: "entity_a_#{Faker::Internet.uuid.delete('-').first(8)}",
              status: :draft,
              email_domains: [shared_domain]
            )
          end

          it 'returns created and does not reject solely for cross-entity domain reuse', testID: 'TC-61821920' do
            post_entity(
              { name: "entity_b_#{Faker::Internet.uuid.delete('-').first(8)}", status: 'draft', workspace_ids: [], email_domains: [shared_domain] },
              user: @agent
            )
            expect(response).to have_http_status(:created)
          end
        end

        context 'multi_timezone / multi_language gates' do
          let(:sample_timezone_for_entity_payload) { 'America/New_York' }
          let(:sample_language_for_entity_payload) { 'en' }

          after do
            enable_feature(:multi_timezone) unless @account.features_included?(:multi_timezone)
            enable_feature(:multi_language) unless @account.features_included?(:multi_language)
          end

          it 'rejects timezone when multi_timezone feature is off', testID: 'TC-61821925' do
            disable_feature(:multi_timezone)
            post_entity(
              {
                name: "tz_#{Faker::Internet.uuid.delete('-').first(8)}",
                status: 'draft',
                workspace_ids: [],
                timezone: sample_timezone_for_entity_payload
              },
              user: @agent
            )
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include('code' => 'inaccessible_field', 'field' => 'timezone', 'message' => 'The multi_timezone feature is required to support timezone attribute provided in the request')
          end

          it 'rejects language when multi_language feature is off', testID: 'TC-61821926' do
            disable_feature(:multi_language)
            post_entity(
              {
                name: "lang_#{Faker::Internet.uuid.delete('-').first(8)}",
                status: 'draft',
                workspace_ids: [],
                language: sample_language_for_entity_payload
              },
              user: @agent
            )
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include('code' => 'inaccessible_field', 'field' => 'language', 'message' => 'The multi_language feature is required to support language attribute provided in the request')
          end
        end

        context 'with multi_timezone and multi_language enabled for invalid codes' do
          let(:invalid_language_code_for_entity) { "#{Faker::Internet.uuid.delete('-').first(10)}_lang" }
          let(:invalid_timezone_string_for_entity) { "#{Faker::Lorem.word}/#{Faker::Lorem.word}/#{Faker::Internet.uuid.delete('-').first(8)}" }

          before do
            enable_feature(:multi_timezone)
            enable_feature(:multi_language)
          end

          it 'rejects invalid language when timezone and language features are enabled', testID: 'TC-61821910' do
            post_entity(
              {
                name: "invlang_#{Faker::Internet.uuid.delete('-').first(8)}",
                status: 'draft',
                workspace_ids: [],
                language: invalid_language_code_for_entity
              },
              user: @agent
            )
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'language', 'message' => "It should be one of these values: '#{ContactConstants::LANGUAGES.join(',')}'")
          end

          it 'rejects invalid timezone when timezone and language features are enabled', testID: 'TC-61821910' do
            post_entity(
              {
                name: "invtz_#{Faker::Internet.uuid.delete('-').first(8)}",
                status: 'draft',
                workspace_ids: [],
                timezone: invalid_timezone_string_for_entity
              },
              user: @agent
            )
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'timezone', 'message' => "It should be one of these values: '#{ContactConstants::TIMEZONES.join(',')}'")
          end
        end
      end
    end

    describe 'UPDATE' do
      context 'when PATCHing an email_domain already used by another entity' do
        let!(:shared_domain_patch) { "shared-p-#{Faker::Internet.uuid.delete('-').first(8)}.example.com" }
        let!(:entity_with_domain) do
          create_test_entity(
            name: "entity_a_p_#{Faker::Internet.uuid.delete('-').first(8)}",
            status: :draft,
            email_domains: [shared_domain_patch]
          )
        end
        let!(:entity_without_shared_domain) do
          create_test_entity(
            name: "entity_b_p_#{Faker::Internet.uuid.delete('-').first(8)}",
            status: :draft,
            email_domains: []
          )
        end

        it 'returns ok and does not reject solely for cross-entity domain reuse', testID: 'TC-61821923' do
          patch_entity(entity_without_shared_domain.display_id, { email_domains: [shared_domain_patch] }, user: @agent)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['entity']['email_domains']).to eq([shared_domain_patch])
        end
      end

      describe 'PATCH /api/_/entities/:id' do
        let(:invalid_patch_status_value) { "#{Faker::Verb.base.parameterize}_#{Faker::Internet.uuid.delete('-').first(6)}" }

        let(:patchable_name) { "#{Faker::Company.buzzword.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(8)}" }
        let!(:new_name) { "#{patchable_name}_renamed" }
        let!(:patchable_entity) { create_test_entity(name: patchable_name, status: :draft) }
        let!(:patchable_id) { patchable_entity.display_id }

        it 'applies partial update', testID: 'TC-61821898' do
          patch_entity(patchable_id, { name: new_name }, user: @agent)
          expect(response).to have_http_status(:ok)
          expect(patchable_entity.reload.name).to eq(new_name)
        end

        it 'throws unpermitted parameter error', testID: 'TC-61821899' do
          patch "#{Integration::Entity::EntityApiHelpers::ENTITIES_BASE_PATH}/#{patchable_id}",
                params: { entity: { name: "#{patchable_name}_x", display_id: Faker::Number.number(digits: 10) } },
                headers: entity_headers(@agent),
                as: :json
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include('code' => 'invalid_field', 'field' => 'display_id', 'message' => 'Unexpected/invalid field in request')
        end

        it 'rejects PATCH with invalid status', testID: 'TC-61821973' do
          patch_entity(patchable_id, { status: invalid_patch_status_value }, user: @agent)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'status', 'message' => 'not_included_in_list')
        end

        context 'when tampered primary payload is sent' do
          let!(:entity_record) { patchable_entity }
          let!(:was_primary) { entity_record.primary? }

          it 'throws unpermitted parameter error', testID: 'TC-61821912' do
            patch "#{Integration::Entity::EntityApiHelpers::ENTITIES_BASE_PATH}/#{patchable_id}",
                  params: { entity: { name: "#{patchable_name}_p", primary: true } },
                  headers: entity_headers(@agent),
                  as: :json
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include('code' => 'invalid_field', 'field' => 'primary', 'message' => 'Unexpected/invalid field in request')
          end
        end

        context 'when the entity is linked to the primary workspace' do
          let!(:entity_linked_to_primary_ws) do
            create_test_entity(
              name: "ws_clear_#{Faker::Internet.uuid.delete('-').first(8)}",
              status: :draft,
              workspace_ids: [primary_ws.display_id]
            )
          end
          let!(:linked_entity_id) { entity_linked_to_primary_ws.display_id }

          it 'clears workspace subscriptions with empty workspace_ids', testID: 'TC-61821916' do
            patch_entity(linked_entity_id, { workspace_ids: [] }, user: @agent)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['entity']['workspace_ids']).to be_empty
          end
        end

        context 'when the entity has email_domains' do
          let(:clearable_domain) { "clear-dom-#{Faker::Internet.uuid.delete('-').first(8)}.example.com" }
          let!(:entity_with_email_domains) do
            create_test_entity(
              name: "dom_clear_#{Faker::Internet.uuid.delete('-').first(8)}",
              status: :draft,
              email_domains: [clearable_domain]
            )
          end

          it 'clears email_domains when PATCH sends an empty email_domains array' do
            patch_entity(entity_with_email_domains.display_id, { email_domains: [] }, user: @agent)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['entity']['email_domains']).to be_empty
            expect(entity_with_email_domains.reload.helpdesk_permissible_domains).to be_empty
          end
        end

        context 'when PATCH email_domains param format fails' do
          let(:patch_email_domain_over_max_string_length) { "#{'a' * 244}.example.com" }

          it 'rejects email_domains when the payload is not an array' do
            patch_entity(patchable_id, { email_domains: Faker::Internet.email }, user: @agent)
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include('code' => 'invalid_field', 'field' => 'email_domains', 'message' => 'Unexpected/invalid field in request')
          end

          it 'rejects email_domains when a domain string exceeds the per-element maximum length' do
            patch_entity(patchable_id, { email_domains: [patch_email_domain_over_max_string_length] }, user: @agent)
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include('code' => 'invalid_value', 'field' => 'email_domains', 'message' => "Has #{patch_email_domain_over_max_string_length.length} characters, it can have maximum of #{ApiConstants::MAX_LENGTH_STRING} characters", 'nested_field' => 'email_domains.[0]')
          end
        end
      end
    end

    describe 'DELETE' do
      describe 'DELETE /api/_/entities/:id' do
        context 'for a non-primary entity' do
          let!(:deletable_entity) { create_test_entity(name: "del_#{Faker::Internet.uuid.delete('-').first(8)}", status: :draft) }
          let!(:entity_id) { deletable_entity.display_id }

          it 'soft-deletes a non-primary entity', testID: 'TC-61821977' do
            delete_entity(entity_id, user: @agent)
            expect(response).to have_http_status(:accepted)
            expect(Entity::Entity.visible.find_by(display_id: entity_id)).to be_nil
            expect(deletable_entity.reload).to be_deleted
          end
        end

        it 'rejects delete on primary entity', testID: 'TC-61821978' do
          delete_entity(primary_entity.display_id, user: @agent)
          expect(response).to have_http_status(:unprocessable_entity)
          expect(parsed_response).to include('code' => 'cannot_delete_primary_entity', 'message' => 'The primary entity cannot be deleted.')
        end
      end
    end

    describe 'account additional_settings merge' do
      let!(:additional_settings) { @account.account_additional_settings.additional_settings || {} }
      let(:preserved_key) { Faker::Alphanumeric.alphanumeric(number: 12) }
      let(:entity_name) { "#{Faker::Company.industry.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(10)}" }

      before do
        reset_single_entity_mode!(true)
        @account.account_additional_settings.update!(
          additional_settings: additional_settings.merge(single_entity_mode: true, fs_tc070_preserve: preserved_key)
        )
        @account.clear_account_additional_settings_from_cache
      end

      it 'preserves unrelated additional_settings keys when single_entity_mode flips to false', testID: 'TC-61821945' do
        post_entity({ name: entity_name, status: 'draft', workspace_ids: [] }, user: @agent)
        expect(response).to have_http_status(:created)

        @account.reload
        expect(@account.single_entity_mode?).to be_falsey
        expect(@account.account_additional_settings.additional_settings[:fs_tc070_preserve]).to eq(preserved_key)
      end
    end

    describe 'entity list cache invalidation' do
      let(:create_name) { "#{Faker::Hacker.noun.parameterize}_#{Faker::Internet.uuid.delete('-').first(10)}" }
      let(:patch_name) { "#{Faker::Hacker.verb.parameterize}_patch_#{Faker::Internet.uuid.delete('-').first(10)}" }

      it 'clears account entity memcache on create', testID: 'TC-61821947' do
        expect(@account).to receive(:clear_entities_from_cache).at_least(:once).and_call_original
        post_entity({ name: create_name, status: 'draft', workspace_ids: [] }, user: @agent)
        expect(response).to have_http_status(:created)
      end

      context 'when an entity already exists for cache update' do
        let(:cache_existing_entity_name) { "#{Faker::Creature::Animal.name.parameterize}_#{Faker::Internet.uuid.delete('-').first(10)}" }
        let!(:existing_entity) { create_test_entity(name: cache_existing_entity_name) }

        it 'clears account entity memcache on update', testID: 'TC-61821947' do
          expect(@account).to receive(:clear_entities_from_cache).at_least(:once).and_call_original
          patch_entity(existing_entity.display_id, { name: patch_name }, user: @agent)
          expect(response).to have_http_status(:ok)
        end
      end
    end

    describe 'legacy HelpdeskPermissibleDomain rows (null entity_id)' do
      let(:legacy_scoped_entity_name) { "#{Faker::Space.galaxy.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(8)}" }
      let(:legacy_scoped_email_domain) { "#{Faker::Internet.domain_word}-#{Faker::Internet.uuid.delete('-').first(8)}.#{Faker::Internet.domain_suffix}" }

      let!(:legacy_domain) { "legacy-null-entity-#{Faker::Internet.uuid.delete('-').first(8)}.example.com" }
      let!(:legacy_permissible_domain_row) do
        row = @account.helpdesk_permissible_domains.create!(
          domain: legacy_domain,
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        row.update_column(:entity_id, nil)
        @account.clear_helpdesk_permissible_domains_from_cache
        row.reload
      end

      it 'remains discoverable by domain after entity-scoped domains are created', testID: 'TC-61821922' do
        expect(legacy_permissible_domain_row.entity_id).to be_nil
        expect(@account.helpdesk_permissible_domains.find_by(domain: legacy_domain)).to be_present

        post_entity(
          {
            name: legacy_scoped_entity_name,
            status: 'draft',
            workspace_ids: [],
            email_domains: [legacy_scoped_email_domain]
          },
          user: @agent
        )
        expect(response).to have_http_status(:created)
        expect(@account.helpdesk_permissible_domains.find_by(domain: legacy_domain)).to be_present
      end
    end

    describe 'POST with multiple workspaces' do
      let!(:primary_workspace) { Workspace.primary_workspace }
      let!(:new_workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) }

      it 'creates with multiple workspace_ids', testID: 'TC-61821914' do
        post_entity(
          {
            name: "mn_#{Faker::Internet.uuid.delete('-').first(8)}",
            status: 'draft',
            workspace_ids: [primary_workspace.display_id, new_workspace.display_id]
          },
          user: @agent
        )
        expect(response).to have_http_status(:created)
        expect(parsed_response['entity']['workspace_ids']).to match_array(
          [primary_workspace.display_id, new_workspace.display_id]
        )
      end
    end

    describe 'entity logo handling' do
      describe 'PATCH semantics (explicit null vs omitted key)' do
        let(:omitted_logo_patch_entity_name) { "#{Faker::Alphanumeric.alpha(number: 8).downcase}-entity" }

        it 'clears the logo when entity_logo is explicitly nil', testID: 'TC-61821951' do
          entity = create_persisted_entity_with_logo
          expect(entity.entity_logo).to be_present

          patch_entity(entity.display_id, { entity_logo: nil }, user: @agent)
          expect(response).to have_http_status(:ok)
          expect(entity.reload.entity_logo).to be_nil
        end

        it 'does not clear the logo when entity_logo key is omitted', testID: 'TC-61821951' do
          entity = create_persisted_entity_with_logo
          logo_id = entity.entity_logo.id

          patch_entity(entity.display_id, { name: omitted_logo_patch_entity_name }, user: @agent)
          expect(response).to have_http_status(:ok)
          expect(entity.reload.entity_logo.id).to eq(logo_id)
        end
      end
    end
  end
end
