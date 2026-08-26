#!/bin/bash
# Move to repository root
cd ..
# Checkout new branch
git checkout -b "dy_ticket_comp_build_$(date '+%Y%m%d_%H%M%S')"
COMPONENT_NAME="ticket"
readonly COMPONENT_NAME

NAMESPACE="helpdesk"
readonly NAMESPACE

COMPONENT_PATH="components/${COMPONENT_NAME}"
readonly COMPONENT_PATH

# Delete everything from component_path from previous run
rm -rf $COMPONENT_PATH
# Create helpdesk component
rails g custom_engine $COMPONENT_NAME --namespace $NAMESPACE

#---------------------------------Gemspec----------------------------------------------------------------
# Entering in component directory
cd ${COMPONENT_PATH} || exit
# Update gemspec
sed -i '' 's/4.2.11.1/4.2.11.3/; s/AuthorName/Mohamed Ibrahim/; s/firstname.lastname/mohamed.ibrahim/' "${COMPONENT_NAME}.gemspec"

#Delete isolate_namespace
sed -i '' '/isolate_namespace/d' "lib/${COMPONENT_NAME}/engine.rb"

# Exiting from component directory to repo root
cd ../..

#---------------------------------Models-----------------------------------------------------------------

APP_MODELS_PATH="app/models"
readonly APP_MODELS_PATH
COMPONENT_MODELS_PATH="${COMPONENT_PATH}/app/models"
readonly COMPONENT_MODELS_PATH

mkdir -p "${COMPONENT_MODELS_PATH}/helpdesk"

# Declare model files to be moved from $APP_MODELS_PATH
declare -a helpdesk_models=("ticket" "major_minor_ticket" "ticket_body" "ticket_state" "schema_less_ticket"
  "ticket_ms_value" "time_sheet" "reminder" "subscription" "ticket_personalised_columns_view"
  "ticket_additional_data" "ticket_field" "picklist_value" "nested_ticket_field" "section" "section_field"
  "section_picklist_value_mapping" "ticket_status" "ticket_source" "note" "note_body" "schema_less_note")

# Move files from $APP_MODELS_PATH to $COMPONENT_MODELS_PATH
for model in "${helpdesk_models[@]}"; do
  mv -v "${APP_MODELS_PATH}/helpdesk/${model}.rb" "${COMPONENT_MODELS_PATH}/helpdesk"
done
# Move concerned_with files for ticket
mv "${APP_MODELS_PATH}/helpdesk/ticket/" "${COMPONENT_MODELS_PATH}/helpdesk"
mv "${APP_MODELS_PATH}/helpdesk/note/" "${COMPONENT_MODELS_PATH}/helpdesk"

mkdir -p "${COMPONENT_MODELS_PATH}/catalog"
# requested item models
declare -a catalog_models=("requested_item" "requested_item_additional_value" "requested_item_ms_value"
"requested_item_value")

for model in "${catalog_models[@]}"; do
  mv -v "${APP_MODELS_PATH}/catalog/${model}.rb" "${COMPONENT_MODELS_PATH}/catalog"
done

# Move concerned_with files for requested item
mv "${APP_MODELS_PATH}/catalog/requested_item/" "${COMPONENT_MODELS_PATH}/catalog"

mkdir -p "${COMPONENT_MODELS_PATH}/itil"
mv -v "app/models/itil/ticket.rb" "${COMPONENT_MODELS_PATH}/itil"

mkdir -p "${COMPONENT_MODELS_PATH}/concerns"
mv -v "app/models/concerns/ticket_notification.rb" "${COMPONENT_MODELS_PATH}/concerns"

#---------------------------------V1 Controllers---------------------------------------------------------
echo "Moving ${COMPONENT_NAME} Controller Files"

## Controllers
APP_CONTROLLERS_PATH="app/controllers"
readonly APP_CONTROLLERS_PATH
COMPONENT_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers"
readonly COMPONENT_CONTROLLERS_PATH


# Declare controllers files to be moved from $APP_CONTROLLERS_PATH
declare -a helpdesk_controllers=("tickets" "conversations" "notes" "merge_tickets" "bulk_ticket_actions" "time_sheets"
"reminders" "subscriptions" "fd_tickets" "collab_tickets")
mkdir -p "${COMPONENT_CONTROLLERS_PATH}/helpdesk"
# Move files from $APP_CONTROLLERS_PATH to $COMPONENT_CONTROLLERS_PATH
for controller in "${helpdesk_controllers[@]}"; do
  mv -v "${APP_CONTROLLERS_PATH}/helpdesk/${controller}_controller.rb" "${COMPONENT_CONTROLLERS_PATH}/helpdesk"
done

declare -a catalog_controllers=("request_items")
mkdir -p "${COMPONENT_CONTROLLERS_PATH}/catalog"
for controller in "${catalog_controllers[@]}"; do
  mv -v "${APP_CONTROLLERS_PATH}/catalog/${controller}_controller.rb" "${COMPONENT_CONTROLLERS_PATH}/catalog"
done

declare -a itil_controllers=("tickets" "related_tickets" "ticket_templates")
mkdir -p "${COMPONENT_CONTROLLERS_PATH}/itil"
for controller in "${itil_controllers[@]}"; do
  mv -v "${APP_CONTROLLERS_PATH}/itil/${controller}_controller.rb" "${COMPONENT_CONTROLLERS_PATH}/itil"
done

mv -v "app/controllers/ticket_fields_controller.rb" "${COMPONENT_CONTROLLERS_PATH}"

mkdir -p "${COMPONENT_CONTROLLERS_PATH}/search"
mv -v "app/controllers/search/tickets_controller.rb" "${COMPONENT_CONTROLLERS_PATH}/search/"

mkdir -p "${COMPONENT_CONTROLLERS_PATH}/mobile"
mv -v "app/controllers/mobile/tickets_controller.rb" "${COMPONENT_CONTROLLERS_PATH}/mobile/"

mkdir -p "${COMPONENT_CONTROLLERS_PATH}/public"
mv -v "app/controllers/public/tickets_controller.rb" "${COMPONENT_CONTROLLERS_PATH}/public/"
mv -v "app/controllers/public/notes_controller.rb" "${COMPONENT_CONTROLLERS_PATH}/public/"

mkdir -p "${COMPONENT_CONTROLLERS_PATH}/search/v2/mobile"
mv -v "app/controllers/search/v2/tickets_controller.rb" "${COMPONENT_CONTROLLERS_PATH}/search/v2/"
mv -v "app/controllers/search/v2/mobile/merge_tickets_controller.rb" "${COMPONENT_CONTROLLERS_PATH}/search/v2/mobile/"

#---------------------------------Config-----------------------------------------------------------------
echo "Coping ${COMPONENT_NAME} Config file"
cp -v scripts/files/ticket/{routes.rb,privileges.rb} "${COMPONENT_PATH}/config"

#---------------------------------Views------------------------------------------------------------------

# Move ticket erb files
# Note: This could be done before replacing named path, but partials are rendered from main app controllers.
echo "Moving erb views to helpdesk component"

mkdir -p "${COMPONENT_PATH}/app/views/helpdesk"
mv -v "app/views/helpdesk/tickets" "${COMPONENT_PATH}/app/views/helpdesk"
mv -v "app/views/helpdesk/notes" "${COMPONENT_PATH}/app/views/helpdesk"
mv -v "app/views/helpdesk/time_sheets" "${COMPONENT_PATH}/app/views/helpdesk"
mv -v "app/views/helpdesk/fd_tickets" "${COMPONENT_PATH}/app/views/helpdesk"
mv -v "app/views/helpdesk/reminders" "${COMPONENT_PATH}/app/views/helpdesk"
mv -v "app/views/helpdesk/subscriptions" "${COMPONENT_PATH}/app/views/helpdesk"
mv -v "app/views/ticket_fields" "${COMPONENT_PATH}/app/views/ticket_fields"

mkdir -p "${COMPONENT_PATH}/app/views/catalog"
mv -v "app/views/catalog/request_items" "${COMPONENT_PATH}/app/views/catalog"

mkdir -p "${COMPONENT_PATH}/app/views/itil"
mv -v "app/views/itil/ticket_templates" "${COMPONENT_PATH}/app/views/itil"

mkdir -p "${COMPONENT_PATH}/app/views/public"
mv -v "app/views/public/tickets" "${COMPONENT_PATH}/app/views/public/tickets"

#---------------------------------Application Controller-------------------------------------------------
echo "Processing ${COMPONENT_NAME} application_controller"

COMPONENT_API_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/ticket"
readonly COMPONENT_API_CONTROLLERS_PATH
mkdir -p "${COMPONENT_API_CONTROLLERS_PATH}"

#Move helpdesk/ticket/application_controller to helpdesk/application_controller
mv -v "${COMPONENT_CONTROLLERS_PATH}/helpdesk/ticket/application_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
#Set namespace as 'Helpdesk' for 'ApplicationController'
sed -i '' 's/module Helpdesk::Ticket/module Ticket/;' "${COMPONENT_API_CONTROLLERS_PATH}/application_controller.rb"

#---------------------------------API-Controllers--------------------------------------------------------
declare -a api_controllers=("tickets" "conversations" "related_tickets" "merge_tickets" "ticket_filters"
"bulk_ticket_actions" "ticket_subscriptions" "ticket_attachments" "time_entries" "requested_items" "ticket_statuses"
"ticket_field_suggester")

for file in "${api_controllers[@]}"; do
  mv -v "api/app/controllers/${file}_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
  sed -i '' 's/ApiApplicationController/Ticket::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/${file}_controller.rb"
done

