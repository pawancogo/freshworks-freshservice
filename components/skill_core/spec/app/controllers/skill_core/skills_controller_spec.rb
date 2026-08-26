# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe SkillCore::SkillsController, type: :controller, v2_controller: true do
  routes { SkillCore::Engine.routes }

  include ControllerHelper

  setup :activate_authlogic

  before do
    login_admin
    stub_private_api
  end

  let(:account) { Account.current }
  let(:skills_relation) { double('skills_relation') }
  let(:paginated_skills) { double('paginated_skills') }
  let(:pagy_object) { double('pagy', next: 2, count: 100) }
  let(:skill_one) { double('skill', id: 1, intent: 'intent_1', entities: 'entity_1', name: 'skill_one_name') }
  let(:skill_two) { double('skill', id: 2, intent: 'intent_2', entities: 'entity_2', name: 'skill_two_name') }
  let(:skills) { [skill_one, skill_two] }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:skills).and_return(skills_relation)
  end

  describe '#index' do
    let(:index_params) do
      {
        search: 'abc',
        page: 1,
        per_page: 30
      }
    end

    context 'when search parameter is provided' do
      before do
        allow(skills_relation).to receive(:search).with('abc').and_return(skills_relation)
        allow(controller).to receive(:pagy_countless).with(skills_relation, items: 30, page: 1).and_return([pagy_object, paginated_skills])
        allow(controller).to receive(:render_response).with(records: paginated_skills)
      end

      it 'searches skills with sanitized search term' do
        get :index, params: controller_params(index_params)[:params]

        expect(skills_relation).to have_received(:search).with('abc')
        expect(controller).to have_received(:pagy_countless).with(skills_relation, items: 30, page: 1)
        expect(controller).to have_received(:render_response).with(records: paginated_skills)
      end

      it 'sanitizes search parameters by converting to lowercase and stripping whitespace' do
        allow(skills_relation).to receive(:search).with('abc').and_return(skills_relation)
        allow(controller).to receive(:pagy_countless).and_return([pagy_object, paginated_skills])
        allow(controller).to receive(:render_response)

        get :index, params: controller_params({ search: '  ABC  ' })[:params]

        expect(skills_relation).to have_received(:search).with('abc')
      end
    end

    context 'when search parameter is not provided' do
      before do
        allow(skills_relation).to receive(:search).with(nil).and_return(skills_relation)
        allow(controller).to receive(:pagy_countless).with(skills_relation, items: 30, page: 1).and_return([pagy_object, paginated_skills])
        allow(controller).to receive(:render_response).with(records: paginated_skills)
      end

      it 'searches skills without search term' do
        get :index, params: controller_params({})[:params]

        expect(skills_relation).to have_received(:search).with(nil)
        expect(controller).to have_received(:pagy_countless).with(skills_relation, items: 30, page: 1)
        expect(controller).to have_received(:render_response).with(records: paginated_skills)
      end
    end

    context 'when search parameter is empty string' do
      before do
        # The controller passes empty string as-is since sanitize_search_params only acts on .present? params
        allow(skills_relation).to receive(:search).with('').and_return(skills_relation)
        allow(controller).to receive(:pagy_countless).and_return([pagy_object, paginated_skills])
        allow(controller).to receive(:render_response)
      end

      it 'does not sanitize empty search parameter' do
        get :index, params: controller_params({ search: '' })[:params]

        # Empty string is passed through unchanged because sanitize_search_params only acts when params[:search].present?
        expect(skills_relation).to have_received(:search).with('')
      end
    end

    context 'with successful response' do
      before do
        allow(skills_relation).to receive(:search).and_return(skills_relation)
        allow(controller).to receive(:pagy_countless).and_return([pagy_object, skills])
        allow(SkillCore::SkillBlueprint).to receive(:render).and_return({
                                                                                   skills: [
                                                                                     { id: 1, intent: 'intent_1', entities: 'entity_1', name: 'Skill One' },
                                                                                     { id: 2, intent: 'intent_2', entities: 'entity_2', name: 'Skill One' }
                                                                                   ],
                                                                                   meta: { has_next: true }
                                                                                 }.to_json)
      end

      it 'returns successful response with skills data and meta information' do
        get :index, params: controller_params(index_params)[:params]

        expect(response.status).to eq(200)
        expect(response.content_type).to include('application/json')
      end
    end
  end

  describe 'filter validation' do
    let(:filter_validation) { double('filter_validation') }

    before do
      # Mock the controller's validate_filter_params method to avoid the actual implementation
      allow(controller).to receive(:validate_filter_params)
      allow(skills_relation).to receive(:search).and_return(skills_relation)
      allow(controller).to receive(:pagy_countless).and_return([pagy_object, skills])
      allow(controller).to receive(:render_response)
    end

    it 'calls validate_filter_params' do
      get :index, params: controller_params({ filter: 'test' })[:params]

      expect(controller).to have_received(:validate_filter_params)
    end

    context 'when filter validation fails' do
      before do
        # Don't mock validate_filter_params, let it execute
        allow(controller).to receive(:validate_filter_params).and_call_original
        allow(SkillCore::Skills::SkillFilterValidation).to receive(:new).and_return(filter_validation)
        allow(filter_validation).to receive(:valid?).and_return(false)
        # Fix error format to match what ErrorHelper expects (array of arrays)
        allow(filter_validation).to receive(:errors).and_return([['field', 'Invalid filter']])
        allow(filter_validation).to receive(:error_options).and_return({ status: 422 })
        allow(controller).to receive(:render_errors)
      end

      it 'renders error response' do
        get :index, params: controller_params({ filter: 'invalid' })[:params]

        expect(controller).to have_received(:render_errors).with([['field', 'Invalid filter']], { status: 422 })
      end
    end
  end

  describe 'private methods' do
    describe '#scoper' do
      it 'returns current account skills' do
        expect(controller.send(:scoper)).to eq(account.skills)
      end
    end

    describe '#admin_module' do
      it 'returns true' do
        expect(controller.send(:admin_module)).to be true
      end
    end

    describe '#sanitize_search_params' do
      context 'when search param is present' do
        before do
          controller.params = ActionController::Parameters.new(search: '  TEST  ')
        end

        it 'converts to lowercase and strips whitespace' do
          controller.send(:sanitize_search_params)
          expect(controller.params[:search]).to eq('test')
        end
      end

      context 'when search param is not present' do
        before do
          controller.params = ActionController::Parameters.new({})
        end

        it 'does not modify params' do
          expect { controller.send(:sanitize_search_params) }.not_to change { controller.params }
        end
      end

      context 'when search param is empty' do
        before do
          controller.params = ActionController::Parameters.new(search: '')
        end

        it 'does not modify params' do
          expect { controller.send(:sanitize_search_params) }.not_to change { controller.params }
        end
      end
    end

    describe '#blue_print' do
      it 'returns SkillCore::SkillBlueprint' do
        expect(controller.send(:blue_print)).to eq(SkillCore::SkillBlueprint)
      end
    end

    describe '#render_response' do
      let(:records) { [skill_one, skill_two] }

      before do
        allow(controller).to receive(:render_view)
        allow(controller).to receive(:blueprinter_options).and_return({ view: :show, root: :skills, meta: { has_next: true } })
      end

      it 'calls render_view with correct parameters' do
        controller.send(:render_response, records: records, status: :ok)

        expect(controller).to have_received(:render_view).with(
          SkillCore::SkillBlueprint,
          records,
          :ok,
          { view: :show, root: :skills, meta: { has_next: true } }
        )
      end

      it 'uses default status when not provided' do
        controller.send(:render_response, records: records)

        expect(controller).to have_received(:render_view).with(
          SkillCore::SkillBlueprint,
          records,
          :ok,
          { view: :show, root: :skills, meta: { has_next: true } }
        )
      end
    end

    describe '#blueprinter_options' do
      context 'when action is index' do
        before do
          allow(controller).to receive(:index?).and_return(true)
        end

        context 'when @pagy is present' do
          before do
            controller.instance_variable_set(:@pagy, pagy_object)
          end

          it 'returns options with view, root, and meta information' do
            options = controller.send(:blueprinter_options)
            expect(options).to eq({
              view: :show,
              root: :skills,
              meta: { 'has_next' => true }
            })
          end
        end

        context 'when @pagy has no next page' do
          let(:pagy_no_next) { double('pagy', next: nil) }

          before do
            controller.instance_variable_set(:@pagy, pagy_no_next)
          end

          it 'returns options with has_next as false' do
            options = controller.send(:blueprinter_options)
            expect(options).to eq({
              view: :show,
              root: :skills,
              meta: { 'has_next' => false }
            })
          end
        end
      end

      context 'when action is not index' do
        before do
          allow(controller).to receive(:index?).and_return(false)
        end

        it 'returns nil' do
          options = controller.send(:blueprinter_options)
          expect(options).to be_nil
        end
      end
    end

    describe '#validate_filter_params' do
      let(:filter_validation) { double('filter_validation') }

      before do
        allow(SkillCore::Skills::SkillFilterValidation).to receive(:new).and_return(filter_validation)
        allow(controller).to receive(:render_errors)
      end

      context 'when validation passes' do
        before do
          allow(filter_validation).to receive(:valid?).and_return(true)
        end

        it 'does not render errors' do
          controller.send(:validate_filter_params)
          expect(controller).not_to have_received(:render_errors)
        end
      end

      context 'when validation fails' do
        before do
          allow(filter_validation).to receive(:valid?).and_return(false)
          allow(filter_validation).to receive(:errors).and_return([%w[field error]])
          allow(filter_validation).to receive(:error_options).and_return({ status: 422 })
        end

        it 'renders errors' do
          controller.send(:validate_filter_params)
          expect(controller).to have_received(:render_errors).with([%w[field error]], { status: 422 })
        end
      end
    end
  end

  describe 'callbacks and filters' do
    it 'has sanitize_search_params before_action for index' do
      expect(controller.class._process_action_callbacks.map(&:filter)).to include(:sanitize_search_params)
    end
  end

  describe 'search scope integration', :integration do
    let!(:oracle_database_skill) { SkillCore::Skill.create(intent: 'oracle_database', entities: 'a, b, c', name: 'oracle_database | a, b, c', account_id: Account.current.id) }
    let!(:mysql_setup_skill) { SkillCore::Skill.create(intent: 'mysql_setup', entities: 'oracle_connection, x, y', name: 'mysql_setup | oracle_connection, x, y', account_id: Account.current.id) }
    let!(:non_matching_skill) { SkillCore::Skill.create(intent: 'python_script', entities: 'data, processing', name: 'python_script | data, processing', account_id: Account.current.id) }

    before do
      # Reset all mocks and use real objects
      RSpec::Mocks.space.reset_all
      allow(Account).to receive(:current).and_call_original
    end

    after do
      # Clean up created skills
      SkillCore::Skill.where(id: [oracle_database_skill.id, mysql_setup_skill.id, non_matching_skill.id]).destroy_all
    end

    context 'when searching with a term that matches intent' do
      it 'returns skills that match the search term in intent' do
        get :index, params: controller_params({ search: 'oracle' })[:params]
        expect(response.status).to eq(200)
        # The controller should find skills with 'oracle' in intent or entities
        expect(assigns(:items)).to include(oracle_database_skill, mysql_setup_skill)
        expect(assigns(:items)).not_to include(non_matching_skill)
      end
    end

    context 'when searching with a term that matches entities' do
      it 'returns skills that match the search term in entities' do
        get :index, params: controller_params({ search: 'processing' })[:params]
        expect(response.status).to eq(200)
        expect(assigns(:items)).to include(non_matching_skill)
        expect(assigns(:items)).not_to include(oracle_database_skill, mysql_setup_skill)
      end
    end

    context 'when search term matches nothing' do
      it 'returns empty results' do
        get :index, params: controller_params({ search: 'nonexistent' })[:params]
        expect(response.status).to eq(200)
        expect(assigns(:items)).to be_empty
      end
    end

    context 'when no search term is provided' do
      it 'returns all skills' do
        get :index, params: controller_params({})[:params]
        expect(response.status).to eq(200)
        expect(assigns(:items)).to include(oracle_database_skill, mysql_setup_skill, non_matching_skill)
      end
    end
  end

  describe 'integration test' do
    let(:search_term) { 'oracle' }
    let(:skills_data) do
      [
        { id: 1, intent: 'oracle_intent', entities: 'oracle_entity' },
        { id: 2, intent: 'database_intent', entities: 'db_entity' }
      ]
    end

    before do
      allow(skills_relation).to receive(:search).with(search_term).and_return(skills_data)
      allow(controller).to receive(:pagy_countless).with(skills_data, items: 30, page: 1).and_return([pagy_object, skills_data])
      allow(SkillCore::SkillBlueprint).to receive(:render).with(
        skills_data,
        { view: :show, root: :skills, meta: { 'has_next' => true } }
      ).and_return({ skills: skills_data, meta: { has_next: true } }.to_json)
    end

    it 'returns properly formatted response matching API contract with meta information' do
      get :index, params: controller_params({ search: search_term, page: 1, per_page: 30 })[:params]

      expect(response.status).to eq(200)
      expect(response.content_type).to include('application/json')

      response_body = JSON.parse(response.body)
      expect(response_body).to have_key('skills')
      expect(response_body).to have_key('meta')
      expect(response_body['skills']).to be_an(Array)
      expect(response_body['skills'].first).to have_key('id')
      expect(response_body['skills'].first).to have_key('intent')
      expect(response_body['skills'].first).to have_key('entities')
      expect(response_body['meta']).to have_key('has_next')
      expect(response_body['meta']['has_next']).to be_in([true, false])
    end
  end
end
