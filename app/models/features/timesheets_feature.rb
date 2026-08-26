class TimesheetsFeature < Features::Feature
    include Reports::Freshvisuals::ConfigPublisher

    after_commit :update_closure_rules_ticket_config, on: :destroy

    private 

    def update_closure_rules_ticket_config
      actual_workspace = Workspace.current
      Account.current.workspaces.each do |workspace|
        workspace.make_current
        ticket_config = ::Config.ws_closure_rules_ticket_config(workspace)
        if ticket_config
          ticket_config[:ticket].keys.each do |ticket_type|
            (ticket_config[:ticket][ticket_type]&.keys || []).each do |ticket_status_type|
              ticket_config[:ticket][ticket_type][ticket_status_type].delete("check_ticket_time_tracker")
            end
          end
          ticket_config[:workspace] = workspace
          ::Config.ws_closure_rules_ticket = ticket_config
        end
      ensure
        Workspace.reset_current
      end
      actual_workspace.make_current if actual_workspace.present?
   end
end