mv api/app/controllers/ticket/* "${COMPONENT_API_CONTROLLERS_PATH}"
sed -i '' 's/ApiApplicationController/Ticket::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/changes_controller.rb"
sed -i '' 's/ApiApplicationController/Ticket::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/problems_controller.rb"
sed -i '' 's/ApiApplicationController/Ticket::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/purchase_orders_controller.rb"

mv "api/app/controllers/itil/api_ticket_tasks_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/tasks_controller.rb"
sed -i '' 's/Itil::ApiTicketTasksController/Ticket::TasksController/;' "${COMPONENT_API_CONTROLLERS_PATH}/tasks_controller.rb"
sed -i '' 's/ApiApplicationController/Ticket::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/tasks_controller.rb"
sed -i '' 's/api_ticket_task/task/;' "${COMPONENT_API_CONTROLLERS_PATH}/tasks_controller.rb"

mv "api/app/controllers/itil/ticket_task_fields_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/ticket_task_fields_controller.rb"
sed -i '' 's/Itil::TicketTaskFieldsController/Ticket::TicketTaskFieldsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/ticket_task_fields_controller.rb"
sed -i '' 's/ApiApplicationController/Ticket::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/ticket_task_fields_controller.rb"

mv "api/app/controllers/ticket_personalised_columns_views_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/personalised_columns_views_controller.rb"
sed -i '' 's/TicketPersonalisedColumnsViewsController/Ticket::PersonalisedColumnsViewsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/personalised_columns_views_controller.rb"

mv "api/app/controllers/api_ticket_fields_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/ticket_fields_controller.rb"
sed -i '' 's/ApiTicketFieldsController/Ticket::TicketFieldsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/ticket_fields_controller.rb"
sed -i '' 's/ApiApplicationController/Ticket::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/ticket_fields_controller.rb"

mv "api/app/controllers/catalog/api_request_items_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/request_items_controller.rb"
sed -i '' 's/Catalog::ApiRequestItemsController/Ticket::RequestItemsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/request_items_controller.rb"
sed -i '' 's/ApiApplicationController/Ticket::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/request_items_controller.rb"


#Add Ticket module to API controllers
sed -i '' 's/TicketsController/Ticket::TicketsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/tickets_controller.rb"
sed -i '' 's/ConversationsController/Ticket::ConversationsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/conversations_controller.rb"
sed -i '' 's/RelatedTicketsController/Ticket::RelatedTicketsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/related_tickets_controller.rb"
sed -i '' 's/MergeTicketsController/Ticket::MergeTicketsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/merge_tickets_controller.rb"
sed -i '' 's/TicketFiltersController/Ticket::TicketFiltersController/;' "${COMPONENT_API_CONTROLLERS_PATH}/ticket_filters_controller.rb"
sed -i '' 's/BulkTicketActionsController/Ticket::BulkTicketActionsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/bulk_ticket_actions_controller.rb"
sed -i '' 's/TicketSubscriptionsController/Ticket::TicketSubscriptionsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/ticket_subscriptions_controller.rb"
sed -i '' 's/TicketAttachmentsController/Ticket::TicketAttachmentsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/ticket_attachments_controller.rb"
sed -i '' 's/TimeEntriesController/Ticket::TimeEntriesController/;' "${COMPONENT_API_CONTROLLERS_PATH}/time_entries_controller.rb"
sed -i '' 's/RequestedItemsController/Ticket::RequestedItemsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/requested_items_controller.rb"
sed -i '' 's/TicketFieldSuggesterController/Ticket::TicketFieldSuggesterController/;' "${COMPONENT_API_CONTROLLERS_PATH}/ticket_field_suggester_controller.rb"
sed -i '' 's/TicketStatusesController/Ticket::TicketStatusesController/;' "${COMPONENT_API_CONTROLLERS_PATH}/ticket_statuses_controller.rb"

# Update controller References
sed -i '' 's/< ::TicketsController/< ::Ticket::TicketsController/;' "api/app/controllers/channel/tickets_controller.rb"
sed -i '' 's/< ::TicketsController/< ::Ticket::TicketsController/;' "api/app/controllers/channel/migration/tickets_controller.rb"
sed -i '' 's/< ::TicketsController/< ::Ticket::TicketsController/;' "api/app/controllers/channel/phone/recent_tickets_controller.rb"
sed -i '' 's/< ::TicketsController/< ::Ticket::TicketsController/;' "api/app/controllers/channel/service_bot/tickets_controller.rb"
sed -i '' 's/< ::TicketsController/< ::Ticket::TicketsController/;' "api/app/controllers/channel/internal/ocs/tickets_controller.rb"

sed -i '' 's/< TicketFiltersController/< Ticket::TicketFiltersController/;' "components/change/app/controllers/change/change_filters_controller.rb"

sed -i '' 's/< ::ConversationsController/< ::Ticket::ConversationsController/;' "api/app/controllers/channel/conversations_controller.rb"
sed -i '' 's/< ::ConversationsController/< ::Ticket::ConversationsController/;' "api/app/controllers/channel/freshdesk/conversations_controller.rb"

sed -i '' 's/< Catalog::ApiRequestItemsController/< ::Ticket::RequestItemsController/;' "api/app/controllers/channel/service_catalog/request_items_controller.rb"

COMPONENT_SEARCH_CONTROLLERS_PATH="${COMPONENT_API_CONTROLLERS_PATH}/search"
mkdir -p "${COMPONENT_SEARCH_CONTROLLERS_PATH}"

mv -v "api/app/controllers/api_search/tickets_controller.rb" "${COMPONENT_SEARCH_CONTROLLERS_PATH}"
sed -i '' 's/module ApiSearch/module Ticket::Search/;' "${COMPONENT_SEARCH_CONTROLLERS_PATH}/tickets_controller.rb"
sed -i '' 's/< SearchController/< ApiSearch::SearchController/;' "${COMPONENT_SEARCH_CONTROLLERS_PATH}/tickets_controller.rb"

mv -v "api/app/controllers/api_search/tickets_global_search_controller.rb" "${COMPONENT_SEARCH_CONTROLLERS_PATH}"
sed -i '' 's/module ApiSearch/module Ticket::Search/;' "${COMPONENT_SEARCH_CONTROLLERS_PATH}/tickets_global_search_controller.rb"
sed -i '' 's/< SearchController/< ApiSearch::SearchController/;' "${COMPONENT_SEARCH_CONTROLLERS_PATH}/tickets_global_search_controller.rb"


COMPONENT_CHANNEL_CONTROLLERS_PATH="${COMPONENT_API_CONTROLLERS_PATH}/channel"

mkdir -p "${COMPONENT_CHANNEL_CONTROLLERS_PATH}"
mv -v "api/app/controllers/channel/tickets_controller.rb" "${COMPONENT_CHANNEL_CONTROLLERS_PATH}"
sed -i '' 's/module Channel/module Ticket::Channel/;' "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/tickets_controller.rb"

mv -v "api/app/controllers/channel/ticket_fields_controller.rb" "${COMPONENT_CHANNEL_CONTROLLERS_PATH}"
sed -i '' 's/class Channel/class Ticket::Channel/;' "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/ticket_fields_controller.rb"
sed -i '' 's/ApiApplicationController/Ticket::ApplicationController/;' "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/ticket_fields_controller.rb"

mkdir -p "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/migration"
mv -v "api/app/controllers/channel/migration/tickets_controller.rb" "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/migration"
sed -i '' 's/module Channel/module Ticket::Channel/;' "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/migration/tickets_controller.rb"

mkdir -p "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/phone"
mv -v "api/app/controllers/channel/phone/recent_tickets_controller.rb" "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/phone"
sed -i '' 's/module Channel/module Ticket::Channel/;' "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/phone/recent_tickets_controller.rb"

mkdir -p "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/service_bot"
mv -v "api/app/controllers/channel/service_bot/tickets_controller.rb" "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/service_bot"
sed -i '' 's/class Channel/class Ticket::Channel/;' "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/service_bot/tickets_controller.rb"

mkdir -p "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/internal/ocs"
mv -v "api/app/controllers/channel/internal/ocs/tickets_controller.rb" "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/internal/ocs"
sed -i '' 's/class Channel::Internal::Ocs::TicketsController/class Ticket::Channel::Internal::Ocs::TicketsController/;' "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/internal/ocs/tickets_controller.rb"

mkdir -p "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/freshdesk"
mv -v "api/app/controllers/channel/freshdesk/tickets_controller.rb" "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/freshdesk"
sed -i '' 's/Channel::Freshdesk::TicketsController/Ticket::Channel::Freshdesk::TicketsController/;' "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/freshdesk/tickets_controller.rb"
sed -i '' 's/Channel::TicketsController/Ticket::Channel::TicketsController/;' "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/freshdesk/tickets_controller.rb"

mkdir -p "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/service_catalog"
mv -v "api/app/controllers/channel/service_catalog/request_items_controller.rb" "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/service_catalog"
sed -i '' 's/class Channel/class Ticket::Channel/;' "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/service_catalog/request_items_controller.rb"

mv -v "api/app/controllers/channel/conversations_controller.rb" "${COMPONENT_CHANNEL_CONTROLLERS_PATH}"
sed -i '' 's/class Channel/class Ticket::Channel/;' "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/conversations_controller.rb"

mv -v "api/app/controllers/channel/freshdesk/conversations_controller.rb" "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/freshdesk"
sed -i '' 's/class Channel/class Ticket::Channel/;' "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/freshdesk/conversations_controller.rb"

#Override controller_path for tickets_controller
sed -i '' '/[[:<:]]private[[:>:]]/ a\
  \
  \    def render_201_with_location(template_name: "#{controller_path}/#{action_name}", location_url: "ticket_#{nscname}_url", item_id: @item.id)\
  \      super(template_name: template_name, location_url: location_url, item_id: item_id)\
  \    end\
  \
  \    def render_view(blueprint, data, status = 200, options = {}, send_location = false)\
  \      @response_data = blueprint.render_as_hash(data, options)\
  \      if send_location\
  \        render "/response", location: send("ticket_#{nscname}_url", @item.id), status: status\
  \      else\
  \        render "/response", status: status\
  \      end\
  \    end
  ' "${COMPONENT_API_CONTROLLERS_PATH}/application_controller.rb"

sed -i '' '/[[:<:]]ApiApplicationController[[:>:]]/ a\
  \  include Ticket::Engine.routes.url_helpers\
  \  include Rails.application.routes.url_helpers
  ' "${COMPONENT_API_CONTROLLERS_PATH}/application_controller.rb"

sed -i '' '/def decorator_options/ i\
  \    def self.decorator_name\
  \      "TicketDecorator".constantize\
  \    end\
  \
  ' "${COMPONENT_SEARCH_CONTROLLERS_PATH}/tickets_controller.rb"

sed -i '' '/def decorate_objects/ i\
  \    def self.decorator_name\
  \      "TicketDecorator".constantize\
  \    end\
  \
  ' "${COMPONENT_API_CONTROLLERS_PATH}/tickets_controller.rb"

#Override controller_path for tickets_controller
sed -i '' '/[[:<:]]private[[:>:]]/ a\
  \
  \  def nscname\
  \    "ticket"\
  \  end
  ' "${COMPONENT_API_CONTROLLERS_PATH}/tickets_controller.rb"

#Override controller_path for conversations_controller
sed -i '' '/def blueprint/ i\
  \    def nscname\
  \      "conversation"\
  \    end\
  \
  ' "${COMPONENT_API_CONTROLLERS_PATH}/conversations_controller.rb"

#Override controller_path for related_tickets_controller
sed -i '' '/[[:<:]]private[[:>:]]/ a\
  \
  \  def nscname\
  \    "related_ticket"\
  \  end
  ' "${COMPONENT_API_CONTROLLERS_PATH}/related_tickets_controller.rb"

#Override controller_path for merge_tickets_controller
sed -i '' '/[[:<:]]private[[:>:]]/ a\
  \
  \  def nscname\
  \    "merge_ticket"\
  \  end
  ' "${COMPONENT_API_CONTROLLERS_PATH}/merge_tickets_controller.rb"

#Override controller_path for ticket_filters_controller
sed -i '' '/[[:<:]]private[[:>:]]/ a\
  \
  \  def nscname\
  \    "ticket_filter"\
  \  end
  ' "${COMPONENT_API_CONTROLLERS_PATH}/ticket_filters_controller.rb"

#Override controller_path for bulk_ticket_actions_controller
sed -i '' '/[[:<:]]private[[:>:]]/ a\
  \
  \  def nscname\
  \    "bulk_ticket_action"\
  \  end
  ' "${COMPONENT_API_CONTROLLERS_PATH}/bulk_ticket_actions_controller.rb"

sed -i '' 's/class Channel/class Ticket::Channel/;' "${COMPONENT_CHANNEL_CONTROLLERS_PATH}/freshdesk/conversations_controller.rb"

#---------------------------------Blueprints-------------------------------------------------------------

COMPONENT_BLUEPRINT_PATH="${COMPONENT_PATH}/app/blueprints/ticket"
readonly COMPONENT_BLUEPRINT_PATH
mkdir -p "${COMPONENT_BLUEPRINT_PATH}"

declare -a blueprints=("ticket" "note" "ticket_filter" "ticket_field" "picklist_value" "nested_ticket_field"
  "section" "ticket_source" "ticket_status" "ticket_states" "ticket_subscription")

for blueprint in "${blueprints[@]}"; do
  mv -v "app/blueprints/helpdesk/${blueprint}_blueprint.rb" "${COMPONENT_BLUEPRINT_PATH}"
  sed -i '' 's/class Helpdesk/class Ticket/;' "${COMPONENT_BLUEPRINT_PATH}/${blueprint}_blueprint.rb"
done

mv -v "app/blueprints/catalog/requested_item_blueprint.rb" "${COMPONENT_BLUEPRINT_PATH}"
sed -i '' 's/class Helpdesk/class Ticket/;' "${COMPONENT_BLUEPRINT_PATH}/requested_item_blueprint.rb"

# *.json.api

COMPONENT_JSON_VIEW_PATH="${COMPONENT_PATH}/app/views/ticket"
readonly COMPONENT_JSON_VIEW_PATH
mkdir -p "${COMPONENT_JSON_VIEW_PATH}"

declare -a json_views=("tickets" "conversations" "time_entries")
for view in "${json_views[@]}"; do
  mv -v "api/app/views/${view}" $COMPONENT_JSON_VIEW_PATH
done

mv api/app/views/api_ticket_fields "${COMPONENT_JSON_VIEW_PATH}/ticket_fields"
mv api/app/views/api_search "${COMPONENT_JSON_VIEW_PATH}/search"
mkdir -p "${COMPONENT_JSON_VIEW_PATH}/channel"
mv api/app/views/channel/conversations "${COMPONENT_JSON_VIEW_PATH}/channel/conversations"
mv api/app/views/channel/service_bot "${COMPONENT_JSON_VIEW_PATH}/channel/service_bot"

#---------------------------------Workers----------------------------------------------------------
COMPONENT_WORKER_PATH="${COMPONENT_PATH}/app/workers/ticket"
readonly COMPONENT_WORKER_PATH
mkdir -p "${COMPONENT_WORKER_PATH}"

declare -a workers=("bulk_ticket_actions" "merge_tickets" "restore_all_spam_tickets" "ticket_bulk_closure" "ticket_mapping_worker" "ticket_sla_update" "update_ticket_field_values_sidekiq" "update_ticket_states_sidekiq")

for worker in "${workers[@]}"; do
  cp -v "app/workers/${worker}.rb" "${COMPONENT_WORKER_PATH}"
#  sed -i '' 's/class /class Ticket::/;' "${COMPONENT_WORKER_PATH}/${worker}.rb"
done

#---------------------------------Lib-constants----------------------------------------------------------
COMPONENT_LIB_PATH="${COMPONENT_PATH}/lib/ticket"
readonly COMPONENT_LIB_PATH

COMPONENT_API_CONCERNS_PATH="${COMPONENT_PATH}/app/controllers/concerns/ticket"
readonly COMPONENT_API_CONCERNS_PATH
mkdir -p $COMPONENT_API_CONCERNS_PATH

mv api/app/constants/ticket/* "${COMPONENT_LIB_PATH}"
mv -v "lib/api_ticket_helper.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/helpdesk/merge_ticket_actions.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/helpdesk/ticket_filter_methods.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/tickets_filter.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/helpdesk/adjacent_tickets.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/helpdesk/ticket_actions.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/helpdesk/ticket_list_methods.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/helpdesk/ticket_private_api_methods.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/helpdesk/ticket_common_methods.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/helpdesk/ticket_activities.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/helpdesk/ticket_custom_fields.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/helpdesk/ticket_model_extension.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/helpdesk/ticket_notifications.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/helpdesk/ticket_params_whitelisting.rb" "${COMPONENT_LIB_PATH}"
mv "api/lib/api_associated_assets_helper.rb" "${COMPONENT_LIB_PATH}/associated_assets_helper.rb"
mv -v "lib/helpdesk/activities.rb" "${COMPONENT_LIB_PATH}"
mv -v "api/app/constants/api_ticket_constants.rb" "${COMPONENT_LIB_PATH}"
mv -v "api/app/constants/conversation_constants.rb" "${COMPONENT_LIB_PATH}"
mv -v "api/lib/tickets_validation_helper.rb" "${COMPONENT_LIB_PATH}"
mv -v "api/app/constants/ticket_filter_constants.rb" "${COMPONENT_LIB_PATH}"
mv -v "api/lib/ticket_filter_query_hash.rb" "${COMPONENT_LIB_PATH}"
mv -v "api/lib/migration_date_val_concern.rb" "${COMPONENT_LIB_PATH}"

mv api/lib/ticket/* "${COMPONENT_LIB_PATH}"
mv "lib/ticket_closure_rules_util.rb" "${COMPONENT_LIB_PATH}/closure_rules_util.rb"
mv "api/lib/ticket_query_hash_validation_helper.rb" "${COMPONENT_LIB_PATH}/query_hash_validation_helper.rb"
mv "api/lib/ticket_table_view_methods.rb" "${COMPONENT_LIB_PATH}/table_view_methods.rb"
mv "lib/collaboration/ticket.rb" "${COMPONENT_LIB_PATH}/collaboration.rb"

mv -v "api/app/controllers/concerns/ticket_concern.rb" "${COMPONENT_API_CONCERNS_PATH}"
mv -v "api/app/controllers/concerns/quick_updates_concern.rb" "${COMPONENT_API_CONCERNS_PATH}"

mv -v "lib/helpdesk/tickets_helper_methods.rb" "${COMPONENT_LIB_PATH}"

mkdir -p "${COMPONENT_LIB_PATH}/ticket_field/"
mv "lib/cache/memcache/helpdesk/ticket_field.rb" "${COMPONENT_LIB_PATH}/ticket_field/memcache.rb"
mv "lib/helpdesk/ticketfields/controller_methods.rb" "${COMPONENT_LIB_PATH}/ticket_field/controller_methods.rb"
mv "lib/helpdesk/ticketfields/ticket_status.rb" "${COMPONENT_LIB_PATH}/ticket_field/ticket_status.rb"
mv "lib/helpdesk/ticketfields/ticket_source.rb" "${COMPONENT_LIB_PATH}/ticket_field/ticket_source.rb"

mkdir -p "${COMPONENT_LIB_PATH}/mobile/"
mv "lib/mobile/controllers/ticket.rb" "${COMPONENT_LIB_PATH}/mobile/controllers.rb"
#Mobile::Actions.const_get meta is present in lib/mobile/itil_helper.rb
#mv "lib/mobile/actions/ticket.rb" "${COMPONENT_LIB_PATH}/mobile/actions.rb"

# Drops
COMPONENT_DROP_PATH="${COMPONENT_PATH}/app/drops/ticket"
readonly COMPONENT_DROP_PATH
mkdir -p "${COMPONENT_DROP_PATH}"

mv -v "app/drops/helpdesk/ticket_drop.rb" "${COMPONENT_DROP_PATH}"

# Validations
COMPONENT_VALIDATIONS_PATH="${COMPONENT_PATH}/app/validations/ticket"
readonly COMPONENT_VALIDATIONS_PATH
mkdir -p $COMPONENT_VALIDATIONS_PATH

mv api/app/validations/ticket/* "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/ticket_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/bulk_ticket_updates_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/bulk_ticket_actions_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/custom_ticket_filter_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/merge_tickets_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/ticket_filter_query_hash_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/ticket_filter_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/ticket_export_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/conversation_filter_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/conversation_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/ticket_field_choice_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/ticket_quick_update_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/ticket_subscription_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/migration_ticket_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"
mv -v "api/app/validations/related_ticket_validation.rb" "${COMPONENT_VALIDATIONS_PATH}"

mkdir -p "${COMPONENT_VALIDATIONS_PATH}/freshdesk"
mv -v "api/app/validations/freshdesk/ticket_validation.rb" "${COMPONENT_VALIDATIONS_PATH}/freshdesk"

# Helpers
COMPONENT_HELPER_PATH="${COMPONENT_PATH}/app/helpers"
readonly COMPONENT_HELPER_PATH
mkdir -p "${COMPONENT_HELPER_PATH}/ticket"
mkdir -p "${COMPONENT_HELPER_PATH}/helpdesk"
mkdir -p "${COMPONENT_HELPER_PATH}/itil"

mv -v "app/helpers/helpdesk/tickets_helper.rb" "${COMPONENT_HELPER_PATH}/helpdesk"
mv -v "app/helpers/helpdesk/notes_helper.rb" "${COMPONENT_HELPER_PATH}/helpdesk"
mv -v "app/helpers/helpdesk/conversations_helper.rb" "${COMPONENT_HELPER_PATH}/helpdesk"
mv -v "app/helpers/helpdesk/time_sheets_helper.rb" "${COMPONENT_HELPER_PATH}/helpdesk"

mv -v "app/helpers/itil/tickets_helper.rb" "${COMPONENT_HELPER_PATH}/itil"

mv "app/helpers/path_helper/ticket.rb" "${COMPONENT_HELPER_PATH}/ticket/path_helper.rb"
mv "app/helpers/ticket_fields_helper.rb" "${COMPONENT_HELPER_PATH}/ticket/ticket_fields_helper.rb"


# Delegators
COMPONENT_DELEGATORS_PATH="${COMPONENT_PATH}/app/delegators/ticket"
readonly COMPONENT_DELEGATORS_PATH
mkdir -p $COMPONENT_DELEGATORS_PATH

mv api/app/delegators/ticket/* "${COMPONENT_DELEGATORS_PATH}"
mv -v "api/app/delegators/ticket_delegator.rb" "${COMPONENT_DELEGATORS_PATH}"
mv -v "api/app/delegators/ticket_delegator_helper.rb" "${COMPONENT_DELEGATORS_PATH}"
mv -v "api/app/delegators/bulk_ticket_actions_delegator.rb" "${COMPONENT_DELEGATORS_PATH}"
mv -v "api/app/delegators/ticket_export_delegator.rb" "${COMPONENT_DELEGATORS_PATH}"
mv -v "api/app/delegators/ticket_quick_update_delegator.rb" "${COMPONENT_DELEGATORS_PATH}"
mv -v "api/app/delegators/merge_tickets_delegator.rb" "${COMPONENT_DELEGATORS_PATH}"
mv -v "api/app/delegators/related_ticket_delegator.rb" "${COMPONENT_DELEGATORS_PATH}"
mv -v "api/app/delegators/ticket_subscription_delegator.rb" "${COMPONENT_DELEGATORS_PATH}"

# Decorators
COMPONENT_DECORATORS_PATH="${COMPONENT_PATH}/app/decorators/ticket"
readonly COMPONENT_DECORATORS_PATH
mkdir -p $COMPONENT_DECORATORS_PATH

mv -v "api/app/decorators/ticket_decorator.rb" "${COMPONENT_DECORATORS_PATH}"
mv -v "api/app/decorators/ticket_field_decorator.rb" "${COMPONENT_DECORATORS_PATH}"
mv -v "api/app/decorators/conversation_decorator.rb" "${COMPONENT_DECORATORS_PATH}"
mv -v "api/app/decorators/time_entry_decorator.rb" "${COMPONENT_DECORATORS_PATH}"

#Services
COMPONENT_SERVICE_PATH="${COMPONENT_PATH}/app/services/ticket"
mkdir -p "${COMPONENT_SERVICE_PATH}"

mv app/services/ticket/* "${COMPONENT_SERVICE_PATH}"


declare -a directories=("db" "config" "security" "api" "app" "lib" "spec" "test" "components")
for directory in "${directories[@]}"; do
  echo "Replacing lib names in ${directory}"

  grep --include=\*.rb -rlw "ApiTicketHelper" "$directory" | xargs sed -i '' "s;[[:<:]]ApiTicketHelper[[:>:]];Ticket::ApiTicketHelper;g"
  grep --include=\*.rb -rlw "Helpdesk::MergeTicketActions" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::MergeTicketActions[[:>:]];Ticket::MergeTicketActions;g"
  grep --include=\*.rb -rlw "Helpdesk::TicketFilterMethods" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketFilterMethods[[:>:]];Ticket::TicketFilterMethods;g"

  grep --include=\*.{json,ignore} -rlw "TicketsFilter" "$directory" | xargs sed -i '' "s;[[:<:]]TicketsFilter[[:>:]];Ticket::TicketsFilter;g"
  grep --include=\*.{rb,erb} -rlw "TicketsFilter" "$directory" | xargs sed -i '' "s;[[:<:]]TicketsFilter[[:>:]];::Ticket::TicketsFilter;g"
  grep --include=\*.rb -rlw "module ::Ticket::TicketsFilter" "$directory" | xargs sed -i '' "s;[[:<:]]module ::Ticket::TicketsFilter[[:>:]];module Ticket::TicketsFilter;g"

  grep --include=\*.{rb,json} -rlw "Helpdesk::AdjacentTickets" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::AdjacentTickets[[:>:]];Ticket::AdjacentTickets;g"
  grep --include=\*.rb -rlw "Helpdesk::TicketActions" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketActions[[:>:]];Ticket::TicketActions;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketActivities" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketActivities[[:>:]];Ticket::TicketActivities;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketActivities" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketActivities[[:>:]];class Ticket::TicketActivities;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketCustomFields" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketCustomFields[[:>:]];Ticket::TicketCustomFields;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketCustomFields" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketCustomFields[[:>:]];class Ticket::TicketCustomFields;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketModelExtension" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketModelExtension[[:>:]];Ticket::TicketModelExtension;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketModelExtension" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketModelExtension[[:>:]];class Ticket::TicketModelExtension;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketNotifications" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketNotifications[[:>:]];Ticket::TicketNotifications;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketNotifications" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketNotifications[[:>:]];class Ticket::TicketNotifications;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketParamsWhitelisting" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketParamsWhitelisting[[:>:]];Ticket::TicketParamsWhitelisting;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketParamsWhitelisting" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketParamsWhitelisting[[:>:]];class Ticket::TicketParamsWhitelisting;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketListMethods" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketListMethods[[:>:]];::Ticket::TicketListMethods;g"
  grep --include=\*.rb -rlw "module ::Ticket::TicketListMethods" "$directory" | xargs sed -i '' "s;[[:<:]]module ::Ticket::TicketListMethods[[:>:]];module Ticket::TicketListMethods;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketCommonMethods" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketCommonMethods[[:>:]];::Ticket::TicketCommonMethods;g"
  grep --include=\*.rb -rlw "module ::Ticket::TicketCommonMethods" "$directory" | xargs sed -i '' "s;[[:<:]]module ::Ticket::TicketCommonMethods[[:>:]];module Ticket::TicketCommonMethods;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketPrivateApiMethods" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketPrivateApiMethods[[:>:]];Ticket::TicketPrivateApiMethods;g"
  grep --include=\*.rb -rlw "ApiAssociatedAssetsHelper" "$directory" | xargs sed -i '' "s;[[:<:]]ApiAssociatedAssetsHelper[[:>:]];Ticket::AssociatedAssetsHelper;g"
  grep --include=\*.rb -rlw "Helpdesk::Activities" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::Activities[[:>:]];Ticket::Activities;g"
  grep --include=\*.rb -rlw "TicketFilterConstants" "$directory" | xargs sed -i '' "s;[[:<:]]TicketFilterConstants[[:>:]];Ticket::TicketFilterConstants;g"
  grep --include=\*.rb -rlw "ConversationConstants" "$directory" | xargs sed -i '' "s;[[:<:]]ConversationConstants[[:>:]];Ticket::ConversationConstants;g"

  grep --include=\*.{rb,erb} -rlw "TicketClosureRulesUtil" "$directory" | xargs sed -i '' "s;[[:<:]]TicketClosureRulesUtil[[:>:]];Ticket::ClosureRulesUtil;g"
  grep --include=\*.rb -rlw "TicketQueryHashValidationHelper" "$directory" | xargs sed -i '' "s;[[:<:]]TicketQueryHashValidationHelper[[:>:]];Ticket::QueryHashValidationHelper;g"
  grep --include=\*.rb -rlw "TicketTableViewMethods" "$directory" | xargs sed -i '' "s;[[:<:]]TicketTableViewMethods[[:>:]];Ticket::TableViewMethods;g"
  grep --include=\*.{rb,erb} -rlw "Collaboration::Ticket" "$directory" | xargs sed -i '' "s;[[:<:]]Collaboration::Ticket[[:>:]];Ticket::Collaboration;g"

  grep --include=\*.rb -rlw "ApiTicketConstants" "$directory" | xargs sed -i '' "s;[[:<:]]ApiTicketConstants[[:>:]];::Ticket::ApiTicketConstants;g"
  grep --include=\*.rb -rlw "module ::Ticket::ApiTicketConstants" "$directory" | xargs sed -i '' "s;[[:<:]]module ::Ticket::ApiTicketConstants[[:>:]];module Ticket::ApiTicketConstants;g"

  grep --include=\*.rb -rlw "TicketFilterQueryHash" "$directory" | xargs sed -i '' "s;[[:<:]]TicketFilterQueryHash[[:>:]];::Ticket::TicketFilterQueryHash;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketFilterQueryHash" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketFilterQueryHash[[:>:]];class Ticket::TicketFilterQueryHash;g"

  grep --include=\*.rb -rlw "TicketValidation" "$directory" | xargs sed -i '' "s;[[:<:]]TicketValidation[[:>:]];::Ticket::TicketValidation;g"
  grep --include=\*.rb -rlw "::::Ticket::TicketValidation" "$directory" | xargs sed -i '' "s;< ::::Ticket::TicketValidation;< ::Ticket::TicketValidation;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketValidation" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketValidation[[:>:]];class Ticket::TicketValidation;g"
  grep --include=\*.rb -rlw "Freshdesk::::Ticket::TicketValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Freshdesk::::Ticket::TicketValidation[[:>:]];Freshdesk::TicketValidation;g"
  grep --include=\*.rb -rlw "ServiceBot::::Ticket::TicketValidation" "$directory" | xargs sed -i '' "s;[[:<:]]ServiceBot::::Ticket::TicketValidation[[:>:]];ServiceBot::TicketValidation;g"

  grep --include=\*.rb -rlw "BulkTicketActionsValidation" "$directory" | xargs sed -i '' "s;[[:<:]]BulkTicketActionsValidation[[:>:]];::Ticket::BulkTicketActionsValidation;g"
  grep --include=\*.rb -rlw "BulkTicketActionsValidation" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::BulkTicketActionsValidation[[:>:]];class Ticket::BulkTicketActionsValidation;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketsHelperMethods" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketsHelperMethods[[:>:]];::Ticket::TicketsHelperMethods;g"
  grep --include=\*.rb -rlw "Ticket::TicketsHelperMethods" "$directory" | xargs sed -i '' "s;[[:<:]]module ::Ticket::TicketsHelperMethods[[:>:]];module Ticket::TicketsHelperMethods;g"

  grep --include=\*.rb -rlw "Cache::Memcache::Helpdesk::TicketField" "$directory" | xargs sed -i '' "s;[[:<:]]Cache::Memcache::Helpdesk::TicketField[[:>:]];::Ticket::TicketField::Memcache;g"
  grep --include=\*.rb -rlw "Ticket::TicketField::Memcache" "$directory" | xargs sed -i '' "s;[[:<:]]module ::Ticket::TicketField::Memcache[[:>:]];module Ticket::TicketField::Memcache;g"

  grep --include=\*.rb -rlw "Helpdesk::Ticketfields::ControllerMethods" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::Ticketfields::ControllerMethods[[:>:]];::Ticket::TicketField::ControllerMethods;g"
  grep --include=\*.{ignore,json} -rlw "Helpdesk::Ticketfields::ControllerMethods" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::Ticketfields::ControllerMethods[[:>:]];Ticket::TicketField::ControllerMethods;g"
  grep --include=\*.rb -rlw "Ticket::TicketField::ControllerMethods" "$directory" | xargs sed -i '' "s;[[:<:]]module ::Ticket::TicketField::ControllerMethods[[:>:]];module Ticket::TicketField::ControllerMethods;g"

  grep --include=\*.{rb,erb,json} -rlw "Helpdesk::Ticketfields::TicketStatus" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::Ticketfields::TicketStatus[[:>:]];::Ticket::TicketField::TicketStatus;g"
  grep --include=\*.rb -rlw "Ticket::TicketField::TicketStatus" "$directory" | xargs sed -i '' "s;[[:<:]]module ::Ticket::TicketField::TicketStatus[[:>:]];module Ticket::TicketField::TicketStatus;g"

  grep --include=\*.rb -rlw "Helpdesk::Ticketfields::TicketSource" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::Ticketfields::TicketSource[[:>:]];::Ticket::TicketField::TicketSource;g"
  grep --include=\*.rb -rlw "Ticket::TicketField::TicketSource" "$directory" | xargs sed -i '' "s;[[:<:]]module ::Ticket::TicketField::TicketSource[[:>:]];module Ticket::TicketField::TicketSource;g"

#  grep --include=\*.rb -rlw "Mobile::Actions::Ticket" "$directory" | xargs sed -i '' "s;[[:<:]]Mobile::Actions::Ticket[[:>:]];::Ticket::Mobile::Actions;g"
#  grep --include=\*.rb -rlw "Ticket::Mobile::Actions" "$directory" | xargs sed -i '' "s;[[:<:]]module ::Ticket::Mobile::Actions[[:>:]];module Ticket::Mobile::Actions;g"

  grep --include=\*.rb -rlw "Mobile::Controllers::Ticket" "$directory" | xargs sed -i '' "s;[[:<:]]Mobile::Controllers::Ticket[[:>:]];::Ticket::Mobile::Controllers;g"
  grep --include=\*.rb -rlw "Ticket::Mobile::Controllers" "$directory" | xargs sed -i '' "s;[[:<:]]module ::Ticket::Mobile::Controllers[[:>:]];module Ticket::Mobile::Controllers;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketDrop" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketDrop[[:>:]];::Ticket::TicketDrop;g"
  grep --include=\*.rb -rlw "Ticket::TicketDrop" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketDrop[[:>:]];class Ticket::TicketDrop;g"

  grep --include=\*.rb -rlw "TicketsValidationHelper" "$directory" | xargs sed -i '' "s;[[:<:]]TicketsValidationHelper[[:>:]];::Ticket::TicketsValidationHelper;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketsValidationHelper" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketsValidationHelper[[:>:]];class Ticket::TicketsValidationHelper;g"

  grep --include=\*.rb -rlw "CustomTicketFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]CustomTicketFilterValidation[[:>:]];Ticket::CustomTicketFilterValidation;g"
  grep --include=\*.rb -rlw "MergeTicketsValidation" "$directory" | xargs sed -i '' "s;[[:<:]]MergeTicketsValidation[[:>:]];Ticket::MergeTicketsValidation;g"

  grep --include=\*.rb -rlw "TicketExportValidation" "$directory" | xargs sed -i '' "s;[[:<:]]TicketExportValidation[[:>:]];::Ticket::TicketExportValidation;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketExportValidation" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketExportValidation[[:>:]];class Ticket::TicketExportValidation;g"

  grep --include=\*.rb -rlw "TicketFilterQueryHashValidation" "$directory" | xargs sed -i '' "s;[[:<:]]TicketFilterQueryHashValidation[[:>:]];Ticket::TicketFilterQueryHashValidation;g"

  grep --include=\*.rb -rlw "TicketFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]TicketFilterValidation[[:>:]];::Ticket::TicketFilterValidation;g"
  grep --include=\*.rb -rlw "TicketFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketFilterValidation[[:>:]];class Ticket::TicketFilterValidation;g"
  # Space is important for ConversationFilterValidation class regex match
  grep --include=\*.rb -rlw "ConversationFilterValidation" "$directory" | xargs sed -i '' "s; [[:<:]]ConversationFilterValidation[[:>:]]; Ticket::ConversationFilterValidation;g"
  grep --include=\*.rb -rlw "ConversationValidation" "$directory" | xargs sed -i '' "s;[[:<:]]ConversationValidation[[:>:]];Ticket::ConversationValidation;g"
  grep --include=\*.rb -rlw "TicketFieldChoiceValidation" "$directory" | xargs sed -i '' "s;[[:<:]]TicketFieldChoiceValidation[[:>:]];Ticket::TicketFieldChoiceValidation;g"
  grep --include=\*.rb -rlw "TicketQuickUpdateValidation" "$directory" | xargs sed -i '' "s;[[:<:]]TicketQuickUpdateValidation[[:>:]];Ticket::TicketQuickUpdateValidation;g"
  grep --include=\*.rb -rlw "TicketSubscriptionValidation" "$directory" | xargs sed -i '' "s;[[:<:]]TicketSubscriptionValidation[[:>:]];Ticket::TicketSubscriptionValidation;g"
  grep --include=\*.rb -rlw "MigrationTicketValidation" "$directory" | xargs sed -i '' "s;[[:<:]]MigrationTicketValidation[[:>:]];Ticket::MigrationTicketValidation;g"
  grep --include=\*.rb -rlw "RelatedTicketValidation" "$directory" | xargs sed -i '' "s;[[:<:]]RelatedTicketValidation[[:>:]];Ticket::RelatedTicketValidation;g"
  grep --include=\*.rb -rlw "Freshdesk::TicketValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Freshdesk::TicketValidation[[:>:]];Ticket::Freshdesk::TicketValidation;g"

  grep --include=\*.rb -rlw "TicketDelegator" "$directory" | xargs sed -i '' "s; [[:<:]]TicketDelegator[[:>:]]; ::Ticket::TicketDelegator;g; s;< ::TicketDelegator;< ::Ticket::TicketDelegator;g"
  grep --include=\*.rb -rlw "TicketDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketDelegator[[:>:]];class Ticket::TicketDelegator;g"
  grep --include=\*.rb -rlw "ServiceBot::::Ticket::TicketDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]ServiceBot::::Ticket::TicketDelegator[[:>:]];ServiceBot::TicketDelegator;g"

  grep --include=\*.{rb,erb} -rlw "PathHelper::Ticket" "$directory" | xargs sed -i '' "s;[[:<:]]PathHelper::Ticket[[:>:]];Ticket::PathHelper;g"
  grep --include=\*.rb -rlw "TicketFieldsHelper" "$directory" | xargs sed -i '' "s;[[:<:]]TicketFieldsHelper[[:>:]];Ticket::TicketFieldsHelper;g"

  grep --include=\*.rb -rlw "MergeTicketsDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]MergeTicketsDelegator[[:>:]];Ticket::MergeTicketsDelegator;g"
  grep --include=\*.rb -rlw "RelatedTicketDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]RelatedTicketDelegator[[:>:]];Ticket::RelatedTicketDelegator;g"
  grep --include=\*.rb -rlw "TicketSubscriptionDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]TicketSubscriptionDelegator[[:>:]];Ticket::TicketSubscriptionDelegator;g"

  grep --include=\*.rb -rlw "TicketDecorator" "$directory" | xargs sed -i '' "s;[[:<:]]TicketDecorator[[:>:]];::Ticket::TicketDecorator;g"
  grep --include=\*.rb -rlw "TicketDecorator" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketDecorator[[:>:]];class Ticket::TicketDecorator;g"
  grep --include=\*.rb -rlw "TicketFieldDecorator" "$directory" | xargs sed -i '' "s;[[:<:]]TicketFieldDecorator[[:>:]];Ticket::TicketFieldDecorator;g"
  grep --include=\*.rb -rlw "ConversationDecorator" "$directory" | xargs sed -i '' "s;[[:<:]]ConversationDecorator[[:>:]];Ticket::ConversationDecorator;g"

  grep --include=\*.rb -rlw "TicketDelegatorHelper" "$directory" | xargs sed -i '' "s;[[:<:]]TicketDelegatorHelper[[:>:]];Ticket::TicketDelegatorHelper;g"
  grep --include=\*.rb -rlw "BulkTicketActionsDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]BulkTicketActionsDelegator[[:>:]];Ticket::BulkTicketActionsDelegator;g"
  grep --include=\*.rb -rlw "TicketExportDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]TicketExportDelegator[[:>:]];::Ticket::TicketExportDelegator;g"
  grep --include=\*.rb -rlw "TicketExportDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketExportDelegator[[:>:]];class Ticket::TicketExportDelegator;g"
  grep --include=\*.rb -rlw "TicketQuickUpdateDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]TicketQuickUpdateDelegator[[:>:]];::Ticket::TicketQuickUpdateDelegator;g"
  grep --include=\*.rb -rlw "TicketQuickUpdateDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketQuickUpdateDelegator[[:>:]];class Ticket::TicketQuickUpdateDelegator;g"

  grep --include=\*.rb -rlw "TicketConcern" "$directory" | xargs sed -i '' "s;[[:<:]]TicketConcern[[:>:]];Ticket::TicketConcern;g"
  grep --include=\*.rb -rlw "QuickUpdatesConcern" "$directory" | xargs sed -i '' "s;[[:<:]]QuickUpdatesConcern[[:>:]];Ticket::QuickUpdatesConcern;g"
  grep --include=\*.rb -rlw "MigrationDateValConcern" "$directory" | xargs sed -i '' "s;[[:<:]]MigrationDateValConcern[[:>:]];Ticket::MigrationDateValConcern;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketBlueprint[[:>:]];::Ticket::TicketBlueprint;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketBlueprint[[:>:]];class Ticket::TicketBlueprint;g"

  grep --include=\*.rb -rlw "Helpdesk::NoteBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::NoteBlueprint[[:>:]];::Ticket::NoteBlueprint;g"
  grep --include=\*.rb -rlw "class ::Ticket::NoteBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::NoteBlueprint[[:>:]];class Ticket::NoteBlueprint;g"

  grep --include=\*.rb -rlw "Catalog::RequestedItemBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Catalog::RequestedItemBlueprint[[:>:]];::Ticket::RequestedItemBlueprint;g"
  grep --include=\*.rb -rlw "class ::Ticket::RequestedItemBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::RequestedItemBlueprint[[:>:]];class Ticket::RequestedItemBlueprint;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketFilterBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketFilterBlueprint[[:>:]];::Ticket::TicketFilterBlueprint;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketFilterBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketFilterBlueprint[[:>:]];class Ticket::TicketFilterBlueprint;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketFieldBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketFieldBlueprint[[:>:]];::Ticket::TicketFieldBlueprint;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketFieldBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketFieldBlueprint[[:>:]];class Ticket::TicketFieldBlueprint;g"

  grep --include=\*.rb -rlw "Helpdesk::PicklistValueBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::PicklistValueBlueprint[[:>:]];::Ticket::PicklistValueBlueprint;g"
  grep --include=\*.rb -rlw "class ::Ticket::PicklistValueBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::PicklistValueBlueprint[[:>:]];class Ticket::PicklistValueBlueprint;g"

  grep --include=\*.rb -rlw "Helpdesk::NestedTicketFieldBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::NestedTicketFieldBlueprint[[:>:]];::Ticket::NestedTicketFieldBlueprint;g"
  grep --include=\*.rb -rlw "class ::Ticket::NestedTicketFieldBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::NestedTicketFieldBlueprint[[:>:]];class Ticket::NestedTicketFieldBlueprint;g"

  grep --include=\*.rb -rlw "Helpdesk::SectionBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::SectionBlueprint[[:>:]];::Ticket::SectionBlueprint;g"
  grep --include=\*.rb -rlw "class ::Ticket::SectionBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::SectionBlueprint[[:>:]];class Ticket::SectionBlueprint;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketSourceBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketSourceBlueprint[[:>:]];::Ticket::TicketSourceBlueprint;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketSourceBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketSourceBlueprint[[:>:]];class Ticket::TicketSourceBlueprint;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketStatusBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketStatusBlueprint[[:>:]];::Ticket::TicketStatusBlueprint;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketStatusBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketStatusBlueprint[[:>:]];class Ticket::TicketStatusBlueprint;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketStatesBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketStatesBlueprint[[:>:]];::Ticket::TicketStatesBlueprint;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketStatesBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketStatesBlueprint[[:>:]];class Ticket::TicketStatesBlueprint;g"

  grep --include=\*.rb -rlw "Helpdesk::TicketSubscriptionBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Helpdesk::TicketSubscriptionBlueprint[[:>:]];::Ticket::TicketSubscriptionBlueprint;g"
  grep --include=\*.rb -rlw "class ::Ticket::TicketSubscriptionBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]class ::Ticket::TicketSubscriptionBlueprint[[:>:]];class Ticket::TicketSubscriptionBlueprint;g"

  # workers
  grep --exclude-dir='app/workers' --include=\*.rb -rlw "BulkTicketActions" "$directory" | xargs sed -i '' "s;[[:<:]]BulkTicketActions[[:>:]];Ticket::BulkTicketActions;g"
  grep --exclude-dir='app/workers' --include=\*.rb -rlw "MergeTickets" "$directory" | xargs sed -i '' "s;[[:<:]]MergeTickets[[:>:]];Ticket::MergeTickets;g"
#  grep --exclude-dir='app/workers' --include=\*.rb -rlw "Ticket::MergeTickets::Attachment" "$directory" | xargs sed -i '' "s;[[:<:]]Ticket::MergeTickets::Attachment[[:>:]];MergeTickets::Attachment;g"
  grep --exclude-dir='app/workers' --include=\*.rb -rlw "RestoreAllSpamTickets" "$directory" | xargs sed -i '' "s;[[:<:]]RestoreAllSpamTickets[[:>:]];Ticket::RestoreAllSpamTickets;g"
  grep --exclude-dir='app/workers' --include=\*.rb -rlw "TicketBulkClosure" "$directory" | xargs sed -i '' "s;[[:<:]]TicketBulkClosure[[:>:]];Ticket::TicketBulkClosure;g"
  grep --exclude-dir='app/workers' --include=\*.rb -rlw "TicketMappingWorker" "$directory" | xargs sed -i '' "s;[[:<:]]TicketMappingWorker[[:>:]];Ticket::TicketMappingWorker;g"
  grep --exclude-dir='app/workers' --include=\*.rb -rlw "TicketSlaUpdate" "$directory" | xargs sed -i '' "s;[[:<:]]TicketSlaUpdate[[:>:]];Ticket::TicketSlaUpdate;g"
  grep --exclude-dir='app/workers' --include=\*.rb -rlw "UpdateTicketFieldValuesSidekiq" "$directory" | xargs sed -i '' "s;[[:<:]]UpdateTicketFieldValuesSidekiq[[:>:]];Ticket::UpdateTicketFieldValuesSidekiq;g"
  grep --exclude-dir='app/workers' --include=\*.rb -rlw "UpdateTicketStatesSidekiq" "$directory" | xargs sed -i '' "s;[[:<:]]UpdateTicketStatesSidekiq[[:>:]];Ticket::UpdateTicketStatesSidekiq;g"


done

grep --include=\*.rb -rlw "include Channel::Internal::InternalServicesConcern" "${COMPONENT_PATH}" | xargs sed -i '' "s;[[:<:]]include Channel::Internal::InternalServicesConcern[[:>:]];include ::Channel::Internal::InternalServicesConcern;g"

# Require this for `BusinessRules::Executor.const_get(:Ticket)` to load properly
sed -i '' '/frozen_string_literal/ a\
  \require_relative "executor/ticket.rb"
  ' lib/business_rules/exec_controller_methods.rb

#---------------------------------Rspec------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} spec files"
#--controller--

COMPONENT_SPEC_PATH="${COMPONENT_PATH}/spec/controllers"
readonly COMPONENT_SPEC_PATH
mkdir -p "${COMPONENT_SPEC_PATH}/helpdesk"

declare -a controller_specs=("bulk_ticket_actions_controller" "conversations_controller" "merge_tickets_controller"
"notes_controller" "tickets_controller" "tickets_filter" "time_sheets_controller" "reminders_controller"
"subscriptions_controller" "fd_tickets_controller" "public_tickets_controller" "public_notes_controller")
for spec in "${controller_specs[@]}"; do
  mv -v "spec/controllers/helpdesk/${spec}_spec.rb" "${COMPONENT_SPEC_PATH}/helpdesk"
  sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g" "${COMPONENT_SPEC_PATH}/helpdesk/${spec}_spec.rb"
done

mv -v "spec/controllers/ticket_fields_controller_spec.rb" "${COMPONENT_SPEC_PATH}"
sed -i '' "s;require 'spec_helper';require_relative '../spec_helper';g" "${COMPONENT_SPEC_PATH}/ticket_fields_controller_spec.rb"
sed -i '' "s;../../test/api/helpers/ticket_fields_test_helper.rb;../../test/helpers/ticket/ticket_fields_test_helper.rb;g" "${COMPONENT_SPEC_PATH}/ticket_fields_controller_spec.rb"

mkdir -p "${COMPONENT_SPEC_PATH}/itil"
mv -v "spec/controllers/itil/helpdesk_tickets_controller_spec.rb" "${COMPONENT_SPEC_PATH}/itil"
mv -v "spec/controllers/itil/tickets_controller_spec.rb" "${COMPONENT_SPEC_PATH}/itil"
mv -v "spec/controllers/itil/related_tickets_controller_spec.rb" "${COMPONENT_SPEC_PATH}/itil"
mv -v "spec/controllers/itil/ticket_templates_controller_spec.rb" "${COMPONENT_SPEC_PATH}/itil"
mv -v "spec/controllers/itil/ticket_fields_controller_spec.rb" "${COMPONENT_SPEC_PATH}/itil"
grep --include=\*.rb -rlw "require 'spec_helper'" "${COMPONENT_SPEC_PATH}/itil" | xargs sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g"


mkdir -p "${COMPONENT_SPEC_PATH}/auto_refresh"
mv -v "spec/controllers/auto_refresh/tickets_controller_spec.rb" "${COMPONENT_SPEC_PATH}/auto_refresh"
mv -v "spec/controllers/auto_refresh/notes_controller_spec.rb" "${COMPONENT_SPEC_PATH}/auto_refresh"
grep --include=\*.rb -rlw "require 'spec_helper'" "${COMPONENT_SPEC_PATH}/auto_refresh" | xargs sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g"

mkdir -p "${COMPONENT_SPEC_PATH}/mobile"
mv -v "spec/controllers/mobile/helpdesk_tickets_controller_spec.rb" "${COMPONENT_SPEC_PATH}/mobile"
mv -v "spec/controllers/mobile/tickets_controller_spec.rb" "${COMPONENT_SPEC_PATH}/mobile"
mv -v "spec/controllers/mobile/conversations_controller_spec.rb" "${COMPONENT_SPEC_PATH}/mobile"
mv -v "spec/controllers/mobile/merge_tickets_controller_spec.rb" "${COMPONENT_SPEC_PATH}/mobile"
mv -v "spec/controllers/mobile/notes_controller_spec.rb" "${COMPONENT_SPEC_PATH}/mobile"
mv -v "spec/controllers/mobile/subscription_controller_spec.rb" "${COMPONENT_SPEC_PATH}/mobile"
mv -v "spec/controllers/mobile/time_sheets_controller_spec.rb" "${COMPONENT_SPEC_PATH}/mobile"
grep --include=\*.rb -rlw "require 'spec_helper'" "${COMPONENT_SPEC_PATH}/mobile" | xargs sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g"

mkdir -p "${COMPONENT_SPEC_PATH}/negative"
mv -v "spec/controllers/negative/helpdesk_tickets_controller_spec.rb" "${COMPONENT_SPEC_PATH}/negative"
mv -v "spec/controllers/negative/ticket_fields_controller_spec.rb" "${COMPONENT_SPEC_PATH}/negative"
grep --include=\*.rb -rlw "require 'spec_helper'" "${COMPONENT_SPEC_PATH}/negative" | xargs sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g"

mkdir -p "${COMPONENT_SPEC_PATH}/api/json"
mv -v "spec/controllers/api/json/tickets_api_negative_spec.rb" "${COMPONENT_SPEC_PATH}/api/json"
mv -v "spec/controllers/api/json/tickets_api_spec.rb" "${COMPONENT_SPEC_PATH}/api/json"
mv -v "spec/controllers/api/json/ticket_fields_api_spec.rb" "${COMPONENT_SPEC_PATH}/api/json"
mv -v "spec/controllers/api/json/time_sheets_controller_api_spec.rb" "${COMPONENT_SPEC_PATH}/api/json"
grep --include=\*.rb -rlw "require 'spec_helper'" "${COMPONENT_SPEC_PATH}/api/json" | xargs sed -i '' "s;require 'spec_helper';require_relative '../../../spec_helper';g"

mkdir -p "${COMPONENT_PATH}/spec/blueprints/ticket"
mv -v "spec/app/blueprints/helpdesk/ticket_blueprint_spec.rb" "${COMPONENT_PATH}/spec/blueprints/ticket"
grep --include=\*.rb -rlw "require 'spec_helper'" "${COMPONENT_PATH}/spec/blueprints/ticket" | xargs sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g"

mkdir -p "${COMPONENT_PATH}/spec/drops/ticket"
mv -v "spec/app/drops/helpdesk/ticket_drop_spec.rb" "${COMPONENT_PATH}/spec/drops/ticket"
grep --include=\*.rb -rlw "require 'spec_helper'" "${COMPONENT_PATH}/spec/drops/ticket" | xargs sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g"

#mkdir -p "${COMPONENT_PATH}/spec/lib/ticket"
#mv "spec/lib/mobile/ticket_spec.rb" "${COMPONENT_PATH}/spec/lib/ticket/mobile_actions_spec.rb"
#grep --include=\*.rb -rlw "require 'spec_helper'" "${COMPONENT_PATH}/spec/lib/ticket" | xargs sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g"

#mkdir -p "${COMPONENT_PATH}/spec/controllers/catalog"
#mv -v "spec/controllers/catalog/request_items_controller_spec.rb" "${COMPONENT_PATH}/spec/controllers/catalog"
#sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g" "${COMPONENT_PATH}/spec/controllers/catalog/request_items_controller_spec.rb"

COMPONENT_NEGATIVE_SPEC_PATH="${COMPONENT_SPEC_PATH}/negative/helpdesk"
readonly COMPONENT_NEGATIVE_SPEC_PATH
mkdir -p "${COMPONENT_NEGATIVE_SPEC_PATH}"

declare -a controller_negative_specs=("bulk_ticket_actions" "conversations" "tickets" "time_sheets")
for spec in "${controller_negative_specs[@]}"; do
  mv -v "spec/controllers/negative/helpdesk/${spec}_controller_spec.rb" "${COMPONENT_NEGATIVE_SPEC_PATH}"
  sed -i '' "s;require 'spec_helper';require_relative '../../../spec_helper';g" "${COMPONENT_NEGATIVE_SPEC_PATH}/${spec}_controller_spec.rb"
done

#--models--
COMPONENT_SPEC_MODEL_PATH="${COMPONENT_PATH}/spec/models/helpdesk"
readonly COMPONENT_SPEC_MODEL_PATH
mkdir -p "${COMPONENT_SPEC_MODEL_PATH}"

declare -a spec_models=("ticket")
for model in "${spec_models[@]}"; do
  mv -v "spec/models/helpdesk/${model}_spec.rb" "${COMPONENT_SPEC_MODEL_PATH}"
  sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g" "${COMPONENT_SPEC_MODEL_PATH}/${model}_spec.rb"
done

COMPONENT_SPEC_FACTORY_PATH="${COMPONENT_PATH}/spec/factories/ticket"
mkdir -p "${COMPONENT_SPEC_FACTORY_PATH}"
mv -v "spec/factories/itil/requested_item.rb" "${COMPONENT_SPEC_FACTORY_PATH}"

cp "scripts/files/${COMPONENT_NAME}/engine.rb" "${COMPONENT_PATH}/lib/${COMPONENT_NAME}/engine.rb"
#---------------------------------Minitest---------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} minitest files"

#--test_helper.rb--
sed -i '' 's/module Helpdesk::Ticket/module Ticket/;' "${COMPONENT_PATH}/test/test_helper.rb"
sed -i '' '4i\
Dir["#{Rails.root}/components/ticket/test/helpers/**/*.rb"].each { |file| require file }' "${COMPONENT_PATH}/test/test_helper.rb"
sed -i '' '4G' "${COMPONENT_PATH}/test/test_helper.rb"

