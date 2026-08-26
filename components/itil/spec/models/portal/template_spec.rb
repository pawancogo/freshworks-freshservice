# frozen_string_literal: true
require_relative '../../spec_helper'
require 'rails_helper'

RSpec.describe Portal::Template, type: :model do
  describe '#publish' do
    context 'when portal pages modifed' do
      it 'update the portal with new updated date' do
        @account.make_current
        @agent.make_current
        current_time = Time.current
        allow(Time).to receive(:current).and_return(current_time)
        @account.main_portal.template.publish!
        expect(@account.main_portal.template.updated_at.to_s).to eq(current_time.to_s)
      end
    end
  end

  describe '#page_from_cache' do
    let(:template) { Portal::Template.new }

    context 'when the page is cached' do
      it 'returns the cached page' do
        page_label = 'example_page'
        redis_key = 'draft_key_example_page'
        cached_page = 'Cached page content'

        allow(template).to receive(:draft_key).with(page_label).and_return(redis_key)
        allow(template).to receive(:get_portal_redis_key).with(redis_key).and_return(Marshal.dump(cached_page))

        expect(template.page_from_cache(page_label)).to eq(cached_page)
      end
    end

    context 'when cached_page not exist' do
      it 'returns nil' do
        page_label = 'non_existent_page'
        redis_key = 'draft_key_non_existent_page'

        allow(template).to receive(:draft_key).with(page_label).and_return(redis_key)
        allow(template).to receive(:get_portal_redis_key).with(redis_key).and_return(nil)

        expect(template.page_from_cache(page_label)).to be_nil
      end
    end

    context 'when error during Marshal load' do
      it 'log error and return nil' do
        page_label = 'example_page'
        redis_key = 'draft_key_example_page'
        cached_page = 'Invalid cached page'

        allow(template).to receive(:draft_key).with(page_label).and_return(redis_key)
        allow(template).to receive(:get_portal_redis_key).with(redis_key).and_return(Marshal.dump(cached_page))
        allow(Marshal).to receive(:load).with(Marshal.dump(cached_page)).and_raise(RuntimeError, 'Marshal load error')

        expect(Rails.logger).to receive(:error).with(/Rescue in page_from_cache/)
        expect(template.page_from_cache(page_label)).to be_nil
      end
    end
  end
end
