# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe StatusPage::UpdateService, type: :serviceobject do
  include WorkspacesHelper
  before_all do
    @account.features.status_page.create
  end

  describe '#call' do
    context 'with ESM feature' do
      let(:primary_workspace) { Workspace.primary_workspace }
      let(:status_pages) { save_status_page_config(count: 3) }

      before(:each) do
        primary_workspace.make_current
        status_pages
      end

      context 'invalid scenarios' do
        context 'when config is not present' do
          it 'does nothing' do
            expect_any_instance_of(Config).not_to receive(:save)
            described_class.call(config: nil, status_page_id: Faker::Number.number(digits: 8), params: {})
          end
        end

        context 'when status page id is not present' do
          before { status_pages }

          it 'does nothing' do
            expect_any_instance_of(Config).not_to receive(:save)
            described_class.call(config: status_pages, status_page_id: nil, params: {})
          end
        end

        context 'when status page id is not found in config' do
          before { status_pages }

          it 'does not update anything in the configs' do
            config = status_pages.config[:status_pages].first
            described_class.call(config: status_pages, status_page_id: Faker::Number.number(digits: 8), params: {})
            expect(status_pages.reload.config[:status_pages].first).to eq(config)
          end
        end
      end

      context 'valid scenarios' do
        context 'when status page config is present for the account' do
          let(:status_page_id) { status_pages.config[:status_pages].first[:id] }

          context 'when name is updated' do
            let(:params) do
              {
                name: Faker::Lorem.word
              }
            end

            it 'updates the config' do
              described_class.call(config: status_pages, status_page_id: status_page_id, params: params)
              expect(Config.status_page_config(primary_workspace)[:status_pages].first[:name]).to eq(params[:name])
            end
          end

          context 'when domain is updated' do
            let(:params) do
              {
                domain: "#{Faker::Internet.domain_word}.status.fs.com"
              }
            end

            it 'updates the config' do
              described_class.call(config: status_pages, status_page_id: status_page_id, params: params)
              expect(Config.status_page_config(primary_workspace)[:status_pages].first[:domain]).to eq(params[:domain])
            end
          end

          context 'when custom domain is updated' do
            let(:params) do
              {
                custom_domain: "#{Faker::Internet.domain_word}.#{Faker::Internet.domain_name}"
              }
            end

            it 'updates the config' do
              described_class.call(config: status_pages, status_page_id: status_page_id, params: params)
              expect(Config.status_page_config(primary_workspace)[:status_pages].first[:custom_domain]).to eq(params[:custom_domain])
            end
          end
        end
      end
    end
  end
end