COMPONENT_TEST_PATH="${COMPONENT_PATH}/test/controllers/ticket"
readonly COMPONENT_TEST_PATH
mkdir -p "${COMPONENT_TEST_PATH}"

declare -a test_controllers=("bulk_ticket_actions_controller" "conversations_controller" "merge_tickets_controller"
"related_tickets_controller" "requested_items_controller" "ticket_attachments_controller" "ticket_filters_controller"
"ticket_subscriptions_controller" "tickets_controller" "time_entries_controller" "tickets_index_api" "tickets_board_view"
"ticket_concern" "ticket_field_suggester_controller" "ticket_statuses_controller")
for file in "${test_controllers[@]}"; do
  mv "test/api/functional/${file}_test.rb" "${COMPONENT_TEST_PATH}/${file}_test.rb"
  sed -i '' 's/class /class Ticket::/;' "${COMPONENT_TEST_PATH}/${file}_test.rb"
  sed -i '' 's/ActionController::TestCase/Ticket::TestCase/;' "${COMPONENT_TEST_PATH}/${file}_test.rb"
  sed -i '' "s;require_relative '../test_helper';require_relative '../../test_helper';g" "${COMPONENT_TEST_PATH}/${file}_test.rb"
done

mv "test/api/functional/api_ticket_fields_controller_test.rb" "${COMPONENT_TEST_PATH}/ticket_fields_controller_test.rb"
sed -i '' 's/class ApiTicketFieldsControllerTest/class Ticket::TicketFieldsControllerTest/;' "${COMPONENT_TEST_PATH}/ticket_fields_controller_test.rb"
sed -i '' 's/ActionController::TestCase/Ticket::TestCase/;' "${COMPONENT_TEST_PATH}/ticket_fields_controller_test.rb"
sed -i '' "s;require_relative '../test_helper';require_relative '../../test_helper';g" "${COMPONENT_TEST_PATH}/ticket_fields_controller_test.rb"

