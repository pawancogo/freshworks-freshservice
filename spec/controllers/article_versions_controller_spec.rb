# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Solution::ArticleVersionsController, type: :controller do
  routes { Solution::Engine.routes }
  include RolesHelper
  include WorkspacesHelper
  include SolutionsHelper

  setup :activate_authlogic

  before { setup }

  def setup
    super
    @account.reload
    @agent.make_current
    @article = @account.solution_articles.last
    @article.versions.destroy_all
    @article.update!(version_id: nil)
  end

  let(:valid_article_version) do
    create_article_version({ article: @article, agent: @agent, status: 2, additional_data: { name: 'V.1', attachments: [2], cloud_files: [1], version_restored_id: 3 } })
  end

  describe 'GET #index' do
    context 'when there are article versions' do
      it 'returns a list of article versions with correct pagination' do
        valid_article_version
        get :index, format: :json, params: { article_id: @article.id, page: 1, per_page: 5 }

        expect(response).to be_successful
        result = parse_response(response.body)
        expect(result['article_versions'].size).to eq(1)
        expect(result['meta']['current_page']).to eq(1)
        expect(result['meta']['per_page']).to eq(5)
      end
    end

    context 'when no article versions exist' do
      it 'returns an empty list' do
        get :index, format: :json, params: { article_id: @article.id, page: 1, per_page: 5 }

        expect(response).to be_successful
        result = parse_response(response.body)
        expect(result['article_versions']).to be_empty
      end

      it 'returns an empty list when article not found' do
        expect(current_account.solution_articles.exists?(99999)).to be_falsey

        get :index, format: :json, params: { article_id: 99999, page: 1, per_page: 5 }
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe 'GET #show' do
    context 'when the article version exists' do
      it 'returns the article version details' do
        article_version = valid_article_version
        get :show, format: :json, params: { id: article_version.id }
        expect(response).to be_successful
        result = parse_response(response.body)
        result = result['article_version']
        expect(result['title']).to eq(article_version.title)
        expect(result['name']).to eq(article_version.name)
        expect(result['created_by']['id']).to eq(@agent.id)
      end

      it 'renders attachments and cloud_files with private_api view' do
        allow_any_instance_of(Helpdesk::CloudFile).to receive(:provider).and_return('google_drive')
        attachment = @account.attachments.build(content: ActionDispatch::Http::UploadedFile.new(filename: 'image.gif', tempfile: File.new(Rails.root.join('spec/fixtures/files/image.gif'))), attachable: @article)
        attachment.save
        cloud_file = @article.cloud_files.new(url: 'https://drive.google.com/file/d/fjfUCMdsJxzARgiFpZtZWbA31_fss93Np/view?usp=drive_web', filename: 'dummy.png')
        cloud_file.save
        article_version = create_article_version({
          article: @article,
          agent: @agent,
          status: 2,
          additional_data: { name: 'V.1', attachments: [attachment.id], cloud_attachments: [cloud_file.id] }
        })
        get :show, format: :json, params: { id: article_version.id }
        result = parse_response(response.body)['article_version']
        expect(result['attachments'].first).to have_key('attachable_type')
        expect(result['cloud_files'].first).to have_key('application_id')
      end

      it 'returns article versions details when stubbing with the flag' do
        version = create_article_version({ article: @article, agent: @agent, status: 1, additional_data: { name: 'V.1'} })
        version.update(title: 'Test 2')
        get :show, format: :json, params: { id: version.id }
        expect(response).to be_successful
        result = parse_response(response.body)
        result = result['article_version']
        expect(result['title']).to eq('Test 2')
        expect(result['created_by']['id']).to eq(@agent.id)
      end

      it 'returns article versions details when restored version is present' do
        version_one = create_article_version({ article: @article, agent: @agent, status: 1, additional_data: { name: 'V.1'} })
        version_two = create_article_version({ article: @article, agent: @agent, status: 1, additional_data: { name: 'V.2', version_restored_id: version_one.id} })

        get :show, format: :json, params: { id: version_two.id }

        expect(response).to be_successful
        result = parse_response(response.body)
        result = result['article_version']
        expect(result['title']).to eq(version_two.title)
        expect(result['restored_from']['id']).to eq(version_one.id)
      end
    end

    context 'when the article version does not exist' do
      it 'returns a 404 error' do
        expect(current_account.solution_article_versions.exists?(999999)).to be_falsey
        get :show, format: :json, params: { id: 999999 }

        expect(response).to have_http_status(:not_found)
        result = parse_response(response.body)
        expect(result['message']).to eq('There is no record matching the id: 999999')
      end
    end
  end

  describe 'pagination' do
    before(:each) do
      base_time = Time.zone.parse('2020-06-01 12:00:00')
      15.times do |i|
        v = create_article_version({ article: @article, agent: @agent, status: ((i % 2 == 0) ? 1 : 2), additional_data: { name: "V.#{i + 1}"} })
        v.update_columns(created_at: base_time + i.seconds)
      end
    end

    context 'when pagination params are provided' do
      it 'paginates the results correctly' do
        get :index, format: :json, params: { article_id: @article.id, page: 2, per_page: 5 }

        expect(response).to be_successful
        result = parse_response(response.body)
        expect(result['article_versions'].size).to eq(5)
        expect(result['meta']['total_pages']).to eq(3)
      end
    end

    context 'when no pagination params are provided' do
      it 'uses the default pagination' do
        get :index, format: :json, params: { article_id: @article.id }

        expect(response).to be_successful
        result = parse_response(response.body)
        expect(result['article_versions'].size).to eq(15)
      end
    end

    context '#copy_version_link' do
      it 'return the article version with current page number when version_id is passed in params' do
        @article.reload
        expect(@article.versions.count).to eq(15)
        version_on_page_three = @article.versions.order(created_at: :desc, id: :desc).offset(10).first
        expect(version_on_page_three).to_not be_nil
        get :index, format: :json, params: { article_id: @article.id, version_id: version_on_page_three.id, per_page: 5 }
        expect(response).to be_successful
        result = parse_response(response.body)
        expect(result['article_versions'].size).to eq(5)
        expect(result['meta']['current_page']).to eq(3)
      end

      it 'return not found error when wrong version_id is passed in params' do
        get :index, format: :json, params: { article_id: @article.id, version_id: Faker::Number.number(digits: 6), per_page: 5 }
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe 'private methods' do
    describe '#scoper' do
      it 'returns the correct scoped versions based on the article_id' do
        version_one = create_article_version({ article: @article, agent: @agent, status: 1, additional_data: { name: 'V.1'} })
        version_two = create_article_version({ article: @article, agent: @agent, status: 1, additional_data: { name: 'V.2'} })

        controller.instance_variable_set(:@article, @article)
        scoped_versions = controller.send(:scoper)

        expect(scoped_versions).to contain_exactly(version_one, version_two)
      end
    end
  end

  describe 'PUT #update' do
    context 'when update is successful' do

      it 'updates the version and returns the updated JSON' do
        article_version = valid_article_version
        put :update, format: :json, params: { id: article_version.id, name: 'Updated Name' }

        expect(response).to have_http_status(:success)
        result = parse_response(response.body)
        expect(result['article_version']['name']).to eq('Updated Name')
      end
    end

    context 'when update fails' do
      it 'returns validation errors' do

        allow_any_instance_of(Solution::ArticleVersion).to receive(:update).and_return(false)
        article_version = valid_article_version

        put :update, format: :json, params: { id: article_version.id, name: 'Invalid Name' }
        result = parse_response(response.body)
        expect(result['message']).to eq("We're sorry, but something went wrong.")
      end

      it 'only name can be renamend, version will note update if other params are passed' do
        article_version = valid_article_version
        put :update, format: :json, params: { id: article_version.id, title: 'Test title' }

        result = parse_response(response.body)
        expect(result['article_version']['title']).to eq(article_version.title)
      end
    end
  end

  describe 'POST #restore' do
    context 'when restore is successful' do
      it 'restores the version and returns the updated JSON' do
        restored_version = valid_article_version
        @article.update(title: 'Test 2') # This will create new version and will associate with the article

        post :restore, format: :json, params: { id: restored_version.id }

        expect(response).to have_http_status(:success)
        result = parse_response(response.body)
        expect(result['article_version']['title']).to eq(restored_version.title)
        expect(result['article_version']['restored_from']['id']).to eq(restored_version.id)
        expect(result['article_version']['restored_from']['name']).to eq(restored_version.name)
      end

      it 'restores the version and returns the updated JSON and change the article status to draft if publised' do
        restored_version = valid_article_version
        @article.update(title: 'article 2', status: 2) # This will create new version and will associate with the article

        post :restore, format: :json, params: { id: restored_version.id }

        expect(response).to have_http_status(:success)
        result = parse_response(response.body)

        expect(result['article_version']['title']).to eq(restored_version.title)
        expect(result['article_version']['restored_from']['id']).to eq(restored_version.id)
        expect(result['article_version']['restored_from']['name']).to eq(restored_version.name)
        expect(result['article_version']['status']).to eq('draft')
      end
    end

    context 'when restore fails' do
      it 'returns validation errors' do

        allow_any_instance_of(Solution::ArticleVersion).to receive(:restore).and_return(false)
        restored_version = valid_article_version

        @article.update(title: 'Test 3')
        post :restore, format: :json, params: { id: restored_version.id }

        result = parse_response(response.body)
        expect(result['message']).to eq("We're sorry, but something went wrong.")
      end
    end
  end
end
