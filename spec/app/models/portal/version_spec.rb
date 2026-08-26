# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Portal::Version, type: :model do
  include AttachmentHelper
  describe '#portal_content' do
    context 'when portal content is stored in draft and present in published version' do
      it 'returns the portal content from draft' do
        @agent.make_current

        @account.main_portal.versions.new({
          description: 'Default Version - Use this version to Reset to Default',
          title: 'Default',
          content: {
            portal:{
            logo_url:'http://lh.fs-dev.com/sample.png',
            contact_info:'11111111'
            }
          }
          }
        ).draft!
        draft = @account.main_portal.versions.new.draft

        allow(draft).to receive(:published_version_content).and_return({
          portal: {
              name:'Published Account',
              logo_url:'https://dummy.com/test.png',
              contact_info:'22222222'
            }
          }.with_indifferent_access
        )

        expect(draft.send(:portal_content)).to eq({
            name: 'Published Account',
            logo_url: 'http://lh.fs-dev.com/sample.png',
            contact_info: '11111111'
          }.with_indifferent_access
        )
      end
    end

    context 'when portal content is not stored in draft' do
      it 'fallsback to portal content store in published version' do
        @agent.make_current

        @account.main_portal.versions.new(PortalVersionsHelpers::DUMMY_PARAMS).draft!
        draft = @account.main_portal.versions.new.draft

        allow(draft).to receive(:published_version_content).and_return(
            {portal: { logo_url: 'https://dummy.com/test.png' } }
          )

        expect(draft.send(:portal_content)[:logo_url]).to eq('https://dummy.com/test.png' )
      end
    end

    context 'when portal content is stored in draft' do
      it 'returns the portal content from draft' do
        @agent.make_current

        @account.main_portal.versions.new({
          description: 'Default Version - Use this version to Reset to Default',
          title: 'Default',
          content: {
            portal:{
               logo_url:'http://lh.fs-dev.com/sample.png',
               contact_info:'11111111'
               }
            }
          }
        ).draft!
        draft = @account.main_portal.versions.new.draft

        symbolized_content = draft.content.map { |k, v| [k.to_sym, v.is_a?(Hash) ? v.deep_symbolize_keys : v] }.to_h
        expect(symbolized_content).to eq({
          portal: {
            logo_url: 'http://lh.fs-dev.com/sample.png',
            contact_info: '11111111'
          }
        })

      end
    end

    context 'when portal content is empty in both draft and published version' do
      it 'returns default portal logo url' do
        @agent.make_current

        @account.main_portal.versions.new(PortalVersionsHelpers::DUMMY_PARAMS).draft!
        draft = @account.main_portal.versions.new.draft

        expect(draft.send(:portal_content)).to eq({})
        allow(draft).to receive(:published_version_content).and_return(
            {portal: {}}
          )
        expect(draft.logo_url).to eq(Portal.new.logo_url_from_cache)

      end
    end

    context 'when multi portal erm is disabled' do
      it 'updates the logo attributes in portal' do
        @agent.make_current
        @account.features.msp_plugin.create

        allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(false)
        allow_any_instance_of(Account).to receive(:esm_multiple_portals_itsm?).and_return(false)
        allow(Rails.env).to receive(:staging?).and_return(true)
        attachment = create_sample_attachment
        portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
        portal.linkback_url = 'http://linkback-agent-portal.com'
        portal.save
        portal.versions.new({
          description: '#{portal.name} Customisation',
          title: 'Customisation',
          content: {
          portal: {
            logo_url: attachment.inline_url,
            linkback_url: 'http://linkback-support.com',
            contact_info: '11111111'
          }
        }}).publish!
        portal.reload
        expect(portal.current_version.logo_url).to be_eql(portal.logo_url)
        expect(portal.current_version.linkback_url).to be_eql('http://linkback-support.com')
        expect(portal.current_version.contact_info).to be_eql('11111111')
      end
    end

    context 'when multi portal erm is disabled' do
      it 'updates the logo attributes in version' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow(Rails.env).to receive(:staging?).and_return(true)
        attachment = create_sample_attachment

        portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
        portal.save
        portal.versions.new({
          description: '#{portal.name} Customisation',
          title: 'Customisation',
          content: {
          portal: {
            logo_url: attachment.inline_url,
            linkback_url: 'http://linkback-support.com',
            contact_info: '11111111'
          }
        }}).publish!
        portal.linkback_url = 'http://linkback-agent-portal.com'
        portal.save
        portal.reload
        expect(portal.current_version.logo_url).to be_eql(portal.current_version.content.dig(:portal, :logo_url))
        expect(portal.current_version.linkback_url).to be_eql('http://linkback-support.com')
        expect(portal.current_version.contact_info).to be_eql('11111111')
      end
    end

  end
end
