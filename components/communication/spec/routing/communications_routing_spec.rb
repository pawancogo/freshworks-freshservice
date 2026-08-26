# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Communication::Ticket::CommunicationsController, type: :routing do

  describe 'public communication routes' do
    it 'routes GET /api/v2/:module_type/:module_id/communications to communication/ticket/communications#index' do
      expect(get: '/api/v2/tickets/123/communications').to route_to(
                                                             controller: 'communication/ticket/communications',
                                                             action: 'index',
                                                             module_type: 'tickets',
                                                             module_id: '123',
                                                             format: 'json',
                                                             version: 'v2'
                                                           )
    end

    it 'routes POST /api/v2/:module_type/:module_id/communications to communication/ticket/communications#create' do
      expect(post: '/api/v2/tickets/123/communications').to route_to(
                                                              controller: 'communication/ticket/communications',
                                                              action: 'create',
                                                              module_type: 'tickets',
                                                              module_id: '123',
                                                              format: 'json',
                                                              version: 'v2'
                                                            )
    end

    it 'routes GET /api/v2/:module_type/:module_id/communications/:id to communication/ticket/communications#show' do
      expect(get: '/api/v2/tickets/123/communications/100').to route_to(
                                                              controller: 'communication/ticket/communications',
                                                              action: 'show',
                                                              module_type: 'tickets',
                                                              module_id: '123',
                                                              id: '100',
                                                              format: 'json',
                                                              version: 'v2'
                                                            )
    end
  end
end
