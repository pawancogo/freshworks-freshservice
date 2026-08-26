# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Helpdesk::CollabTicketsController do
  include TicketHelper

  setup :activate_authlogic

  before do
    @account.reload
    @ticket = create_ticket
    @account ||= Account.current
    login_admin
  end

  context 'Collab Tickets convo_token valid cases' do
    before do
      @account.features.collaboration.create unless @account.collaboration_enabled?
      create_collab_settings if @account.collab_settings.blank?
    end

    it 'should raise error if ticket not found' do
      invalid_display_id = 8976543643267253
      @account.tickets.find_by(display_id: invalid_display_id)&.destroy
      get :convo_token, params: { id: invalid_display_id }, format: :json
      response.status.should eql(404)
    end

    it 'should load ticket collab convo_token' do
      get :convo_token, params: { id: @ticket.display_id }, format: :json
      expect(response).to have_http_status(:success)
      resp = JSON.parse(response.body)
      expect(resp['convo_token']).to be_present
    end
  end

  context 'Collab Tickets convo_token invalid cases' do
    it 'should redirect if feature is not present' do
      # collab feature absence
      destroy_collab_feature
      get :convo_token, params: { id: @ticket.display_id }, format: :json
      response.status.should eql(302)
      response.should redirect_to helpdesk_tickets_url
    end

    it 'should redirect if collab_settings is not present' do
      # collab settings absence
      destory_collab_settings
      get :convo_token, params: { id: @ticket.display_id }, format: :json
      response.status.should eql(302)
      response.should redirect_to helpdesk_tickets_url
    end
  end

  private

  def create_collab_settings
    cset = Collab::Setting.new
    cset.account_id = @account.id
    cset.key = 'Bvnma4LOWWHuw1-OpUOvl8O_sAKnvf9FctNWQ8ee-9M=' # Sample key for spec
    cset.save
  end

  def destroy_collab_feature
    @account.features.collaboration.destroy if @account.collaboration_enabled?
  end

  def destory_collab_settings
    @account.collab_settings.destroy if @account.collab_settings.present?
  end
end
