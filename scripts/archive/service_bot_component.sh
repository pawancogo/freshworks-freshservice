
#!/bin/bash
# Move to repository root
cd ..
# Checkout new branch
git checkout -b "tt_service_bot_component_$(date '+%Y%m%d_%H%M%S')"
COMPONENT_NAME="service_bot"
readonly COMPONENT_NAME

COMPONENT_PATH="components/${COMPONENT_NAME}"
readonly COMPONENT_PATH

# Delete everything from component_path from previous run
rm -rf $COMPONENT_PATH
# Create virtual_agent component
rails g custom_engine $COMPONENT_NAME

#---------------------------------Gemspec----------------------------------------------------------------
# Entering in component directory
echo "Script executed from: ${PWD}"

cd ${COMPONENT_PATH} || exit
# Update gemspec
sed -i '' 's/4.2.11.1/5.2.7.1/; s/AuthorName/Rehaan Haider/; s/firstname.lastname/rehaan.haider/' "${COMPONENT_NAME}.gemspec"

#Delete isolate_namespace
sed -i '' '/isolate_namespace/d' "lib/${COMPONENT_NAME}/engine.rb"

# Exiting from component directory to repo root
cd ../..

#---------------------------------route config-----------------------------------------------------------------
echo "Coping ${COMPONENT_NAME} Config file"
cp -v scripts/files/service_bot/routes.rb "${COMPONENT_PATH}/config"

#---------------------------------Models-----------------------------------------------------------------

APP_MODELS_PATH="app/models"
readonly APP_MODELS_PATH
COMPONENT_MODELS_PATH="${COMPONENT_PATH}/app/models"
readonly COMPONENT_MODELS_PATH

mkdir -p "${COMPONENT_MODELS_PATH}"

# Declare model files to be moved from $APP_MODELS_PATH
declare -a virtual_agent_models=("servicebot_mappings")

# Move files from $APP_MODELS_PATH to $COMPONENT_MODELS_PATH
for model in "${virtual_agent_models[@]}"; do
  mv -v "${APP_MODELS_PATH}/${model}.rb" "${COMPONENT_MODELS_PATH}/"
done

mv -v "app/models/service_bot/servicebot_thread.rb" "${COMPONENT_MODELS_PATH}"
sed -i '' 's/ServiceBot::ServicebotThread/ServicebotThread/;' "${COMPONENT_MODELS_PATH}/servicebot_thread.rb"
sed -i '' 's/ServiceBot::ServicebotThread/ServicebotThread/;' "components/ticket/app/models/helpdesk/ticket/associations.rb"



# Declare controllers files to be moved from $APP_CONTROLLERS_PATH
# Controllers
#---------------------------------Application Controller-------------------------------------------------

echo "Processing ${COMPONENT_NAME} application_controller"

APP_CONTROLLERS_PATH="app/controllers"
readonly APP_CONTROLLERS_PATH

COMPONENT_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers"
readonly COMPONENT_CONTROLLERS_PATH

# Declare controllers files to be moved from $APP_CONTROLLERS_PATH
mkdir -p "${COMPONENT_CONTROLLERS_PATH}/freddy"

mv -v "${APP_CONTROLLERS_PATH}/service_bot/freddy/intents_controller.rb" "${COMPONENT_CONTROLLERS_PATH}/freddy/"

sed -i '' 's/module ServiceBot//g' "${COMPONENT_CONTROLLERS_PATH}/freddy/intents_controller.rb"
sed -i '' '${/^\s*end\s*$/d;}' "${COMPONENT_CONTROLLERS_PATH}/freddy/intents_controller.rb"

mkdir -p "${COMPONENT_CONTROLLERS_PATH}/integrations/"
mv -v "app/controllers/integrations/msteams_controller.rb" "${COMPONENT_CONTROLLERS_PATH}/integrations/"

mkdir -p "${COMPONENT_CONTROLLERS_PATH}/integrations/service_bot"
mv -v "app/controllers/integrations/service_bot/slack_controller.rb" "${COMPONENT_CONTROLLERS_PATH}/integrations/service_bot/"

mkdir -p "${COMPONENT_CONTROLLERS_PATH}/admin"
mv -v "app/controllers/admin/virtual_agent_controller.rb" "${COMPONENT_CONTROLLERS_PATH}/admin/"

mkdir -p "${COMPONENT_CONTROLLERS_PATH}/concerns"
mkdir -p "${COMPONENT_CONTROLLERS_PATH}/concerns/service_bot"


## concerns ##

mv -v "api/app/controllers/concerns/service_bot/pagination_concern.rb" "${COMPONENT_CONTROLLERS_PATH}/concerns/service_bot/"
mv -v "api/app/controllers/concerns/service_bot_concern.rb" "${COMPONENT_CONTROLLERS_PATH}/concerns/"


#---------------------------------API-Controllers--------------------------------------------------------
echo "Processing ${COMPONENT_NAME} API controllers"

COMPONENT_API_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/service_bot"

mkdir -p "${COMPONENT_API_CONTROLLERS_PATH}/channel/"

mv -v "api/app/controllers/channel/message/base_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/channel/"
sed -i '' 's/ApiApplicationController/ServiceBot::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/base_controller.rb"
sed -i '' '/module Channel/,/module Message/{s/module Channel/module ServiceBot/; s/module Message/module Channel/;}' "${COMPONENT_API_CONTROLLERS_PATH}/channel/base_controller.rb"

mv -v "api/app/controllers/channel/message_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/channel"
sed -i '' 's/Channel::MessageController/ServiceBot::Channel::MessageController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/message_controller.rb"
sed -i '' 's/Channel::Message::BaseController/ServiceBot::Channel::BaseController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/message_controller.rb"

mv -v "api/app/controllers/channel/service_bot/experience_base_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/channel"
sed -i '' 's/ApiApplicationController/ServiceBot::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/experience_base_controller.rb"
sed -i '' 's/module Channel/module TEMP_NAME/g; s/module ServiceBot/module Channel/g; s/module TEMP_NAME/module ServiceBot/g' "${COMPONENT_API_CONTROLLERS_PATH}/channel/experience_base_controller.rb"


mv -v "api/app/controllers/channel/service_bot/experience_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/channel"
sed -i '' 's/Channel::ServiceBot::ExperienceController/ServiceBot::Channel::ExperienceController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/experience_controller.rb"
sed -i '' 's/Channel::ServiceBot::ExperienceBaseController/ServiceBot::Channel::ExperienceBaseController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/experience_controller.rb"

mkdir -p "${COMPONENT_API_CONTROLLERS_PATH}/channel/service_catalog"
mv -v "api/app/controllers/channel/service_catalog/items_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/channel/service_catalog/"
sed -i '' 's/ApiApplicationController/ServiceBot::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/service_catalog/items_controller.rb"
sed -i '' 's/Channel::ServiceCatalog::ItemsController/ServiceBot::Channel::ServiceCatalog::ItemsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/service_catalog/items_controller.rb"


mv -v "api/app/controllers/channel/service_bot_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/channel"
sed -i '' 's/ApiApplicationController/ServiceBot::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/service_bot_controller.rb"
sed -i '' 's/Channel::ServiceBotController/ServiceBot::Channel::ServiceBotController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/service_bot_controller.rb"


mv -v "${APP_CONTROLLERS_PATH}/answer_bot/channel_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
sed -i '' 's/AnswerBot::ChannelController/ServiceBot::ChannelController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel_controller.rb"
sed -i '' 's/ApplicationController/::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel_controller.rb"


mv -v "api/app/controllers/channel/groups_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/channel"
sed -i '' 's/Channel::GroupsController/ServiceBot::Channel::GroupsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/groups_controller.rb"
sed -i '' 's/ApiApplicationController/ServiceBot::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/groups_controller.rb"

mv -v "api/app/controllers/channel/users_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/channel"
sed -i '' 's/Channel::UsersController/ServiceBot::Channel::UsersController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/users_controller.rb"
sed -i '' 's/ApiApplicationController/ServiceBot::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/users_controller.rb"

mv -v "api/app/controllers/channel/approvals_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/channel"
sed -i '' 's/Channel::ApprovalsController/ServiceBot::Channel::ApprovalsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/approvals_controller.rb"

mv -v "api/app/controllers/channel/agents_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/channel"
sed -i '' 's/Channel::AgentsController/ServiceBot::Channel::AgentsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/agents_controller.rb"
sed -i '' 's/ApiApplicationController/ServiceBot::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/agents_controller.rb"

mv -v "api/app/controllers/channel/departments_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/channel/"
sed -i '' 's/Channel::DepartmentsController/ServiceBot::Channel::DepartmentsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/departments_controller.rb"

mv -v "api/app/controllers/channel/freshchannel_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/channel/"
sed -i '' 's/Channel::FreshchannelController/ServiceBot::Channel::FreshchannelController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/freshchannel_controller.rb"
sed -i '' 's/ApiApplicationController/ServiceBot::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/freshchannel_controller.rb"


sed -i '' '/[[:<:]]ApiApplicationController[[:>:]]/ a\
  \  include ServiceBot::Engine.routes.url_helpers\
  \  include Rails.application.routes.url_helpers\


  ' "${COMPONENT_API_CONTROLLERS_PATH}/application_controller.rb"


