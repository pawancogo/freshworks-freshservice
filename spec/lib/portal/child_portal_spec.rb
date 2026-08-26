# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Portal::ChildPortal do
  include AttachmentHelper

  before do
    allow_any_instance_of(Account).to receive(:portal_designer?).and_return(true)
    Account.current.features.msp_plugin.create
    Account.current.enable_skip_portal_cname_chk!
    @agent.make_current
    @portal = Portal.new({name: "#{Faker::Lorem.characters(number: 25)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name + ".com"}"})
    @portal.save(validate: false)
    @portal1 = Portal.new({name: "#{Faker::Lorem.characters(number: 25)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name + ".com"}"})
    @portal1.save(validate: false)
  end

  describe '#update' do
    context 'when child portal name is changed and published' do
      it 'should update the portal name in admin_settings' do
        new_name = Faker::Lorem.characters(number: 25)
        Portal::ChildPortal.new(portal: @portal, params: {name: new_name}).update
        expect(@portal.name).to eq(new_name)
      end
    end

    context 'when child portal logo_link is changed and published' do
      it 'should update the child portal logo_link in admin_settings' do
        linkback_url = 'https://www.freshworks.com'
        Portal::ChildPortal.new(portal: @portal, params: {linkback_url: linkback_url }).update
        expect(@portal.linkback_url).to eq(linkback_url)
      end
    end

    context 'when child portal contact_info is changed and published' do
      it 'should update the child portal contact_info in admin_settings' do
        contact_info = '+(010) 109-234-24'
        Portal::ChildPortal.new(portal: @portal, params: {contact_info: contact_info}).update
        expect(@portal.contact_info).to eq(contact_info)
      end
    end

    context 'when child portal logo is changed and published' do
      it 'should update the child portal logo in admin_settings' do
        attachment = create_sample_attachment
        Portal::ChildPortal.new(portal: @portal, params: {logo_url: attachment.inline_url}).update
        expect(@portal.logo.content_file_name).to eq(attachment.content_file_name)
        expect(@portal.logo.attachable_id).to eq(@portal.id)
      end

      it 'should not update the logo when attachment id is nil' do
        attachment = create_sample_attachment
        attachment.destroy
        Portal::ChildPortal.new(portal: @portal1, params: {logo_url: attachment.inline_url}).update
        expect(@portal1.logo).to be_nil
      end
    end
  end
end
