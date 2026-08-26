require 'spec_helper'

RSpec.describe Helpdesk::QuestsController do
  setup :activate_authlogic

  before_all do
    @quest = all_quests[0]
    @quest.name = "Ideal supporter"
    @quest.save(:validate => false)
  end

  before(:each) do
    log_in(@agent)
  end

  def all_quests
    @account.quests.available(@agent).limit(25)
  end

  describe 'Ember Dashboard Enabled' do
    describe '#index' do
      it 'should redirect to ember achievements' do
        get :index
        expect(response).to redirect_to Ember::PathConstants::QUEST_PATH
      end
    end

    describe '#active' do
      it 'should redirect to ember achievements' do
        get :active
        expect(response).to redirect_to Ember::PathConstants::QUEST_PATH
      end
    end

    describe '#unachieved' do
      it 'should redirect to ember achievements' do
        get :unachieved
        expect(response).to redirect_to Ember::PathConstants::QUEST_PATH
      end
    end
  end
end