#---------------------------------Workers----------------------------------------------------------

COMPONENT_WORKER_PATH="${COMPONENT_PATH}/app/workers"
readonly COMPONENT_WORKER_PATH

mkdir -p "${COMPONENT_WORKER_PATH}"
declare -a workers=("service_bot")

for worker in "${workers[@]}"; do
  mkdir -p "${COMPONENT_WORKER_PATH}/${worker}"
  cp -R "app/workers/${worker}" "${COMPONENT_WORKER_PATH}/"
done

declare -a answer_bot_workers=("freddy_feedback_worker" "inline_responder" "notifications_worker" "post_async_message_worker" "registration_worker" "service_bot_notifications_worker")

for worker in "${answer_bot_workers[@]}"; do
  cp -v "app/workers/answer_bot/${worker}.rb" "${COMPONENT_WORKER_PATH}/service_bot"
done

sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_WORKER_PATH}/service_bot/freddy_feedback_worker.rb"

sed -i '' 's/AnswerBot::InlineResponder/ServiceBot::InlineResponder/;' "${COMPONENT_WORKER_PATH}/service_bot/inline_responder.rb"
sed -i '' 's/AnswerBot::MessageHelper/ServiceBot::MessageHelper/;' "${COMPONENT_WORKER_PATH}/service_bot/inline_responder.rb"
sed -i '' 's/AnswerBot::MessageBlueprint/ServiceBot::MessageBlueprint/;' "${COMPONENT_WORKER_PATH}/service_bot/inline_responder.rb"
sed -i '' 's/AnswerBot::IntentFactory/ServiceBot::IntentFactory/;' "${COMPONENT_WORKER_PATH}/service_bot/inline_responder.rb"
sed -i '' 's/AnswerBot::Message/ServiceBot::ChannelMessage/;' "${COMPONENT_WORKER_PATH}/service_bot/inline_responder.rb"

sed -i '' 's/AnswerBot::NotificationsWorker/ServiceBot::NotificationsWorker/;' "${COMPONENT_WORKER_PATH}/service_bot/notifications_worker.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_WORKER_PATH}/service_bot/post_async_message_worker.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_WORKER_PATH}/service_bot/registration_worker.rb"
sed -i '' 's/AuthHelper/AuthorizationHelper/;' "${COMPONENT_WORKER_PATH}/service_bot/registration_worker.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_WORKER_PATH}/service_bot/service_bot_notifications_worker.rb"

# for backup workers


sed -i '' 's/AnswerBot::Constants::FREDDY_FEEDBACK_PAYLOAD_TYPE/ServiceBot::Constants::FREDDY_FEEDBACK_PAYLOAD_TYPE/;' app/workers/answer_bot/freddy_feedback_worker.rb

sed -i '' 's/AnswerBot::MessageHelper/ServiceBot::MessageHelper/;' app/workers/answer_bot/inline_responder.rb
sed -i '' 's/AnswerBot::MessageBlueprint/ServiceBot::MessageBlueprint/;' app/workers/answer_bot/inline_responder.rb
sed -i '' 's/AnswerBot::IntentFactory/ServiceBot::IntentFactory/;' app/workers/answer_bot/inline_responder.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::ChannelMessage/;' app/workers/answer_bot/inline_responder.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::ChannelMessage/;' app/workers/answer_bot/inline_responder.rb

sed -i '' 's/AnswerBot::MessageHelper/ServiceBot::MessageHelper/;' app/workers/answer_bot/notifications_worker.rb
sed -i '' 's/AAnswerBot::IntentFactory/ServiceBot::IntentFactory/;' app/workers/answer_bot/notifications_worker.rb
sed -i '' 's/AnswerBot::MessageBlueprint/ServiceBot::MessageBlueprint/;' app/workers/answer_bot/notifications_worker.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::ChannelMessage/;' app/workers/answer_bot/notifications_worker.rb
sed -i '' 's/AnswerBot::IntentFactory/ServiceBot::IntentFactory/;' app/workers/answer_bot/notifications_worker.rb

sed -i '' 's/AnswerBot::Requests::ActionHandler::AskFeedback/ServiceBot::Requests::ActionHandler::AskFeedback/;' app/workers/answer_bot/post_async_message_worker.rb

sed -i '' 's/AnswerBot::Constants/ServiceBot::Constants/;' app/workers/answer_bot/registration_worker.rb
sed -i '' 's/AnswerBot::AuthHelper/ServiceBot::AuthorizationHelper/;' app/workers/answer_bot/registration_worker.rb

###---------------------------------ERB----------------------------------------------------------

COMPONENT_ERB_PATH="${COMPONENT_PATH}/app/views"
readonly COMPONENT_ERB_PATH
mkdir -p "${COMPONENT_ERB_PATH}"

mkdir -p "${COMPONENT_ERB_PATH}/admin/virtual_agent"
mv -v "app/views/admin/virtual_agent" "${COMPONENT_ERB_PATH}/admin/"

mkdir -p "${COMPONENT_ERB_PATH}/service_bot"
mkdir -p "${COMPONENT_ERB_PATH}/service_bot/msteams_templates"
mkdir -p "${COMPONENT_ERB_PATH}/service_bot/slack_templates"
mkdir -p "${COMPONENT_ERB_PATH}/integrations/msteams"

mv -v "app/views/service_bot/msteams_templates" "${COMPONENT_ERB_PATH}/service_bot"
mv -v "app/views/service_bot/slack_templates" "${COMPONENT_ERB_PATH}/service_bot"
mv -v "app/views/integrations/msteams" "${COMPONENT_ERB_PATH}/integrations"

###---------------------------------Lib----------------------------------------------------------

COMPONENT_LIB_PATH="${COMPONENT_PATH}/lib"
readonly COMPONENT_LIB_PATH
mkdir -p "${COMPONENT_LIB_PATH}"

declare -a handlers=("actions" "approval" "channels" "complex_form" "event_handlers" "experience_handler" "freddy" "freddy_callback_handlers" "intents" "message" "notifications" "template_values" "validations")
mkdir -p "${COMPONENT_LIB_PATH}/service_bot"
for handler in "${handlers[@]}"; do
  mv -v "lib/service_bot/${handler}" "${COMPONENT_LIB_PATH}/service_bot"
done

sed -i '' 's/ServiceBot::ServicebotThread/ServicebotThread/;' "${COMPONENT_LIB_PATH}/service_bot/event_handlers/message_delivered.rb"

mv -v "lib/slack_block_kit_helpers" "${COMPONENT_LIB_PATH}/"
mv -v "lib/virtual_agent" "${COMPONENT_LIB_PATH}/"

mkdir -p "${COMPONENT_LIB_PATH}/integration_services/services/freddy"
mv -v "lib/integration_services/services/freddy" "${COMPONENT_LIB_PATH}/integration_services/services/"

mkdir -p "${COMPONENT_LIB_PATH}/integration_services/services/service_bot"
mv -v "lib/integration_services/services/service_bot" "${COMPONENT_LIB_PATH}/integration_services/services/"

mkdir -p "${COMPONENT_LIB_PATH}/integration_services/services/slack"
mv -v "lib/integration_services/services/slack" "${COMPONENT_LIB_PATH}/integration_services/services/"

mkdir -p "${COMPONENT_LIB_PATH}/integration_services/services/freshchannel"
mv -v "lib/integration_services/services/freshchannel" "${COMPONENT_LIB_PATH}/integration_services/services/"

mkdir -p "${COMPONENT_LIB_PATH}/integration_services/services/freshconnect"
mv -v "lib/integration_services/services/freshconnect" "${COMPONENT_LIB_PATH}/integration_services/services/"


declare -a config_handlers=("virtual_agent_config" "service_bot")

for config_handler in "${config_handlers[@]}"; do
  mv -v "lib/${config_handler}.rb" "${COMPONENT_LIB_PATH}/"
done


sed -i '' '/frozen_string_literal/ a\
\require "service_bot/engine"
  ' "${COMPONENT_LIB_PATH}/service_bot.rb"


## msteams
mkdir -p "${COMPONENT_LIB_PATH}/service_bot/msteams"

declare -a config_msteams_handlers=("notifications" "template_values")
for config_msteams_handler in "${config_msteams_handlers[@]}"; do
  mv -v "lib/service_bot/msteams/${config_msteams_handler}" "${COMPONENT_LIB_PATH}/service_bot/msteams/"
done

declare -a config_msteams_classes=("team_name" "workspace_app_connected" "buttons_helper" "channel_name" "fetch_group_tickets" "loading_intent_handler" "my_tickets" "show_assigned_tickets" "sr_created_message")
for config_msteams_class in "${config_msteams_classes[@]}"; do
  mv -v "lib/service_bot/msteams/${config_msteams_class}.rb" "${COMPONENT_LIB_PATH}/service_bot/msteams/"
done

## slack
mkdir -p "${COMPONENT_LIB_PATH}/service_bot/slack"

