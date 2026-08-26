# frozen_string_literal: true

require 'spec_helper'

describe Support::V2::Journey::TasksController do
  setup :activate_authlogic

  before_all do
    @account.make_current
    FactoryBot.build(:it_task).save
  end
  TASK = Itil::ItTask.last

  before do
    login_admin
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    journey = Journey.new(id: TASK.taskable_id)
    allow(::Journeys::ApiHelper).to(receive(:fetch_journey_requests).and_return([journey]))
  end

  describe 'GET #show' do

    context 'with invalid payload' do
      before do
        get :show, params: { id: 0 }, format: :json
      end
      it 'returns http success' do
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe 'GET #index' do
    context 'with valid payload' do
      before do
        get :index, format: :json
      end
      it 'returns http success' do
        json = JSON.parse(response.body)
        expect(json).to have_key('meta')
        expect(json['meta']['total_items']).not_to eq(0)
      end
    end
  end

  describe 'GET #index' do
    context 'to validate the index blueprint when task list is empty' do
      before do
        Account.current.itil_tasks.delete_all
        get :index, format: :json
      end
      it 'returns http success' do
        json = JSON.parse(response.body)
        expect(json).to have_key('meta')
        expect(json['meta']['total_items']).to eq(0)
        expect(json['meta']['total_pages']).to eq(0)
        expect(json['meta']['per_page']).to eq(0)
        expect(json['meta']['page']).to eq(0)
      end
    end
  end
end
