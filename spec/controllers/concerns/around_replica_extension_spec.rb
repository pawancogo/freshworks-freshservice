# frozen_string_literal: true

require 'spec_helper'

describe ApplicationController, type: :controller do
  setup :activate_authlogic

  describe 'around_replica_for' do
    controller do
      around_replica_for(actions: %i[index])
      skip_before_action :check_privilege
      def index
        render json: { replica: ActiveRecord::Base.current_shard_selection.on_replica? }
      end
    end

    it 'should define class instance variable when invoked' do
      controller.class.replica_actions.keys.should be_eql([:index])
    end
    it 'index should invoke and run around replica' do
      get :index, format: :json
      expect(JSON.parse(response.body)['replica']).to be_eql(true)
    end
  end

  # with higher versions of rspec-rails, we can move this to previous describe group
  # by defining show within the anonymous controller and setting around_replica_for(actions: %i[index] })
  # controller do
  #   around_replica_for(actions: %i[index])
  #   def index; end
  #   def show; end
  # end
  # it 'show should not invoke run_on_replica' do
  #   expect(controller).to_not receive(:run_on_replica)
  #   get :show, params: { id: 'my_id' }
  # end
  describe 'around_replica_for with regular action' do
    controller do
      around_replica_for(actions: %i[show])
      skip_before_action :check_privilege
      def index
        render json: { replica: ActiveRecord::Base.current_shard_selection.on_replica? }
      end
    end

    it 'index should not invoke run_on_replica' do
      get :index, format: :json
      expect(JSON.parse(response.body)['replica']).to be_eql(false)
    end
  end

  describe 'around_replica_for with if & unless' do
    controller do
      around_replica_for(actions: %i[index], options: { if: :if_method?, unless: :unless_method? })
      skip_before_action :check_privilege
      def index
        render json: { replica: ActiveRecord::Base.current_shard_selection.on_replica? }
      end

      private

      def if_method?
        true
      end

      def unless_method?
        false
      end
    end

    it 'index should invoke and run around replica' do
      get :index, format: :json
      expect(JSON.parse(response.body)['replica']).to be_eql(true)
    end

    it 'index should not invoke run_on_replica when if returns false' do
      allow(controller).to receive(:if_method?).and_return false
      get :index, format: :json
      expect(JSON.parse(response.body)['replica']).to be_eql(false)
    end

    it 'index should not invoke run_on_replica when unless returns true' do
      allow(controller).to receive(:unless_method?).and_return true
      get :index, format: :json
      expect(JSON.parse(response.body)['replica']).to be_eql(false)
    end
  end

  describe 'without around_replica_for' do
    controller do
      skip_before_action :check_privilege
      def index
        render json: { replica: ActiveRecord::Base.current_shard_selection.on_replica? }
      end
    end

    it 'should not define replica_actions' do
      expect(controller.class.instance_variable_defined?(:@replica_actions)).to be_eql(false)
    end

    it 'get should not invoke run_on_replica' do
      get :index, format: :json
      expect(JSON.parse(response.body)['replica']).to be_eql(false)
    end
  end
end