declare -a config_msteams_handlers=("notifications" "ticket_type")
for config_msteams_handler in "${config_msteams_handlers[@]}"; do
  mv -v "lib/service_bot/slack/${config_msteams_handler}" "${COMPONENT_LIB_PATH}/service_bot/slack/"
done

sed -i '' 's/ServiceBot::ServicebotThread/ServicebotThread/;' "${COMPONENT_LIB_PATH}/service_bot/slack/notifications/dm/notifications_helper.rb"

declare -a config_slack_classes=("ask_feedback" "channel_link" "deep_link_url_helper" "loading_intent_handler" "ticket_field_helper" "user_info")
for config_slack_class in "${config_slack_classes[@]}"; do
  mv -v "lib/service_bot/slack/${config_slack_class}.rb" "${COMPONENT_LIB_PATH}/service_bot/slack/"
done

declare -a config_common_classes=("long_text_splitter" "paragraph_splitter" "service_request_field_validator" "view_helper" "workspace_helper" "advice_payload" "auth" "channel_constants" "freddy_callback" "incident_fields" "loading_event")
for config_common_class in "${config_common_classes[@]}"; do
  mv -v "lib/service_bot/${config_common_class}.rb" "${COMPONENT_LIB_PATH}/service_bot/"
done


sed -i '' "s;# frozen_string_literal: true;# frozen_string_literal: true\nrequire Rails.root.join('lib/date_time_formatter');g" "${COMPONENT_LIB_PATH}/slack_block_kit_helpers/date_formatter.rb"

## answer bot lib classes

mkdir -p "${COMPONENT_LIB_PATH}/service_bot/blueprint_helpers"
mv -v "lib/answer_bot/blueprint_helpers/" "${COMPONENT_LIB_PATH}/service_bot/"
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/blueprint_helpers/ticket.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/msteams/service_request/ticket_confirmation/group.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/ticket/app/blueprints/ticket/ticket_blueprint.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/msteams/ticket_confirmation/message_helper.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/slack/open_requested_items_modal.rb



declare -a handlers=("account_domain_helper" "approval_helper" "form_fields_helper" "form_validation_helper" "incident_actions_helper" "note_helper" "notification_helper" "restriction_helper" "sr_actions_helper" "ticket_helper" "translations_helper" "user_helper")
mkdir -p "${COMPONENT_LIB_PATH}/service_bot/helpers"
for handler in "${handlers[@]}"; do
  mv -v "lib/answer_bot/helpers/${handler}.rb" "${COMPONENT_LIB_PATH}/service_bot/helpers/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_LIB_PATH}/service_bot/helpers/${handler}.rb"
done

mv -v "lib/answer_bot/helpers/response_helper.rb" "${COMPONENT_LIB_PATH}/service_bot/helpers/"
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' "${COMPONENT_LIB_PATH}/service_bot/helpers/response_helper.rb"



mkdir -p "${COMPONENT_LIB_PATH}/service_bot/helpers/ticket"
mv -v "lib/answer_bot/helpers/ticket/response_helper.rb" "${COMPONENT_LIB_PATH}/service_bot/helpers/ticket/"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_LIB_PATH}/service_bot/helpers/ticket/response_helper.rb"


declare -a intent_handlers=("interactive_action_intent" "notifications_intent" "static_actions_intent" "intent")
mkdir -p "${COMPONENT_LIB_PATH}/service_bot/intents"
for handler in "${intent_handlers[@]}"; do
  mv -v "lib/answer_bot/intents/${handler}.rb" "${COMPONENT_LIB_PATH}/service_bot/intents/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_LIB_PATH}/service_bot/intents/${handler}.rb"
done

mkdir -p "${COMPONENT_LIB_PATH}/service_bot/intents/response"
mv -v "lib/answer_bot/intents/response/default_card.rb" "${COMPONENT_LIB_PATH}/service_bot/intents/response/"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_LIB_PATH}/service_bot/intents/response/default_card.rb"

mv -v "lib/answer_bot/message/payload_factory.rb" "${COMPONENT_LIB_PATH}/service_bot/message/"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_LIB_PATH}/service_bot/message/payload_factory.rb"


declare -a requests_handlers=("channel_message" "message_extensions" "task_module")
mkdir -p "${COMPONENT_LIB_PATH}/service_bot/requests"
for handler in "${requests_handlers[@]}"; do
  mv -v "lib/answer_bot/requests/${handler}.rb" "${COMPONENT_LIB_PATH}/service_bot/requests/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_LIB_PATH}/service_bot/requests/${handler}.rb"
done

declare -a requests_action_handlers=("ask_feedback" "open_ticket_form" "open_workspace_form" "raise_incident" "raise_incident_in_portal" "raise_incident_in_teams")
mkdir -p "${COMPONENT_LIB_PATH}/service_bot/requests/action_handler"
for handler in "${requests_action_handlers[@]}"; do
  mv -v "lib/answer_bot/requests/action_handler/${handler}.rb" "${COMPONENT_LIB_PATH}/service_bot/requests/action_handler/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_LIB_PATH}/service_bot/requests/action_handler/${handler}.rb"
done

declare -a response_handlers=("card_response" "task_module_response" "text_response")
mkdir -p "${COMPONENT_LIB_PATH}/service_bot/responses"
for handler in "${response_handlers[@]}"; do
  mv -v "lib/answer_bot/responses/${handler}.rb" "${COMPONENT_LIB_PATH}/service_bot/responses/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_LIB_PATH}/service_bot/responses/${handler}.rb"
done


declare -a services=("ticket_reply" "ticket_private_note" "sr_place_order" "sr_form_handler" "change_private_note" "change_reply_note" "freddy_trace_handler" "incident_form_handler" "raise_incident" "request_handler" "save_approval_action")
mkdir -p "${COMPONENT_LIB_PATH}/service_bot/services"
for handler in "${services[@]}"; do
  mv -v "lib/answer_bot/services/${handler}.rb" "${COMPONENT_LIB_PATH}/service_bot/services/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_LIB_PATH}/service_bot/services/${handler}.rb"
done

declare -a services=("click_place_request" "click_raise_ticket" "do_nothing")
mkdir -p "${COMPONENT_LIB_PATH}/service_bot/services/freddy_trace"
for handler in "${services[@]}"; do
  mv -v "lib/answer_bot/services/freddy_trace/${handler}.rb" "${COMPONENT_LIB_PATH}/service_bot/services/freddy_trace/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_LIB_PATH}/service_bot/services/freddy_trace/${handler}.rb"
done


declare -a validators=("raise_incident_validation" "sr_place_order_validation")
mkdir -p "${COMPONENT_LIB_PATH}/service_bot/validators"
for handler in "${validators[@]}"; do
  mv -v "lib/answer_bot/validators/${handler}.rb" "${COMPONENT_LIB_PATH}/service_bot/validators/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_LIB_PATH}/service_bot/validators/${handler}.rb"
done


declare -a handlers=("va_notification" "template" "response_builder" "response" "request" "msteams_app_registration" "constants" "freddy_advice_payload" "intent_factory")
mkdir -p "${COMPONENT_LIB_PATH}/service_bot/"
for handler in "${handlers[@]}"; do
  mv -v "lib/answer_bot/${handler}.rb" "${COMPONENT_LIB_PATH}/service_bot/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_LIB_PATH}/service_bot/${handler}.rb"
done

mv -v "lib/answer_bot/auth_helper.rb" "${COMPONENT_LIB_PATH}/service_bot/authorization_helper.rb"
sed -i '' 's/AuthHelper/AuthorizationHelper/;' "${COMPONENT_LIB_PATH}/service_bot/authorization_helper.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_LIB_PATH}/service_bot/authorization_helper.rb"


mv -v "lib/answer_bot/message_helper.rb" "${COMPONENT_LIB_PATH}/service_bot/"
sed -i '' 's/AnswerBot::MessageHelper/ServiceBot::MessageHelper/;' "${COMPONENT_LIB_PATH}/service_bot/message_helper.rb"


mv -v "lib/answer_bot/message.rb" "${COMPONENT_LIB_PATH}/service_bot/channel_message.rb"
sed -i '' 's/AnswerBot::Message/ServiceBot::ChannelMessage/;' "${COMPONENT_LIB_PATH}/service_bot/channel_message.rb"

mv -v "lib/answer_bot/update_ticket_card.rb" "${COMPONENT_LIB_PATH}/service_bot/"
mv -v "lib/answer_bot/update_approval_card.rb" "${COMPONENT_LIB_PATH}/service_bot/"
sed -i '' 's/AnswerBot::Helpers::TranslationsHelper/ServiceBot::Helpers::TranslationsHelper/;' "${COMPONENT_LIB_PATH}/service_bot/update_ticket_card.rb"
sed -i '' 's/AnswerBot::Message/ServiceBot::Message/;' "${COMPONENT_LIB_PATH}/service_bot/update_ticket_card.rb"
sed -i '' 's/AnswerBot::UpdateTicketCard/ServiceBot::UpdateTicketCard/;' "${COMPONENT_LIB_PATH}/service_bot/update_ticket_card.rb"

sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' "${COMPONENT_LIB_PATH}/service_bot/update_approval_card.rb"
sed -i '' 's/AnswerBot::Message/ServiceBot::Message/;' "${COMPONENT_LIB_PATH}/service_bot/update_approval_card.rb"
sed -i '' 's/AnswerBot::Intents::InteractiveActionIntent/ServiceBot::Intents::InteractiveActionIntent/;' "${COMPONENT_LIB_PATH}/service_bot/update_approval_card.rb"
sed -i '' 's/AnswerBot::UpdateApprovalCard/ServiceBot::UpdateApprovalCard/;' "${COMPONENT_LIB_PATH}/service_bot/update_approval_card.rb"



## move V1 post actions

mkdir -p "${COMPONENT_LIB_PATH}/service_bot/actions/v1"
mv -v "lib/answer_bot/actions/post_message.rb" "${COMPONENT_LIB_PATH}/service_bot/actions/v1/"
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' "${COMPONENT_LIB_PATH}/service_bot/actions/v1/post_message.rb"

sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/msteams/template_values/solution_articles.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/msteams/template_values/service_items.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/msteams/template_values/hybrid.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/msteams/show_assigned_tickets.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/msteams/notifications/ticket_notification_helper.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/msteams/notifications/group/ticket_reply.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/msteams/notifications/group/ticket_property_update.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/msteams/notifications/approval_notification.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/msteams/my_tickets.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/msteams/fetch_group_tickets.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/v2/static_actions/show_my_tickets/group.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/v2/static_actions/show_my_tickets/dm.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/v2/static_actions/show_my_pending_tickets.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/v2/static_actions/show_my_closed_tickets.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/v2/static_actions/show_my_approvals.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/v2/static_actions/report_incident.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/feedback_meta_data.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/experience_handler/slack/approval/invalid_approval.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/experience_handler/slack/approval/invalid_approval.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/experience_handler/msteams/service_request/open_service_request_form.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/experience_handler/msteams/raise_ticket/open_incident_form.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/experience_handler/msteams/approval/invalid_approval.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/experience_handler/msteams/approval/approval_action.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/experience_handler/msteams/agent_filter_ticket.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/experience_handler/msteams/agent_filter_ticket.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/validators/sr_place_order_validation.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/validators/raise_incident_validation.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/update_ticket_card.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/update_approval_card.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/services/sr_form_handler.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/services/incident_form_handler.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/requests/task_module.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/requests/action_handler/raise_incident_in_teams.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/requests/action_handler/raise_incident_in_portal.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/requests/action_handler/raise_incident.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/requests/action_handler/open_ticket_form.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/message_helper.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/intents/static_actions_intent.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/intents/notifications_intent.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/intents/interactive_action_intent.rb
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' components/service_bot/lib/service_bot/intents/intent.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/msteams/change/add_private_note.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/slack/change/add_reply.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/msteams/raise_ticket/raise_ticket_in_teams.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/msteams/raise_ticket/submit_incident.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/slack/raise_ticket/create_ticket_action.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/msteams/approval/approval_action.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/slack/approval/approval_action.rb
sed -i '' 's/AnswerBot/ServiceBot/;' app/blueprints/catalog/item_blueprint.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/create_service_request_intent.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/msteams/service_request/submit_requested_items_form.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/slack/service_request/requested_item_modal_save.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/freddy_callback_handlers/slack/create_service_request_intent.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/msteams/conversations/add_private_note.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/slack/ticket_private_note/save_private_note.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/msteams/conversations/add_ticket_reply.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/slack/ticket_reply/add_reply.rb
sed -i '' 's/AnswerBot::AuthHelper/ServiceBot::AuthorizationHelper/;' components/service_bot/app/controllers/freddy/intents_controller.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/integration_services/services/freshchannel/msteams_channel_registerer.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/integration_services/services/freddy/updater.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/ticket/app/blueprints/ticket/ticket_blueprint.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/ticket/app/blueprints/ticket/note_blueprint.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/advice_payload.rb
sed -i '' 's/AnswerBot::MessageBlueprint/ServiceBot::MessageBlueprint/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/v1_static_actions_intent_handler.rb
sed -i '' 's/AnswerBot::IntentFactory/ServiceBot::IntentFactory/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/v1_static_actions_intent_handler.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::ChannelMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/v1_static_actions_intent_handler.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/msteams/loading_intent_handler.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/integration_services/services/service_bot/msteams_installation_handler.rb
sed -i '' 's/AnswerBot/ServiceBot/;' lib/workers/bulk_reply_to_tickets.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/notifications/note.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/notifications/ticket.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/app/controllers/service_bot/channel_controller.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/slack/ticket_update/update_ticket_properties.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/freddy/feedback/acl.rb

sed -i '' 's/AnswerBot::Message/ServiceBot::Message/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/solution_articles/v1_private_handler.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::Message/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/service_items/v1_private_handler.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::Message/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/hybrid/v1_private_handler.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::Message/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/smalltalk_intent/dm.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::Message/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/no_service_items.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::Message/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/no_solution_articles.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::Message/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/no_hybrid_results.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::Message/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/lower_plan_handler.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::Message/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/default.rb
sed -i '' 's/AnswerBot::RegistrationWorker/ServiceBot::RegistrationWorker/;' app/models/integrations/installed_application.rb
sed -i '' 's/AnswerBot::Helpers::UserHelper/ServiceBot::Helpers::UserHelper/;' app/models/user.rb
sed -i '' 's/AnswerBot::RegistrationWorker/ServiceBot::RegistrationWorker/;' lib/freshdesk_core/workspace_destroy.rb
sed -i '' 's/AnswerBot::RegistrationWorker/ServiceBot::RegistrationWorker/;' lib/freshdesk_core/model.rb

sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/no_solution_articles.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/msteams/loading_intent_handler.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/message/msteams/error_notifier.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/v1_static_actions_intent_handler.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/slack/unknown/dm/no_solution_articles.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/no_service_items.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/no_hybrid_results.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/lower_plan_handler.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/default.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/solution_articles_multiturn.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/solution_articles/v1_private_handler.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/solution_articles/v1_private_handler.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/smalltalk_intent/dm.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/service_items/v1_private_handler.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/hybrid/v1_private_handler.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/update_ticket_card.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/update_approval_card.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/requests/action_handler/ask_feedback.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/lib/service_bot/helpers/response_helper.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/app/workers/service_bot/msteams/notify_upgrade_to_admins.rb

sed -i '' 's/AnswerBot::Message/ServiceBot::ChannelMessage/;' "${COMPONENT_WORKER_PATH}/service_bot/inline_responder.rb"
sed -i '' 's/ServiceBot::Message/ServiceBot::ChannelMessage/;' components/service_bot/lib/service_bot/helpers/response_helper.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::ChannelMessage/;' components/service_bot/lib/service_bot/message_helper.rb

sed -i '' 's/AnswerBot::Constants/ServiceBot::Constants/;' components/service_bot/lib/service_bot/message_helper.rb
sed -i '' 's/AnswerBot::MessageBlueprint/ServiceBot::MessageBlueprint/;' components/service_bot/lib/service_bot/message_helper.rb
sed -i '' 's/AnswerBot::FreddyAdvicePayload/ServiceBot::FreddyAdvicePayload/;' components/service_bot/lib/service_bot/message_helper.rb
sed -i '' 's/AnswerBot::InlineResponder/ServiceBot::InlineResponder/;' components/service_bot/lib/service_bot/message_helper.rb
sed -i '' 's/AnswerBot::Intents::Intent/ServiceBot::Intents::Intent/;' components/service_bot/lib/service_bot/message_helper.rb

sed -i '' 's/AnswerBot::MessageHelper/ServiceBot::MessageHelper/;' "${COMPONENT_WORKER_PATH}/service_bot/notifications_worker.rb"
sed -i '' 's/AAnswerBot::IntentFactory/ServiceBot::IntentFactory/;' "${COMPONENT_WORKER_PATH}/service_bot/notifications_worker.rb"
sed -i '' 's/AnswerBot::MessageBlueprint/ServiceBot::MessageBlueprint/;' "${COMPONENT_WORKER_PATH}/service_bot/notifications_worker.rb"
sed -i '' 's/AnswerBot::Message/ServiceBot::ChannelMessage/;' "${COMPONENT_WORKER_PATH}/service_bot/notifications_worker.rb"
sed -i '' 's/AnswerBot::IntentFactory/ServiceBot::IntentFactory/;' "${COMPONENT_WORKER_PATH}/service_bot/notifications_worker.rb"
sed -i '' 's/AnswerBot::Request/ServiceBot::Request/;' components/service_bot/lib/service_bot/requests/message_extensions.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/integration_services/services/service_bot/event_handlers/user_app_connected.rb
sed -i '' 's/AnswerBot::Message::PayloadFactory/ServiceBot::Message::PayloadFactory/;' components/service_bot/app/workers/service_bot/msteams/notify_upgrade_to_admins.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/channels/confirmation_message.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/msteams/change/add_reply.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/msteams/ticket_private_note/add_private_note.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/slack/change/add_private_note.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/experience_handler/slack/ticket_private_note/add_private_note.rb

sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/notifications/common_notification_methods.rb

