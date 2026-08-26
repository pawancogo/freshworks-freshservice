# frozen_string_literal: true
# moving bussiness logic from controller to lib
# mainly to address various portal requirement(slack, v2, etc,.) in future
module Support
  class PortalFeatures
    class << self
      NON_LOGGED_IN_FEATURES = [:open_solutions, :anonymous_tickets, :signup_link]

      DEFAULT_FEATURES = [:google_signin, :captcha, :forums, :service_catalog, :cmdb, :delegate_approvals]

      EVALUABLE_FEATURES = {
        support_v2: -> { Account.current.support_v2_enabled? },
        fresh_id: -> { Account.current.freshid_enabled? },
        fresh_id_v2: -> { Account.current.freshid_org_v2_enabled? },
        restricted_helpdesk: -> { Account.current.restricted_helpdesk? },
        employee_onboarding: -> { User.current&.onboarding_user? },
        offboarding: -> { User.current&.offboarding_user? },
        sso_enabled: -> { (Portal.current || Account.current.main_portal_from_cache).sso_enabled? },
        ticket_attach_asset: -> { Helpdesk::TicketField.is_attach_ci_visible?(Account.current) },
        ticket_search_asset: -> {  Helpdesk::TicketField.portal_ci_search_enabled?(Account.current) },
        business_rules: -> { Account.current.business_rules_enabled? && Account.current.business_rules.by_status(:active).exists? },
        request_for_change: -> { User.current && Account.current.portal_config?(:request_for_change) && User.current.user_allowed_req_groups? },
        department_search: -> { Account.current.department_search_enabled? },
        requester_share_tickets: -> { Account.current.features_included?(:requester_share_tickets) },
        solution_folder_hierarchy: -> { Account.current.solution_folder_hierarchy_allowed? },
        signup_link: -> { Account.current.portal_config?(:signup_link) },
        anonymous_tickets: -> { Account.current.portal_config?(:anonymous_tickets) },
        open_solutions: -> { Account.current.portal_config?(:open_solutions) },
        auto_suggest_solutions: -> { Account.current.portal_config?(:auto_suggest_solutions) },
        portal_requester_search: -> { Account.current.portal_config?(:portal_requester_search) },
        major_incident: -> { Account.current.features_included?(:major_incident) }
      }

      def list
        DEFAULT_FEATURES.select { |f| Account.current.features_included?(f) } + \
          EVALUABLE_FEATURES.select { |_, lambda| lambda.call }.keys
      end

      def portal_restricted_for_non_logged_in?
        !User.current && (NON_LOGGED_IN_FEATURES & list).none?
      end
    end
  end
end