mv "test/api/functional/itil/ticket_task_fields_controller_test.rb" "${COMPONENT_TEST_PATH}/ticket_task_fields_controller_test.rb"
sed -i '' 's/Itil::TicketTaskFieldsControllerTest/Ticket::TicketTaskFieldsControllerTest/;' "${COMPONENT_TEST_PATH}/ticket_task_fields_controller_test.rb"
sed -i '' 's/ActionController::TestCase/Ticket::TestCase/;' "${COMPONENT_TEST_PATH}/ticket_task_fields_controller_test.rb"

mv "test/api/functional/itil/api_ticket_tasks_controller_test.rb" "${COMPONENT_TEST_PATH}/tasks_controller_test.rb"
sed -i '' 's/class Itil::ApiTicketTasksControllerTest/class Ticket::TasksControllerTest/;' "${COMPONENT_TEST_PATH}/tasks_controller_test.rb"
sed -i '' 's/ActionController::TestCase/Ticket::TestCase/;' "${COMPONENT_TEST_PATH}/tasks_controller_test.rb"
sed -i '' 's/api_ticket_task/task/;' "${COMPONENT_TEST_PATH}/tasks_controller_test.rb"

mv "test/api/functional/catalog/api_request_items_controller_test.rb" "${COMPONENT_TEST_PATH}/request_items_controller_test.rb"
sed -i '' 's/module Catalog/module Ticket/;' "${COMPONENT_TEST_PATH}/request_items_controller_test.rb"
sed -i '' 's/class ApiRequestItemsControllerTest/class RequestItemsControllerTest/;' "${COMPONENT_TEST_PATH}/request_items_controller_test.rb"
sed -i '' 's/ActionController::TestCase/Ticket::TestCase/;' "${COMPONENT_TEST_PATH}/request_items_controller_test.rb"
sed -i '' 's/api_request_item/request_item/;' "${COMPONENT_TEST_PATH}/request_items_controller_test.rb"
sed -i '' 's/api_request_item/request_item/;' "lib/support/catalog/items/place_order.rb"