sed -i '' 's/AnswerBot::Message::PayloadFactory/ServiceBot::Message::PayloadFactory/;' components/service_bot/lib/service_bot/freddy_callback_handlers/msteams/solution_articles_multiturn.rb
sed -i '' 's/AnswerBot::Message::PayloadFactory/ServiceBot::Message::PayloadFactory/;' components/service_bot/lib/service_bot/message/msteams/error_notifier.rb


declare -a feedback_handlers=("why_not_helpful" "validation_failure" "ticket_created" "solution_suggestions_feedback" "solution_read_more_clicked" "service_request_created" "search_solution_articles_freddy_ui_action" "search_service_items_freddy_ui_action" "search_on_portal" "search_item_on_portal" "search_article_on_portal" "search_article_on_portal" "hybrid_response_acl" "browse_service_catalog_clicked" "click_place_request" "click_raise_ticket")
for handler in "${feedback_handlers[@]}"; do
  sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/lib/service_bot/freddy/feedback/${handler}.rb
done


sed -i '' 's/AuthHelper/AuthorizationHelper/;' "${COMPONENT_LIB_PATH}/service_bot/msteams_app_registration.rb"

sed -i '' 's/AnswerBot::ResponseBuilder/ServiceBot::ResponseBuilder/;' "${COMPONENT_LIB_PATH}/service_bot/helpers/response_helper.rb"
sed -i '' 's/AnswerBot::MessageBlueprint/ServiceBot::MessageBlueprint/;' "${COMPONENT_LIB_PATH}/service_bot/helpers/response_helper.rb"
sed -i '' 's/AnswerBot::Intents::InteractiveActionIntent/ServiceBot::Intents::InteractiveActionIntent/;' "${COMPONENT_LIB_PATH}/service_bot/helpers/response_helper.rb"
sed -i '' 's/AnswerBot::Message/ServiceBot::ChannelMessage/;' "${COMPONENT_LIB_PATH}/service_bot/helpers/response_helper.rb"


sed -i '' "s|JSON.parse(File.read(\"config/answer_bot/templates/#{@template}.json\"))|JSON.parse(File.read(\"components/service_bot/config/service_bot/templates/#{@template}.json\"))|;" "${COMPONENT_LIB_PATH}/service_bot/template.rb"


sed -i '' 's/ANSWER_BOT_TEMPLATES/answer_bot_templates/;' "${COMPONENT_LIB_PATH}/service_bot/template.rb"


sed -i '' '/[[:<:]]private[[:>:]]/ a\
  \
  \def answer_bot_templates\
  \ YAML::load_file(File.join(Rails.root, "components", "service_bot", "config", "service_bot", "msteam_templates.yml")).symbolize_keys\
  \end
  ' "${COMPONENT_LIB_PATH}/service_bot/template.rb"


###---------------------------------Blueprint----------------------------------------------------------


COMPONENT_BLUEPRINT_PATH="${COMPONENT_PATH}/app/blueprints"
readonly COMPONENT_BLUEPRINT_PATH
mkdir -p "${COMPONENT_BLUEPRINT_PATH}/service_bot"

mv -v "app/blueprints/answer_bot/message_blueprint.rb" "${COMPONENT_BLUEPRINT_PATH}/service_bot/"
mv -v "app/blueprints/answer_bot/task_module_blueprint.rb" "${COMPONENT_BLUEPRINT_PATH}/service_bot/"
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/app/blueprints/service_bot/message_blueprint.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/app/blueprints/service_bot/task_module_blueprint.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/itil/app/blueprints/itil/note_blueprint.rb

##---------------------------------Config----------------------------------------------------------

COMPONENT_CONFIG_PATH="${COMPONENT_PATH}/config"
readonly COMPONENT_CONFIG_PATH
mkdir -p "${COMPONENT_CONFIG_PATH}"

mv -v "config/initializers/slack_block_kit.rb" "${COMPONENT_CONFIG_PATH}/"

mkdir -p "${COMPONENT_CONFIG_PATH}/service_bot"
mkdir -p "${COMPONENT_CONFIG_PATH}/service_bot/manifest"
mkdir -p "${COMPONENT_CONFIG_PATH}/service_bot/templates"

mv -v "config/answer_bot/manifest/" "${COMPONENT_CONFIG_PATH}/service_bot/"
mv -v "config/answer_bot/templates/" "${COMPONENT_CONFIG_PATH}/service_bot/"
mv -v "config/answer_bot/msteam_templates.yml" "${COMPONENT_CONFIG_PATH}/service_bot/"

sed -i '' "/ANSWER_BOT_TEMPLATES = YAML::load_file(File.join(Rails.root, 'config', 'answer_bot', 'msteam_templates.yml')).symbolize_keys/d" "config/helpdesk/initializers/load_config.rb"



#
###---------------------------------Specs----------------------------------------------------------
COMPONENT_SPECS_PATH="${COMPONENT_PATH}/spec"
readonly COMPONENT_SPECS_PATH
mkdir -p "${COMPONENT_SPECS_PATH}"

## controllers
mkdir -p "${COMPONENT_SPECS_PATH}/controllers"
mkdir -p "${COMPONENT_SPECS_PATH}/controllers/service_bot"

mv -v "spec/controllers/answer_bot/channel_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/service_bot/"
sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/answer_bot_helper.rb');g" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel_controller_spec.rb"
sed -i '' 's/AnswerBot::ChannelController/ServiceBot::ChannelController/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel_controller_spec.rb"

mkdir -p "${COMPONENT_SPECS_PATH}/controllers/freddy"
mv -v "spec/controllers/service_bot/freddy/" "${COMPONENT_SPECS_PATH}/controllers/"
sed -i '' 's/ServiceBot::Freddy::IntentsController/Freddy::IntentsController/;' "${COMPONENT_SPECS_PATH}/controllers/freddy/intents_controller_spec.rb"


mkdir -p "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel"
mv -v "spec/api/controllers/channel/message_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/"
sed -i '' 's/Channel::MessageController/ServiceBot::Channel::MessageController/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/message_controller_spec.rb"
sed -i '' 's/Channel::Message::BaseController/ServiceBot::Channel::BaseController/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/message_controller_spec.rb"
sed -i '' "s;require Rails.root.join('test/api/helpers/channel/message_test_helper.rb');require(Rails.root.join('components/service_bot/test/helpers/service_bot/message_test_helper.rb'));g" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/message_controller_spec.rb"
sed -i '' 's/Channel::MessageTestHelper/ServiceBot::MessageTestHelper/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/message_controller_spec.rb"

mv -v "spec/support/experience_helper.rb" "${COMPONENT_SPECS_PATH}/helpers/"
mv -v "spec/support/answer_bot_helper.rb" "${COMPONENT_SPECS_PATH}/helpers/"

mv -v "spec/api/controllers/channel/service_bot/experience_base_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/"
sed -i '' 's/Channel::ServiceBot::ExperienceBaseController/ServiceBot::Channel::ExperienceBaseController/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/experience_base_controller_spec.rb"

mv -v "spec/api/controllers/channel/service_bot/experience_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/"
sed -i '' 's/Channel::ServiceBot::ExperienceController/ServiceBot::Channel::ExperienceController/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/experience_controller_spec.rb"

mkdir -p "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/service_catalog"
mv -v "spec/api/controllers/channel/service_bot_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/"
mv -v "spec/api/controllers/channel/service_catalog/items_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/service_catalog/"
sed -i '' 's/Channel/ServiceBot::Channel/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/service_bot_controller_spec.rb"
sed -i '' 's/Channel/ServiceBot::Channel/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/service_catalog/items_controller_spec.rb"

mkdir "${COMPONENT_SPECS_PATH}/controllers/admin/"
mv -v "spec/controllers/admin/virtual_agent_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/admin/"

mkdir "${COMPONENT_SPECS_PATH}/controllers/integrations/"
mkdir "${COMPONENT_SPECS_PATH}/controllers/integrations/service_bot"
mv -v "spec/controllers/integrations/service_bot/slack_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/integrations/service_bot/"
sed -i '' "s;require_relative './slack_installation_helper.rb';require(Rails.root.join('spec/controllers/integrations/service_bot/slack_installation_helper'));g" "${COMPONENT_SPECS_PATH}/controllers/integrations/service_bot/slack_controller_spec.rb"

mv -v "spec/controllers/itil/integrations/msteams_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/integrations/"

sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/answer_bot_helper.rb');g" "${COMPONENT_SPECS_PATH}/controllers/freddy/intents_controller_spec.rb"
sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/experience_helper.rb');g" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/experience_controller_spec.rb"

sed -i '' '/[[:<:]]RSpec.describe ServiceBot::Channel::ExperienceController, type: :controller do[[:>:]]/ a\
  \routes { ServiceBot::Engine.routes }\
  ' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/experience_controller_spec.rb"

sed -i '' '/[[:<:]]RSpec.describe ServiceBot::Channel::MessageController, type: :controller, v2_controller: true do[[:>:]]/ a\
  \routes { ServiceBot::Engine.routes }\
  ' "components/service_bot/spec/controllers/service_bot/channel/message_controller_spec.rb"

