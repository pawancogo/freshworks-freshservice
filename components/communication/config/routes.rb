# frozen_string_literal: true

Communication::Engine.routes.draw do
  private_communication_routes = proc do
    resources :communications, controller: 'ticket/communications', path: ':module_type/:module_id/communications', only: %i[create show index destroy], constraints: {  module_type: /tickets/, module_id: /[0-9]+/ } do
      collection do
        post :preview
        get '/:channel_type/:communication_id/attachments', action: :attachment_transcripts, constraints: { channel_type: 'zoom', communication_id: /\d+/ }
      end
    end
  end

  public_communication_routes = proc do
    resources :communications, controller: 'ticket/communications', path: ':module_type/:module_id/communications', only: %i[create index show], constraints: { module_type: /tickets/, module_id: /[0-9]+/ }
  end

  private_routes_for(private_communication_routes)
  public_routes_for(public_communication_routes)
end
