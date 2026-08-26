# frozen_string_literal: true
require 'rspec'
require 'spec_helper'

RSpec.describe CloudFilesController, type: :controller do
  include TicketHelper

  before { setup }

  before_all do
    @user = add_new_user(@account, {active: true})
  end

  before(:each) do
    @ticket = create_ticket(cloud_file_attachments: {url: 'test@sample.com', filename: 'test_attachment', application_id: 1})
  end

  context 'when destroy permission is present' do
    it 'attachment destroy return 204' do
      stub_private_api
      log_in(@agent)
      delete :destroy, params: { version: 'private', id: @ticket.cloud_files.ids.first }
      expect(response.status).to eq(204)
    end
  end

  context 'when destroy permission is not present' do
    it 'attachment destroy return 403' do
      stub_private_api
      log_in(@user)
      delete :destroy, params: { version: 'private', id: @ticket.cloud_files.ids.first }
      response_body = JSON.parse(response.body).symbolize_keys
      expect(response.status).to eq(403)
      expect(response_body).to eq({code: 'access_denied', message: 'You are not authorized to perform this action.'})
    end
  end
end