sed -i '' '/[[:<:]]RSpec.describe ServiceBotController, type: :controller, v2_controller: true do[[:>:]]/ a\
    \routes { ServiceBot::Engine.routes }\
' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/service_bot_controller_spec.rb"

sed -i '' '/[[:<:]]RSpec.describe ItemsController, type: :controller, v2_controller: true do[[:>:]]/ a\
      \routes { ServiceBot::Engine.routes }\
' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/service_catalog/items_controller_spec.rb"


mv -v "spec/api/controllers/channel/users_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/"
sed -i '' '/[[:<:]]RSpec.describe UsersController, type: :controller, v2_controller: true do[[:>:]]/ a\
    \routes { ServiceBot::Engine.routes }\
' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/users_controller_spec.rb"
sed -i '' 's/Channel/ServiceBot::Channel/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/users_controller_spec.rb"

mv -v "spec/api/controllers/channel/groups_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/"
sed -i '' '/[[:<:]]RSpec.describe GroupsController, type: :controller, v2_controller: true do[[:>:]]/ a\
    \routes { ServiceBot::Engine.routes }\
' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/groups_controller_spec.rb"
sed -i '' 's/Channel/ServiceBot::Channel/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/groups_controller_spec.rb"

mv -v "spec/api/controllers/channel/departments_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/"
sed -i '' '/[[:<:]]RSpec.describe DepartmentsController, type: :controller, v2_controller: true do[[:>:]]/ a\
    \routes { ServiceBot::Engine.routes }\
' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/departments_controller_spec.rb"
sed -i '' 's/Channel/ServiceBot::Channel/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/departments_controller_spec.rb"

mv -v "spec/api/controllers/channel/approvals_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/"
sed -i '' '/[[:<:]]RSpec.describe ApprovalsController, type: :controller, v2_controller: true do[[:>:]]/ a\
    \routes { ServiceBot::Engine.routes }\
' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/approvals_controller_spec.rb"
sed -i '' 's/Channel/ServiceBot::Channel/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/approvals_controller_spec.rb"

mv -v "spec/api/controllers/channel/agents_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/"
sed -i '' '/[[:<:]]RSpec.describe AgentsController, type: :controller, v2_controller: true do[[:>:]]/ a\
    \routes { ServiceBot::Engine.routes }\
' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/agents_controller_spec.rb"
sed -i '' 's/Channel/ServiceBot::Channel/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/agents_controller_spec.rb"

mv -v "spec/api/controllers/channel/freshchannel_controller_spec.rb" "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/"
sed -i '' '/[[:<:]]RSpec.describe FreshchannelController, type: :controller, v2_controller: true do[[:>:]]/ a\
    \routes { ServiceBot::Engine.routes }\
' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/freshchannel_controller_spec.rb"
sed -i '' 's/Channel/ServiceBot::Channel/;' "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/freshchannel_controller_spec.rb"


### libs
mkdir -p "${COMPONENT_SPECS_PATH}/lib"
mv -v "spec/lib/slack_block_kit_helpers/" "${COMPONENT_SPECS_PATH}/lib/"
mv -v "spec/lib/virtual_agent/" "${COMPONENT_SPECS_PATH}/lib/"


declare -a handlers=("actions" "complex_form" "event_handlers" "experience_handler" "freddy" "freddy_callback_handlers" "intents" "message" "validations")
mkdir -p "${COMPONENT_SPECS_PATH}/lib/service_bot"
for handler in "${handlers[@]}"; do
  mv -v "spec/lib/service_bot/${handler}" "${COMPONENT_SPECS_PATH}/lib/service_bot/"
done

sed -i '' 's/ServiceBot::ServicebotThread/ServicebotThread/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/event_handlers/message_delivered_spec.rb"

mkdir -p "${COMPONENT_SPECS_PATH}/lib/integration_services/services/freddy"
mv -v "spec/lib/integration_services/services/freddy" "${COMPONENT_SPECS_PATH}/lib/integration_services/services/"

mkdir -p "${COMPONENT_SPECS_PATH}/lib/integration_services/services/service_bot"
mv -v "spec/lib/integration_services/services/service_bot" "${COMPONENT_SPECS_PATH}/lib/integration_services/services/"

mkdir -p "${COMPONENT_SPECS_PATH}/lib/integration_services/services/freshchannel"
mv -v "spec/lib/integration_services/services/freshchannel" "${COMPONENT_SPECS_PATH}/lib/integration_services/services/"

mkdir -p "${COMPONENT_SPECS_PATH}/lib/integration_services/services/freshconnect"
mv -v "spec/lib/integration_services/services/freshconnect" "${COMPONENT_SPECS_PATH}/lib/integration_services/services/"

## msteams
mkdir -p "${COMPONENT_SPECS_PATH}/lib/service_bot/msteams"
mv -v "spec/lib/service_bot/msteams/notifications" "${COMPONENT_SPECS_PATH}/lib/service_bot/msteams/"

declare -a config_msteams_classes=("workspace_app_connected_spec" "team_name_spec" "sr_created_message_spec" "show_assigned_tickets_spec" "requested_tickets_expected_payload_helper" "my_tickets_spec" "buttons_helper_spec" "channel_name_spec" "fetch_group_tickets_spec" "loading_intent_handler_spec")
for config_msteams_class in "${config_msteams_classes[@]}"; do
  mv -v "spec/lib/service_bot/msteams/${config_msteams_class}.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/msteams/"
done

## slack
mkdir -p "${COMPONENT_SPECS_PATH}/lib/service_bot/slack"

declare -a config_slack_handlers=("notifications" "ticket_type")
for config_slack_handler in "${config_slack_handlers[@]}"; do
  mv -v "spec/lib/service_bot/slack/${config_slack_handler}" "${COMPONENT_SPECS_PATH}/lib/service_bot/slack/"
done

sed -i '' 's/ServiceBot::ServicebotThread/ServicebotThread/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/slack/notifications/dm/ticket_reply_spec.rb"
sed -i '' 's/ServiceBot::ServicebotThread/ServicebotThread/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/slack/notifications/dm/ticket_status_change_spec.rb"

declare -a config_slack_classes=("ask_feedback_spec" "channel_link_spec" "deep_link_url_helper_spec" "loading_intent_handler_spec" "ask_feedback_helper" "model_state_helper_spec")
for config_slack_class in "${config_slack_classes[@]}"; do
  mv -v "spec/lib/service_bot/slack/${config_slack_class}.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/slack/"
done

declare -a config_common_classes=("paragraph_splitter" "service_request_field_validator" "view_helper" "freddy_callback" "advice_payload")
for config_common_class in "${config_common_classes[@]}"; do
  mv -v "spec/lib/service_bot/${config_common_class}_spec.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/"
done

## specs

mkdir -p  "${COMPONENT_SPECS_PATH}/lib/service_bot/helpers/"
mv -v "spec/lib/answer_bot/helpers/response_helper_spec.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/helpers/"
sed -i '' 's/AnswerBot::Helpers/ServiceBot::Helpers/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/helpers/response_helper_spec.rb"

sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/spec/lib/service_bot/msteams/my_tickets_spec.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/spec/lib/service_bot/experience_handler/slack/ticket_update/update_ticket_properties_spec.rb


mkdir -p  "${COMPONENT_SPECS_PATH}/lib/service_bot/intents/"
mv -v "spec/lib/answer_bot/intents/static_actions_intent_spec.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/intents/"
mv -v "spec/lib/answer_bot/intents/interactive_action_intent_spec.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/intents/"


sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/intents/static_actions_intent_spec.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/intents/interactive_action_intent_spec.rb"

sed -i '' 's/AnswerBot/ServiceBot/;' "components/ticket/spec/controllers/helpdesk/workspace_ticket_types_spec.rb"



declare -a requests_handlers=("channel_message" "message_extensions" "task_module")
mkdir -p "${COMPONENT_SPECS_PATH}/lib/service_bot/requests"
for handler in "${requests_handlers[@]}"; do
  mv -v "spec/lib/answer_bot/requests/${handler}_spec.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/requests/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/requests/${handler}_spec.rb"
done

declare -a requests_action_handlers=("ask_feedback" "open_ticket_form" "open_workspace_form" "raise_incident" "raise_incident_in_portal" "raise_incident_in_teams")
mkdir -p "${COMPONENT_SPECS_PATH}/lib/service_bot/requests/action_handler"
for handler in "${requests_action_handlers[@]}"; do
  mv -v "spec/lib/answer_bot/requests/action_handler/${handler}_spec.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/requests/action_handler/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/requests/action_handler/${handler}_spec.rb"
done

declare -a services=("raise_incident" "request_handler" "sr_place_order" "ticket_private_note" "ticket_reply")
mkdir -p "${COMPONENT_SPECS_PATH}/lib/service_bot/services"
for handler in "${services[@]}"; do
  mv -v "spec/lib/answer_bot/services/${handler}_spec.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/services/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/services/${handler}_spec.rb"
done

declare -a services_handlers=("click_place_request" "click_raise_ticket" "do_nothing")
mkdir -p "${COMPONENT_SPECS_PATH}/lib/service_bot/services/freddy_trace"
for handler in "${services_handlers[@]}"; do
  mv -v "spec/lib/answer_bot/services/freddy_trace/${handler}_spec.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/services/freddy_trace/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/services/freddy_trace/${handler}_spec.rb"
