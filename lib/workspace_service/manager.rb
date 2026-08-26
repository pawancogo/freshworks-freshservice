# frozen_string_literal: true
module WorkspaceService
  module Manager
    extend self
    def get_service
      service = select_service
      service.new
    end

    private

    # The select_service method currently gets the type Clients and Workspaces based on msp check
    # In Future, based on the entities we can have a check based on entityType and redirect to corresponding class
    def select_service
      Account.current.msp? ? ClientsService : WorkspacesService
    end
  end
end
