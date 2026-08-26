# frozen_string_literal: true

require 'spec_helper'

describe DataPopulator::TagPopulator do
  include WorkspacesHelper

  let(:worker) { described_class.new }

  context 'when environment is production' do
    it 'skips process when environment is production' do
      allow(Rails.env).to receive(:production?).and_return true
      Sidekiq::Testing.inline! do
        args = request_params
        SidekiqWorker.enqueue(Kernel.const_get("DataPopulator::#{args[:data_model_name].camelcase}Populator"), args)
        expect_any_instance_of(FactoryBot).not_to receive(:create_list)
      end
    end
  end

  context 'when environment is not production' do
    before do
      allow(Rails.env).to receive(:production?).and_return false
    end

    it 'populates tag data' do
      expect { worker.perform(request_params) }.to change { Helpdesk::Tag.count }.by(100)
    end

    context 'when function is ticket_tags' do
      it 'populates tag uses for each tag created' do
        expect { worker.perform(request_params.merge(func_name: 'ticket_tags')) }.to change { Helpdesk::TagUse.count }.by(100)
      end

      it 'sets taggable_type as Helpdesk::Ticket' do
        worker.perform(request_params.merge(func_name: 'ticket_tags'))
        expect(Helpdesk::TagUse.last.taggable_type).to eql('Helpdesk::Ticket')
      end
    end

    context 'when function is user_tags' do
      it 'populates tag uses for each tag created' do
        expect { worker.perform(request_params.merge(func_name: 'user_tags')) }.to change { Helpdesk::TagUse.count }.by(100)
      end

      it 'sets taggable_type as User' do
        worker.perform(request_params.merge(func_name: 'user_tags'))
        expect(Helpdesk::TagUse.last.taggable_type).to eql('User')
      end
    end

    context 'when function is contact_tags' do
      it 'populates tag uses for each tag created' do
        expect { worker.perform(request_params.merge(func_name: 'contact_tags')) }.to change { Helpdesk::TagUse.count }.by(100)
      end

      it 'sets taggable_type as User' do
        worker.perform(request_params.merge(func_name: 'contact_tags'))
        expect(Helpdesk::TagUse.last.taggable_type).to eql('User')
      end
    end

    context 'when function is article_tags' do
      it 'populates tag uses for each tag created' do
        expect { worker.perform(request_params.merge(func_name: 'article_tags')) }.to change { Helpdesk::TagUse.count }.by(100)
      end

      it 'sets taggable_type as Solution::Article' do
        worker.perform(request_params.merge(func_name: 'article_tags'))
        expect(Helpdesk::TagUse.last.taggable_type).to eql('Solution::Article')
      end
    end

    context 'when function is all_tags' do
      it 'populates tag uses for each tag created' do
        expect { worker.perform(request_params.merge(func_name: 'all_tags')) }.to change { Helpdesk::TagUse.count }.by(400)
      end
    end
  end

  def request_params
    {
      populator_id: 1234,
      count: 1,
      data_model_name: 'tag',
      func_name: 'tag',
      accounts: @account.id.to_s,
      batch_count: 100,
      additional_info: {}
    }
  end
end