done


declare -a handlers=("freddy_advice_payload_spec" "msteams_app_registration_spec" "update_approval_card_helper" "update_approval_card_spec" "update_ticket_card_helper" "update_ticket_card_spec")
mkdir -p "${COMPONENT_SPECS_PATH}/lib/service_bot/services/freddy_trace"
for handler in "${handlers[@]}"; do
  mv -v "spec/lib/answer_bot/${handler}.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/"
  sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/${handler}.rb"
done

mv -v "spec/lib/answer_bot/message_spec.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/channel_message_spec.rb"
sed -i '' 's/AnswerBot::Message/ServiceBot::ChannelMessage/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/channel_message_spec.rb"
sed -i '' 's/AnswerBot::ResponseBuilder/ServiceBot::ResponseBuilder/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/channel_message_spec.rb"



mkdir -p "${COMPONENT_SPECS_PATH}/lib/service_bot/actions/v1"
mv -v "spec/lib/answer_bot/actions/post_message_spec.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/actions/v1"
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/actions/v1/post_message_spec.rb"

mv -v "spec/lib/answer_bot/message/payload_factory_spec.rb" "${COMPONENT_SPECS_PATH}/lib/service_bot/message/"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/message/payload_factory_spec.rb"



sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/spec/lib/service_bot/experience_handler/msteams/raise_ticket/submit_incident_spec.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/spec/lib/service_bot/experience_handler/slack/raise_ticket/create_ticket_action_spec.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/spec/lib/service_bot/experience_handler/slack/approval/action/not_saved_spec.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/spec/lib/service_bot/experience_handler/msteams/approval/approval_action_spec.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/spec/lib/service_bot/experience_handler/slack/approval/approval_action_spec.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/spec/lib/service_bot/experience_handler/msteams/service_request/requested_item_form_save_spec.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/msteams/create_service_request_intent_spec.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/slack/create_service_request_intent_spec.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/spec/lib/service_bot/msteams/notifications/ticket_notification_expected_payload_helper.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/spec/controllers/integrations/msteams_controller_spec.rb
sed -i '' 's/AnswerBot/ServiceBot/;' components/service_bot/spec/lib/integration_services/services/service_bot/msteams_installation_handler_spec.rb

sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/message/msteams/error_notifier_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/msteams/v1_static_actions_intent_handler_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/msteams/v1_private_handler_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/no_solution_articles_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/no_service_items_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/no_hybrid_results_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/lower_plan_handler_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/msteams/unknown_intent/default_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/slack/solution_articles_multiturn_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/msteams/solution_articles/v1_private_handler_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/msteams/smalltalk_intent/dm_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/msteams/service_items/v1_private_handler_spec.rb
sed -i '' 's/ServiceBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/update_ticket_card_spec.rb
sed -i '' 's/ServiceBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/update_approval_card_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/requests/action_handler/ask_feedback_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/helpers/response_helper_spec.rb

sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/lib/service_bot/freddy_callback_handlers/msteams/solution_articles_multiturn_spec.rb


## workers
mkdir -p "${COMPONENT_SPECS_PATH}/workers"
cp -R "spec/workers/service_bot" "${COMPONENT_SPECS_PATH}/workers"

mkdir -p "${COMPONENT_SPECS_PATH}/workers/service_bot/msteams"
mkdir -p "${COMPONENT_SPECS_PATH}/workers/service_bot/experience_handler"

cp -R "spec/app/workers/service_bot/msteams" "${COMPONENT_SPECS_PATH}/workers/service_bot/"
cp -R "spec/app/workers/service_bot/experience_handler" "${COMPONENT_SPECS_PATH}/workers/service_bot/"


declare -a answer_bot_worker_spec=("freddy_feedback_worker" "inline_responder" "notifications_worker" "post_async_message_worker" "registration_worker" "service_bot_notification_worker")
for worker in "${answer_bot_worker_spec[@]}"; do
  cp -v "spec/workers/answer_bot/${worker}_spec.rb" "${COMPONENT_SPECS_PATH}/workers/service_bot/"
done

sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/workers/service_bot/freddy_feedback_worker_spec.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/workers/service_bot/inline_responder_spec.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/workers/service_bot/notifications_worker_spec.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/workers/service_bot/post_async_message_worker_spec.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/workers/service_bot/registration_worker_spec.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/workers/service_bot/service_bot_notification_worker_spec.rb"

sed -i '' 's/AnswerBot::Intents::InteractiveActionIntent/ServiceBot::Intents::InteractiveActionIntent/;' spec/workers/answer_bot/inline_responder_spec.rb
sed -i '' 's/AnswerBot::Message/ServiceBot::ChannelMessage/;' spec/workers/answer_bot/inline_responder_spec.rb
sed -i '' 's/AnswerBot::Requests::ActionHandler::AskFeedback/ServiceBot::Requests::ActionHandler::AskFeedback/;' spec/workers/answer_bot/post_async_message_worker_spec.rb
sed -i '' 's/AnswerBot::Intents::StaticActionsIntent/ServiceBot::Intents::StaticActionsIntent/;' spec/workers/answer_bot/inline_responder_spec.rb



## models
mkdir -p "${COMPONENT_SPECS_PATH}/models"
mv -v "spec/models/servicebot_mappings_spec.rb" "${COMPONENT_SPECS_PATH}/models/"
mv -v "spec/support/servicebot_mappings_helper.rb" "${COMPONENT_SPECS_PATH}/helpers/"
mv -v "spec/models/servicebot_thread_spec.rb" "${COMPONENT_SPECS_PATH}/models/"
sed -i '' 's/ServiceBot::ServicebotThread/ServicebotThread/;' "${COMPONENT_SPECS_PATH}/models/servicebot_thread_spec.rb"

#sed -i '' "/require 'group_helper'/d" "${COMPONENT_SPECS_PATH}/helpers/servicebot_mappings_helper.rb"

sed -i '' '/require_relative.*group_helper/d' "${COMPONENT_SPECS_PATH}/helpers/servicebot_mappings_helper.rb"


## views
mkdir -p "${COMPONENT_SPECS_PATH}/views"
mv -v "spec/views/service_bot" "${COMPONENT_SPECS_PATH}/views/"



sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/event_handlers/msteams/group_deleted_spec.rb"
sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/experience_handler/msteams/agent_filter_ticket_spec.rb"
sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/experience_handler/msteams/associate_group_channel_spec.rb"
sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/experience_handler/msteams/fetch_group_tickets_spec.rb"
sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/msteams/fetch_group_tickets_spec.rb"

sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/freddy_callback_handlers/msteams/v2/static_actions/show_my_tickets/group_spec.rb"
sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/freddy_callback_handlers/msteams/v2/static_actions/show_specific_ticket/group_spec.rb"
sed -i '' "s;require 'rails_helper';require 'rails_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/message/msteams/group/associate_handler_spec.rb"
sed -i '' "s;require 'rails_helper';require 'rails_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/message/msteams/group/dissociate_handler_spec.rb"
sed -i '' "s;require 'rails_helper';require 'rails_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/message/msteams/group/fetch_group_tickets_spec.rb"
sed -i '' "s;require 'rails_helper';require 'rails_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/message/msteams/group/fetch_tickets_spec.rb"

sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/msteams/notifications/group/ticket_assigned_group_spec.rb"
sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/msteams/notifications/group/ticket_property_update_spec.rb"
sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/msteams/notifications/group/ticket_reply_spec.rb"

sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/lib/service_bot/msteams/notifications/group_handler_spec.rb"
sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/workers/service_bot/msteams/save_hodor_group_channel_mappings_spec.rb"

sed -i '' "s;require 'spec_helper';require 'spec_helper'\nrequire Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb');g" "${COMPONENT_SPECS_PATH}/models/servicebot_mappings_spec.rb"


## update references for answer bot workers to service bot

sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/freddy/feedback/search_service_items_freddy_ui_action_spec.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/freddy/feedback/search_solution_articles_freddy_ui_action_spec.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "${COMPONENT_SPECS_PATH}/lib/service_bot/freddy/feedback/validation_failure_spec.rb"

sed -i '' 's/AnswerBot/ServiceBot/;' "components/ticket/spec/models/helpdesk/note_spec.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "components/ticket/spec/models/helpdesk/ticket_spec.rb"
sed -i '' 's/AnswerBot/ServiceBot/;' "components/service_bot/spec/lib/service_bot/msteams/notifications/ticket_update_notification_spec.rb"

sed -i '' 's/AnswerBot/ServiceBot/;' "components/service_bot/spec/lib/service_bot/requests/action_handler/raise_incident_spec.rb"

sed -i '' 's/ServiceBot::Message/ServiceBot::ChannelMessage/;' "${COMPONENT_SPECS_PATH}/workers/service_bot/inline_responder_spec.rb"

sed -i '' 's/AnswerBot::Helpers::AccountDomainHelper/ServiceBot::Helpers::AccountDomainHelper/;' components/service_bot/spec/lib/service_bot/slack/notifications/dm/approval_notification_helper.rb


