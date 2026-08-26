# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class ContactGroups < Seeds::BaseFixture
        def seed
          return if current_account.cloned_account?
          seed_msp_contact_groups
        end

        private

        def seed_msp_contact_groups
          ::Itil::RequesterGroup.seed_many(:name, :account_id, contact_groups)
        end

        def contact_groups
          @contact_groups ||= [
            {
              name: 'Managers',
              account_id: current_account.id,
              workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              filter_data: {
                match_type: 'all',
                filters: [{'name' => 'job_title', 'operator' => 'includes_any', 'value' => ['Manager']}]
              }
            }
          ]
        end
      end
    end
  end
end