mv "test/api/functional/ticket_personalised_columns_views_controller_test.rb" "${COMPONENT_TEST_PATH}/personalised_columns_views_controller_test.rb"
sed -i '' 's/class TicketPersonalisedColumnsViewsControllerTest/class Ticket::PersonalisedColumnsViewsControllerTest/;' "${COMPONENT_TEST_PATH}/personalised_columns_views_controller_test.rb"
sed -i '' 's/include TicketPersonalisedViewHelper/include Ticket::PersonalisedViewHelper/;' "${COMPONENT_TEST_PATH}/personalised_columns_views_controller_test.rb"
sed -i '' 's/ActionController::TestCase/Ticket::TestCase/;' "${COMPONENT_TEST_PATH}/personalised_columns_views_controller_test.rb"
sed -i '' "s;test_helper;../test_helper;g" "${COMPONENT_TEST_PATH}/personalised_columns_views_controller_test.rb"

mv test/api/functional/ticket/* "${COMPONENT_TEST_PATH}"
sed -i '' 's/ActionController::TestCase/Ticket::TestCase/;' "${COMPONENT_TEST_PATH}/changes_controller_test.rb"
sed -i '' 's/ActionController::TestCase/Ticket::TestCase/;' "${COMPONENT_TEST_PATH}/problems_controller_test.rb"
sed -i '' 's/ActionController::TestCase/Ticket::TestCase/;' "${COMPONENT_TEST_PATH}/purchase_orders_controller_test.rb"

#--helpers---
COMPONENT_TEST_HELPER_PATH="${COMPONENT_PATH}/test/helpers/ticket"
readonly COMPONENT_TEST_HELPER_PATH
mkdir -p "${COMPONENT_TEST_HELPER_PATH}"

mv "test/api/helpers/ticket_personalised_view_helper.rb" "${COMPONENT_TEST_HELPER_PATH}/personalised_view_helper.rb"
mv "test/api/helpers/tickets_private_api_helper.rb" "${COMPONENT_TEST_HELPER_PATH}/"
mv "test/api/helpers/tickets_public_api_helper.rb" "${COMPONENT_TEST_HELPER_PATH}/"
mv -v "test/api/helpers/requested_items_test_helper.rb" "${COMPONENT_TEST_HELPER_PATH}/"
mv -v "test/api/helpers/ticket_fields_test_helper.rb" "${COMPONENT_TEST_HELPER_PATH}/"
mv -v "test/api/helpers/tickets_test_helper.rb" "${COMPONENT_TEST_HELPER_PATH}/"
mv test/api/helpers/ticket/* "${COMPONENT_TEST_HELPER_PATH}/"

grep --include=\*.rb -rlw "RequestedItemsTestHelper" "components/ticket" | xargs sed -i '' "s;[[:<:]]RequestedItemsTestHelper[[:>:]];Ticket::RequestedItemsTestHelper;g"
grep --include=\*.rb -rlw "RequestedItemsTestHelper" "test/api" | xargs sed -i '' "s;[[:<:]]RequestedItemsTestHelper[[:>:]];Ticket::RequestedItemsTestHelper;g"
grep --include=\*.rb -rlw "TicketsPrivateApiHelper" "components/ticket" | xargs sed -i '' "s;[[:<:]]TicketsPrivateApiHelper[[:>:]];Ticket::TicketsPrivateApiHelper;g"
grep --include=\*.rb -rlw "TicketsPublicApiHelper" "components/ticket" | xargs sed -i '' "s;[[:<:]]TicketsPublicApiHelper[[:>:]];Ticket::TicketsPublicApiHelper;g"
grep --include=\*.rb -rlw "TicketPersonalisedViewHelper" "components/ticket" | xargs sed -i '' "s;[[:<:]]TicketPersonalisedViewHelper[[:>:]];Ticket::PersonalisedViewHelper;g"

sed -i '' "s;[[:<:]]TicketsController[[:>:]];Ticket::TicketsController;g" "${COMPONENT_TEST_PATH}/tickets_controller_test.rb"
sed -i '' "s;[[:<:]]RequestedItemsController[[:>:]];Ticket::RequestedItemsController;g" "${COMPONENT_TEST_PATH}/requested_items_controller_test.rb"
sed -i '' "s;[[:<:]]TicketFiltersController[[:>:]];Ticket::TicketFiltersController;g" "${COMPONENT_TEST_PATH}/ticket_filters_controller_test.rb"
sed -i '' "s;[[:<:]]ConversationsController[[:>:]];Ticket::ConversationsController;g" "${COMPONENT_TEST_PATH}/conversations_controller_test.rb"

#--channel-controllers---
CHANNEL_TEST_PATH="${COMPONENT_TEST_PATH}/channel"
mkdir -p "${CHANNEL_TEST_PATH}"

mkdir -p "${CHANNEL_TEST_PATH}/service_bot"
mv -v "test/api/functional/channel/service_bot/tickets_controller_test.rb" "${CHANNEL_TEST_PATH}/service_bot"
sed -i '' 's/class Channel/class Ticket::Channel/;' "${CHANNEL_TEST_PATH}/service_bot/tickets_controller_test.rb"
sed -i '' "s;test_helper;../test_helper;g" "${CHANNEL_TEST_PATH}/service_bot/tickets_controller_test.rb"

mkdir -p "${CHANNEL_TEST_PATH}/freshdesk"
mv -v "test/api/functional/channel/freshdesk/conversations_controller_test.rb" "${CHANNEL_TEST_PATH}/freshdesk"
sed -i '' 's/class Channel/class Ticket::Channel/;' "${CHANNEL_TEST_PATH}/freshdesk/conversations_controller_test.rb"
sed -i '' "s;test_helper;../test_helper;g" "${CHANNEL_TEST_PATH}/freshdesk/conversations_controller_test.rb"

mv -v "test/api/functional/channel/freshdesk/tickets_controller_test.rb" "${CHANNEL_TEST_PATH}/freshdesk"
sed -i '' 's/class Channel/class Ticket::Channel/;' "${CHANNEL_TEST_PATH}/freshdesk/tickets_controller_test.rb"
sed -i '' "s;test_helper;../test_helper;g" "${CHANNEL_TEST_PATH}/freshdesk/tickets_controller_test.rb"

mkdir -p "${CHANNEL_TEST_PATH}/internal/ocs"
mv -v "test/api/functional/channel/internal/ocs/tickets_controller_test.rb" "${CHANNEL_TEST_PATH}/internal/ocs"
sed -i '' 's/class Channel/class Ticket::Channel/;' "${CHANNEL_TEST_PATH}/internal/ocs/tickets_controller_test.rb"
sed -i '' "s;test_helper;../test_helper;g" "${CHANNEL_TEST_PATH}/internal/ocs/tickets_controller_test.rb"

mkdir -p "${CHANNEL_TEST_PATH}/phone"
mv -v "test/api/functional/channel/phone/recent_tickets_controller_test.rb" "${CHANNEL_TEST_PATH}/phone"
sed -i '' 's/module Channel/module Ticket::Channel/;' "${CHANNEL_TEST_PATH}/phone/recent_tickets_controller_test.rb"
sed -i '' "s;test_helper;../test_helper;g" "${CHANNEL_TEST_PATH}/phone/recent_tickets_controller_test.rb"

mkdir -p "${CHANNEL_TEST_PATH}/service_catalog"
mv -v "test/api/functional/channel/service_catalog/request_items_controller_test.rb" "${CHANNEL_TEST_PATH}/service_catalog"
sed -i '' 's/class Channel/class Ticket::Channel/;' "${CHANNEL_TEST_PATH}/service_catalog/request_items_controller_test.rb"
sed -i '' "s;test_helper;../test_helper;g" "${CHANNEL_TEST_PATH}/service_catalog/request_items_controller_test.rb"

mv -v "test/api/functional/channel/conversations_controller_test.rb" "${CHANNEL_TEST_PATH}/"
sed -i '' 's/class Channel/class Ticket::Channel/;' "${CHANNEL_TEST_PATH}/conversations_controller_test.rb"
sed -i '' "s;test_helper;../test_helper;g" "${CHANNEL_TEST_PATH}/conversations_controller_test.rb"

mv -v "test/api/functional/channel/tickets_controller_test.rb" "${CHANNEL_TEST_PATH}/"
sed -i '' 's/module Channel/module Ticket::Channel/;' "${CHANNEL_TEST_PATH}/tickets_controller_test.rb"
sed -i '' "s;test_helper;../test_helper;g" "${CHANNEL_TEST_PATH}/tickets_controller_test.rb"

mv -v "test/api/functional/channel/ticket_fields_controller_test.rb" "${CHANNEL_TEST_PATH}/"
sed -i '' 's/Channel::/Ticket::Channel::/;' "${CHANNEL_TEST_PATH}/ticket_fields_controller_test.rb"
sed -i '' "s;test_helper;../test_helper;g" "${CHANNEL_TEST_PATH}/ticket_fields_controller_test.rb"

mkdir -p "${CHANNEL_TEST_PATH}/migration"
mv -v "test/api/functional/channel/migration/tickets_controller_test.rb" "${CHANNEL_TEST_PATH}/migration/"
sed -i '' 's/class Channel/class Ticket::Channel/;' "${CHANNEL_TEST_PATH}/migration/tickets_controller_test.rb"
sed -i '' "s;test_helper;../test_helper;g" "${CHANNEL_TEST_PATH}/migration/tickets_controller_test.rb"

grep --include=\*.rb -rlw "ActionController::TestCase" "${CHANNEL_TEST_PATH}" | xargs sed -i '' 's/ActionController::TestCase/Ticket::TestCase/;'

#--search-controllers---
SEARCH_TEST_PATH="${COMPONENT_TEST_PATH}/search"
mkdir -p "${SEARCH_TEST_PATH}"
mv -v "test/api/functional/api_search/tickets_controller_test.rb" "${SEARCH_TEST_PATH}/"
sed -i '' 's/ApiSearch/Ticket::Search/;' "${SEARCH_TEST_PATH}/tickets_controller_test.rb"
sed -i '' "s;test_helper;../test_helper;g" "${SEARCH_TEST_PATH}/tickets_controller_test.rb"
sed -i '' 's/ActionController::TestCase/Ticket::TestCase/;' "${SEARCH_TEST_PATH}/tickets_controller_test.rb"

declare -a test_directories=("spec" "test" "components")

for directory in "${test_directories[@]}"; do
  echo "Replacing lib names in ${directory}"
  grep --include=\*.rb -rlw "TicketFieldsTestHelper" "${directory}" | xargs sed -i '' "s;[[:<:]]TicketFieldsTestHelper[[:>:]];Ticket::TicketFieldsTestHelper;g"
  grep --include=\*.rb -rlw "TicketsTestHelper" "${directory}" | xargs sed -i '' "s;[[:<:]]TicketsTestHelper[[:>:]];Ticket::TicketsTestHelper;g"
done

#---------------------------------Migrations------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} migration files"
APP_MIGRATE_PATH="db/migrate"

COMPONENT_MIGRATE_PATH="${COMPONENT_PATH}/db/migrate"
mkdir -p "${COMPONENT_MIGRATE_PATH}"

declare -a contract_migrations=(
"20160914131731_alter_indexes_to_the_ticket_table.rb"
"20161129130819_add_category_values_to_ticket.rb"
"20161228125535_add_indexes_to_tables.rb"
"20200108075531_pending_schema_change_migrations.rb"
"20160511094522_remove_and_add_columns_from_helpdesk_ticket.rb"
"20181220092551_alter_tickets_notes_to_utf8mb4.rb"
"20210719193108_create_helpdesk_ticket_additional_data.rb"
"20150309065608_ticket_date_field_into_utc.rb"
"20150304091811_escape_custom_dropdown_in_ticket_and_itil.rb"
"20131218144746_add_deleted_to_ticket_custom_fields.rb"
"20200929231801_create_helpdesk_ticket_ms_fields.rb"
"20210816095150_add_acknowledged_at_to_helpdesk_ticket_states.rb"
"20161122102943_add_resolution_time_updated_at_to_helpdesk_ticket_states.rb"
"20150602121925_add_index_to_helpdesk_time_sheets.rb"
"20140117113054_update_timesheet.rb"
"20180411114929_alter_helpdesk_time_sheets_index.rb"
"20150209111118_create_major_minor_tickets.rb"
"20180213083758_add_unique_index_to_schema_less_ticket.rb"
"20141114080745_add_index_to_longtc10_on_schema_less_ticket.rb"
"20210927135859_add_index_on_user_id_ticket_id_to_helpdesk_subscription.rb"
"20200623084139_add_displayid_to_picklist_values.rb"
"20200623084227_update_displayid_in_picklist_values.rb"
"20170223060627_create_sections.rb"
"20170223060731_create_section_fields.rb"
"20170223061151_create_section_picklist_value_mapping.rb"
"20160714123406_remove_body_and_body_html_from_helpdesk_note.rb"
"20140618062400_create_catalog_requested_items.rb"
"20160628134327_add_remarks_in_catalog_requested_items.rb"
"20150320063704_change_requested_item_quantity_def_value.rb"
"20161228123218_add_from_to_catalog_requested_item.rb"
"20191030090436_catalog_requested_item_additional_values.rb"
"20200818183032_create_si_ms_values.rb"
"20140618055803_create_catalog_requested_item_values.rb"
"20141008100227_add_extra_boolean_fields_to_service_catalog.rb"
"20151005100846_add_boolean_fields_to_service_item.rb"
"20201005135636_alter_requested_item_value_paragraph_to_utf8mb4.rb"
"20150227093237_add_hierarchy_to_itil_tickets.rb"
"20130627194920_create_itil_tickets.rb"
"20140630115312_add_requested_for_to_itil_ticket.rb"
"20140107073019_add_approval_status_to_itil_ticket.rb"
"20170418103011_add_approval_type_to_itil_tickets_and_itil_changes.rb"
"20170123182757_add_project_id_in_itil_tickets.rb"
)

for migration in "${contract_migrations[@]}"; do
  mv -v "${APP_MIGRATE_PATH}/${migration}" "${COMPONENT_MIGRATE_PATH}"
done

#---------------------------------Fixtures----------------------------------------------------------------

APP_FIXTURES_PATH="db/itil/fixtures"
# Copying Fixtures to handle Jobs enqueued by older version during deployment.
# Can remove from `db/itil/fixtures` in subsequent deployment.


TICKET_FIXTURES_PATH="components/ticket/db/fixtures"
mkdir -p "${TICKET_FIXTURES_PATH}"

declare -a ticket_fixtures=("908_service_requests" "991_time_sheet_form")
for fixture in "${ticket_fixtures[@]}"; do
  cp -v "${APP_FIXTURES_PATH}/${fixture}.rb" "${TICKET_FIXTURES_PATH}"
done


#---------------------------------Git add----------------------------------------------------------------
git add $COMPONENT_PATH

echo "Completed Tickets"

#---------------------------------The End----------------------------------------------------------------