mv -v "components/asset/spec/workers/notify_upgrade_to_admins_spec.rb" components/service_bot/spec/workers/service_bot/msteams/
mv -v "components/asset/spec/workers/oauth_v2_migration_notification_worker_spec.rb" components/service_bot/spec/workers/service_bot/msteams/

sed -i '' 's/AnswerBot::Message::PayloadFactory/ServiceBot::Message::PayloadFactory/;' components/service_bot/spec/workers/service_bot/msteams/notify_upgrade_to_admins_spec.rb
sed -i '' 's/AnswerBot::Actions::PostMessage/ServiceBot::Actions::V1::PostMessage/;' components/service_bot/spec/workers/service_bot/msteams/notify_upgrade_to_admins_spec.rb

sed -i '' "s;require_relative '../spec_helper';require 'spec_helper';g" components/service_bot/spec/workers/service_bot/msteams/notify_upgrade_to_admins_spec.rb
sed -i '' "s;require_relative '../spec_helper';require 'spec_helper';g" components/service_bot/spec/workers/service_bot/msteams/oauth_v2_migration_notification_worker_spec.rb



###---------------------------------Minitests----------------------------------------------------------

COMPONENT_TEST_PATH="${COMPONENT_PATH}/test"
mkdir -p "${COMPONENT_TEST_PATH}"

mv -v "scripts/files/service_bot/test_helper.rb" "${COMPONENT_TEST_PATH}/"

mkdir -p "${COMPONENT_TEST_PATH}/controllers/service_bot/channel"
mkdir -p "${COMPONENT_TEST_PATH}/helpers/service_bot"

mv -v "test/api/functional/channel/message_controller_test.rb" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/"
sed -i '' 's/Channel::MessageControllerTest/ServiceBot::Channel::MessageControllerTest/;' "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/message_controller_test.rb"
sed -i '' "s;require_relative '../../test_helper';require_relative '../../../test_helper';g" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/message_controller_test.rb"
sed -i '' 's/Channel::MessageTestHelper/ServiceBot::MessageTestHelper/;' "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/message_controller_test.rb"
sed -i '' "s;require 'sidekiq/testing';require 'sidekiq/testing'\nrequire Rails.root.join('components/service_bot/test/helpers/service_bot/message_test_helper.rb');g" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/message_controller_test.rb"

mv -v "test/api/helpers/channel/message_test_helper.rb" "${COMPONENT_TEST_PATH}/helpers/service_bot/"
sed -i '' 's/Channel::MessageTestHelper/ServiceBot::MessageTestHelper/;' "${COMPONENT_TEST_PATH}/helpers/service_bot/message_test_helper.rb"

mv -v "test/app/controllers/channel/service_bot/experience_controller_test.rb" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/"
sed -i '' 's/Channel/ServiceBot::Channel/;' "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/experience_controller_test.rb"
sed -i '' 's/ServiceBot::ExperienceControllerTest/ExperienceControllerTest/;' "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/experience_controller_test.rb"
sed -i '' "s;require_relative '../../../../api/test_helper';require_relative '../../../test_helper';g" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/experience_controller_test.rb"
sed -i '' 's/MessageTestHelper/ServiceBot::MessageTestHelper/;' "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/experience_controller_test.rb"
sed -i '' "s;require_relative '../../../test_helper';require_relative '../../../test_helper'\nrequire Rails.root.join('components/service_bot/test/helpers/service_bot/message_test_helper.rb');g" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/experience_controller_test.rb"

mv -v "test/api/functional/channel/agents_controller_test.rb" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/"
sed -i '' 's/Channel::AgentsControllerTest/ServiceBot::Channel::AgentsControllerTest/;' "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/agents_controller_test.rb"
sed -i '' "s;require_relative '../../test_helper';require_relative '../../../test_helper';g" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/agents_controller_test.rb"

mv -v "test/api/functional/channel/approvals_controller_test.rb" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/"
sed -i '' 's/Channel::ApprovalsControllerTest/ServiceBot::Channel::ApprovalsControllerTest/;' "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/approvals_controller_test.rb"
sed -i '' "s;require_relative '../../test_helper';require_relative '../../../test_helper';g" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/approvals_controller_test.rb"

mv -v "test/api/functional/channel/users_controller_test.rb" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/"
sed -i '' 's/Channel::UsersControllerTest/ServiceBot::Channel::UsersControllerTest/;' "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/users_controller_test.rb"
sed -i '' "s;require_relative '../../test_helper';require_relative '../../../test_helper';g" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/users_controller_test.rb"

mv -v "test/api/functional/channel/service_bot_controller_test.rb" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/"
sed -i '' 's/Channel::ServiceBotControllerTest/ServiceBot::Channel::ServiceBotControllerTest/;' "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/service_bot_controller_test.rb"
sed -i '' "s;require_relative '../../test_helper';require_relative '../../../test_helper';g" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/service_bot_controller_test.rb"

mv -v "test/api/functional/channel/groups_controller_test.rb" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/"
sed -i '' 's/Channel::GroupsControllerTest/ServiceBot::Channel::GroupsControllerTest/;' "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/groups_controller_test.rb"
sed -i '' "s;require_relative '../../test_helper';require_relative '../../../test_helper';g" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/groups_controller_test.rb"

mv -v "test/api/functional/channel/freshchannel_controller_test.rb" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/"
sed -i '' 's/Channel::FreshchannelControllerTest/ServiceBot::Channel::FreshchannelControllerTest/;' "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/freshchannel_controller_test.rb"
sed -i '' "s;require_relative '../../test_helper';require_relative '../../../test_helper';g" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/freshchannel_controller_test.rb"

mv -v "test/api/functional/channel/departments_controller_test.rb" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/"
sed -i '' 's/Channel::DepartmentsControllerTest/ServiceBot::Channel::DepartmentsControllerTest/;' "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/departments_controller_test.rb"
sed -i '' "s;require_relative '../../test_helper';require_relative '../../../test_helper';g" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/departments_controller_test.rb"


mkdir -p "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/service_catalog"
mv -v "test/api/functional/channel/service_catalog/items_controller_test.rb" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/service_catalog/"
sed -i '' 's/Channel::ServiceCatalog::ItemsControllerTest/ServiceBot::Channel::ServiceCatalog::ItemsControllerTest/;' "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/service_catalog/items_controller_test.rb"
sed -i '' "s;require_relative '../../../test_helper';require_relative '../../../../test_helper';g" "${COMPONENT_TEST_PATH}/controllers/service_bot/channel/service_catalog/items_controller_test.rb"


##---------------------------------Migrations------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} migration files"
COMPONENT_MIGRATE_PATH="${COMPONENT_PATH}/db/migrate"
mkdir -p "${COMPONENT_MIGRATE_PATH}"

mv -v "db/migrate/20230403050442_create_servicebot_mapping.rb" "${COMPONENT_MIGRATE_PATH}"
mv -v "db/migrate/20240328123202_create_servicebot_threads.rb" "${COMPONENT_MIGRATE_PATH}"

###-------------Git add----------------------------------------------------------------


rubocop --config .rubocop_custom.yml -A components/service_bot/lib/slack_block_kit_helpers/ticket_helper.rb
rubocop --config .rubocop_custom.yml -A components/service_bot/app/controllers/freddy/intents_controller.rb
rubocop --config .rubocop_custom.yml -A components/service_bot/lib/service_bot/engine.rb
rubocop --config .rubocop_custom.yml -A components/service_bot/spec/controllers/service_bot/channel/message_controller_spec.rb
rubocop --config .rubocop_custom.yml -A components/service_bot/spec/controllers/service_bot/channel/experience_controller_spec.rb

rubocop --config .rubocop_custom.yml -A components/service_bot/app/controllers/freddy/intents_controller.rb
rubocop --config .rubocop_custom.yml -A "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/service_bot_controller_spec.rb"
rubocop --config .rubocop_custom.yml -A "${COMPONENT_SPECS_PATH}/controllers/service_bot/channel/service_bot_controller_spec.rb"

rubocop --config .rubocop_custom.yml -A components/service_bot/app/controllers/service_bot/channel/message_controller.rb
rubocop --config .rubocop_custom.yml -A components/service_bot/app/controllers/service_bot/channel/service_bot_controller.rb
rubocop --config .rubocop_custom.yml -A components/service_bot/app/controllers/service_bot/channel/service_catalog/items_controller.rb


rubocop --config .rubocop_custom.yml -A components/service_bot/spec/controllers/service_bot/channel/service_catalog/items_controller_spec.rb


sed -i '' "s;# frozen_string_literal: true;# frozen_string_literal: true\n# rubocop:disable Layout/TrailingWhitespace, Style/ClassAndModuleChildren, Layout/IndentationWidth, Rails/FilePath;g" components/service_bot/lib/service_bot/template.rb


######### "Coping Service Bot engine file"

cp "scripts/files/service_bot/engine.rb" "${COMPONENT_PATH}/lib/${COMPONENT_NAME}/engine.rb"

#########


git add $COMPONENT_PATH

echo "Completed ServiceBot"

#---------------------------------The End----------------------------------------------------------------