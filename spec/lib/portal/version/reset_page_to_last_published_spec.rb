# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Portal::Version::ResetPageToLastPublished do
  include PortalVersionsHelpers
  describe '#call' do
    context 'when page is passed' do
      context 'when page is home-page-designer' do
        it 'resets the changes to home page' do
          current_version = create_new_version(@agent)
          current_version.publish!
          create_draft_with_dummy_params(@agent)
          expect(current_draft.pages['portal_home']).not_to eq(current_version.pages['portal_home'])
          Portal::Version::ResetPageToLastPublished.new(params: {pages: 'home-page-designer'}, portal: @account.main_portal).call
          expect(current_draft.pages['portal_home']).to eq(current_version.pages['portal_home'])
          discard_draft(@agent)
        end
      end
      Portal::Version::DEFAULT_PAGES.keys.each do |page|
        context "when page is #{page}" do
          it "resets the changes to #{page}" do
            current_version = create_new_version(@agent)
            current_version.publish!
            create_draft_with_dummy_params(@agent)
            expect(current_draft.pages[page]).not_to eq(current_version.pages[page])
            Portal::Version::ResetPageToLastPublished.new(params: {pages: page}, portal: @account.main_portal).call
            expect(current_draft.pages[page]).to eq(current_version.pages[page])
            discard_draft(@agent)
          end
        end
      end
    end

    context 'when template is passed' do
      (Portal::Version::DEFAULT_VERSION[:content][:template].keys - ['preferences']).each do |template|
        context "when template name is #{template}" do
          it "resets #{template}" do
            current_version = create_new_version(@agent)
            current_version.publish!
            create_draft_with_dummy_params(@agent)
            expect(current_draft.template[template]).not_to eq(current_version.pages[template])
            Portal::Version::ResetPageToLastPublished.new(params: {template: template}, portal: @account.main_portal).call
            expect(current_draft.template[template]).to eq(current_version.template[template])
            discard_draft(@agent)
          end
        end
      end
    end
    context 'when multiple pages are passed' do
      it 'resets the respective pages' do
        current_version = create_new_version(@agent)
        current_version.publish!
        create_draft_with_dummy_params(@agent)
        expect(current_draft.pages.slice('portal_home', 'user_login')).not_to eq(current_version.pages.slice('portal_home', 'user_login'))
        Portal::Version::ResetPageToLastPublished.new(params: {pages: %w[portal_home user_login]}, portal: @account.main_portal).call
        expect(current_draft.pages.slice('portal_home', 'user_login')).to eq(current_version.pages.slice('portal_home', 'user_login'))
        discard_draft(@agent)
      end
    end
    context 'when multiple templates are passed' do
      it 'resets the respective templates' do
        current_version = create_new_version(@agent)
        current_version.publish!
        create_draft_with_dummy_params(@agent)
        expect(current_draft.template.slice('header', 'footer')).not_to eq(current_version.template.slice('header', 'footer'))
        Portal::Version::ResetPageToLastPublished.new(params: {template: %w[header footer]}, portal: @account.main_portal).call
        expect(current_draft.template.slice('header', 'footer')).to eq(current_version.template.slice('header', 'footer'))
        discard_draft(@agent)
      end
    end
    context 'when both pages and templates are passed' do
      it 'resets the respective pages, templates' do
        current_version = create_new_version(@agent)
        current_version.publish!
        create_draft_with_dummy_params(@agent)
        expect(current_draft.pages.slice('portal_home', 'user_login')).not_to eq(current_version.pages.slice('portal_home', 'user_login'))
        expect(current_draft.template.slice('header', 'footer')).not_to eq(current_version.template.slice('header', 'footer'))
        Portal::Version::ResetPageToLastPublished.new(params: {pages: %w[portal_home user_login], template: %w[header footer]}, portal: @account.main_portal).call
        expect(current_draft.pages.slice('portal_home', 'user_login')).to eq(current_version.pages.slice('portal_home', 'user_login'))
        expect(current_draft.template.slice('header', 'footer')).to eq(current_version.template.slice('header', 'footer'))
        discard_draft(@agent)
      end
    end
  end
end
