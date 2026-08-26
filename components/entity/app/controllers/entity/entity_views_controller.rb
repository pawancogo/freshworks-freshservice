# frozen_string_literal: true

module Entity
  class EntityViewsController < ApplicationController
    include Helpdesk::Utils::LocaleMethods

    before_action :api_set_locale
    skip_before_action :before_load_object, :load_object, :after_load_object

    # Column customiser will be added in subsequent releases
    def headers
      render_view(PersonalisedColumnsViewBlueprint, Constants::TABLE_UI_COLUMNS, :ok, view: :entity_table_headers, root: :headers)
    end
  end
end
