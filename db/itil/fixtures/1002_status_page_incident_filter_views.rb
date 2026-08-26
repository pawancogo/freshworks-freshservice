# frozen_string_literal: true

# Seeds status page incident filter only when status page feature present
# Seeds them for all IT-like existing workspaces when plan upgrades and feature addition. Not for new workspace creation
# for new workspace the views would be seeded as part of db/fixtures/workspaces/10160w_wf_filter.rb

StatusPage::TicketDefaultViewFixtureService.call if Account.current.features_included?(:status_page)
