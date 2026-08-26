# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::Channel::ExperienceController < ServiceBot::Channel::ExperienceBaseController
  before_action :track_metrics, :set_locale
  # For Experience API Action IDS, use this nomenclature.
  # FS_SERVICE_BOT_{USECASE_NAME}_IN_{SCOPE}_{VALUE}
  # Where
  #   USECASE_NAME - Can be an Usecase name, Event/ Command like (SOLUTION_SUGGESTIONS_FEEDBACK, RAISE_A_TICKET
  #   SCOPE - DM, GROUP
  #   VALUE - This can be optional depending on cases, when USECASE_NAME itself defines the value. YES, NO

  ACTION_HANDLERS = {
    slack: {
      # Homepage
      app_home_opened: ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage,
      SERVICEBOT_HOME_PAGE_LOAD: ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage, # for backward compatibility, to be removed when channel changes are done
      SERVICEBOT_APP_HOME_PAGE_APPROVALS_FILTER: ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage,
      SERVICEBOT_APP_HOME_PAGE_NEXT: ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage,
      SERVICEBOT_APP_HOME_PAGE_PREVIOUS: ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage,
      VIEW_DASHBOARD: ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage,
      # Homepage

      # solution suggestions
      FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES: ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback,
      FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO: ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback,
      FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES: ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback,
      FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO: ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback,
      # solution suggestions

      # Raise a Ticket
      create_ticket_servicebot_global: ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal, # global shortcut
      create_ticket_servicebot: ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal, # message shortcut
      FS_SERVICE_BOT_RAISE_ADMISSIONS_TICKET_IN_GROUP: ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal,
      FS_SERVICE_BOT_RAISE_ADMISSIONS_TICKET_IN_DM: ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal,
      FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP: ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal,
      FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM: ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal,
      FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_DM: ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal,
      FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_GROUP: ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal,
      FS_SERVICE_BOT_SHORTCUT_TICKET_WORKSPACE_FIELD_CHANGED_IN_DM: ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal,
      FS_SERVICE_BOT_SHORTCUT_TICKET_WORKSPACE_FIELD_CHANGED_IN_GROUP: ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal,
      FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_DM: ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction,
      FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP: ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction,
      FS_SERVICE_BOT_TICKET_GROUP_FIELD_CHANGED_IN_GROUP: ServiceBot::ExperienceHandler::Slack::RaiseTicket::GroupFieldChanged,
      FS_SERVICE_BOT_TICKET_GROUP_FIELD_CHANGED_IN_DM: ServiceBot::ExperienceHandler::Slack::RaiseTicket::GroupFieldChanged,
      FS_SERVICE_BOT_TICKET_AGENT_FIELD_CHANGED_IN_GROUP: ServiceBot::ExperienceHandler::Slack::RaiseTicket::AgentFieldChanged,
      FS_SERVICE_BOT_TICKET_AGENT_FIELD_CHANGED_IN_DM: ServiceBot::ExperienceHandler::Slack::RaiseTicket::AgentFieldChanged,
      FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_GROUP: ServiceBot::ExperienceHandler::Slack::RaiseTicket::NestedFieldChanged,
      FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_DM: ServiceBot::ExperienceHandler::Slack::RaiseTicket::NestedFieldChanged,
      FS_SERVICE_BOT_RAISE_TICKET_FEEDBACK_IN_DM: ServiceBot::ExperienceHandler::Slack::RaiseTicketFeedback,
      # Raise a Ticket

      # Place Service Request
      # SR_PLACE_REQUEST: ServiceBot::ExperienceHandler::Slack::ServiceRequest::PlaceServiceRequest,
      FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_DM: ServiceBot::ExperienceHandler::Slack::ServiceRequest::PlaceServiceRequest,
      FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_GROUP: ServiceBot::ExperienceHandler::Slack::ServiceRequest::PlaceServiceRequest,
      FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_DM_CONTINUE: ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalOpen,
      FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_GROUP_CONTINUE: ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalOpen,
      FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_DM_SUBMIT: ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave,
      FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_GROUP_SUBMIT: ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave,
      FS_SERVICE_BOT_SERVICE_REQUEST_NESTED_FIELD_CHANGED_IN_GROUP: ServiceBot::ExperienceHandler::Slack::ServiceRequest::NestedFieldChanged,
      FS_SERVICE_BOT_SERVICE_REQUEST_NESTED_FIELD_CHANGED_IN_DM: ServiceBot::ExperienceHandler::Slack::ServiceRequest::NestedFieldChanged,
      # Place Service Request

      # Ticket Reply
      FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM: ServiceBot::ExperienceHandler::Slack::TicketReply::OpenModal,
      FS_SERVICE_BOT_SLACK_ADD_REPLY_OR_NOTE_IN_DM: ServiceBot::ExperienceHandler::Slack::TicketReply::AddReplyOrNote,
      # Ticket Reply

      # Change Reply
      FS_SERVICE_BOT_SLACK_OPEN_CHANGE_REPLY_MODAL_IN_DM:  ServiceBot::ExperienceHandler::Slack::Change::OpenChangeConversationModal,
      FS_SERVICE_BOT_SLACK_CHANGE_ADD_REPLY_OR_NOTE_IN_DM: ServiceBot::ExperienceHandler::Slack::Change::AddReplyOrNote,
      # Change Reply

      # Ticket Private Note
      FS_SERVICE_BOT_OPEN_PRIVATE_NOTE_MODAL_IN_DM: ServiceBot::ExperienceHandler::Slack::TicketPrivateNote::OpenModal,
      FS_SERVICE_BOT_ADD_PRIVATE_NOTE_IN_DM: ServiceBot::ExperienceHandler::Slack::TicketPrivateNote::SavePrivateNote,
      # Ticket Private Note

      # Ticket Update
      FS_SERVICE_BOT_SLACK_OPEN_UPDATE_TICKET_MODAL_IN_DM: ServiceBot::ExperienceHandler::Slack::TicketUpdate::OpenModal,
      FS_SERVICE_BOT_SLACK_UPDATE_TICKET_PROPERTIES_IN_DM: ServiceBot::ExperienceHandler::Slack::TicketUpdate::UpdateTicketProperties,
      # Ticket Update

      # Feedback Controls
      FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_DM: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_MORE_SERVICE_ITEMS_IN_DM: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_DM: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_MORE_SOLUTION_ARTICLES_IN_DM: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_GROUP: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_MORE_SERVICE_ITEMS_IN_GROUP: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_GROUP: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_MORE_SOLUTION_ARTICLES_IN_GROUP: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      # Feedback Controls
      FS_SERVICE_BOT_SLACK_OPEN_APPROVAL_STATUS_MODAL_IN_DM: ServiceBot::ExperienceHandler::Slack::ApprovalStatus::OpenApprovalStatusModal,
      FS_SERVICE_BOT_SLACK_OPEN_REQUESTED_ITEMS_MODAL: ServiceBot::ExperienceHandler::Slack::OpenRequestedItemsModal,

      FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_DM: ServiceBot::ExperienceHandler::Slack::GetAgentLiveHelp,
      FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_GROUP: ServiceBot::ExperienceHandler::Slack::GetAgentLiveHelp,
      FS_SERVICE_BOT_SLACK_CLOSE_TICKET_IN_GROUP: ServiceBot::ExperienceHandler::Slack::CloseTicketInGroup,

      # Approval Action
      FS_SERVICE_BOT_SLACK_OPEN_APPROVE_MODAL_IN_DM: ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen,
      FS_SERVICE_BOT_SLACK_OPEN_REJECT_MODAL_IN_DM: ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen,
      FS_SERVICE_BOT_SLACK_APPROVAL_REJECT_IN_DM: ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction,
      FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM: ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction,
      # Approval Action

      # Approval Catalog Item Custom fields
      FS_SERVICE_BOT_SLACK_APPROVAL_OPEN_OTHER_DETAILS_MODAL: ServiceBot::ExperienceHandler::Slack::Approval::OpenOtherDetailsModal,
      FS_SERVICE_BOT_SLACK_APPROVAL_OTHER_DETAILS_NEXT: ServiceBot::ExperienceHandler::Slack::Approval::OpenOtherDetailsModal,
      FS_SERVICE_BOT_SLACK_APPROVAL_OTHER_DETAILS_PREV: ServiceBot::ExperienceHandler::Slack::Approval::OpenOtherDetailsModal,

      FS_SERVICE_BOT_SLACK_INCIDENT_OPEN_OTHER_DETAILS_MODAL: ServiceBot::ExperienceHandler::Slack::Ticket::GetMoreDetails,
      FS_SERVICE_BOT_SLACK_INCIDENT_OTHER_DETAILS_NEXT: ServiceBot::ExperienceHandler::Slack::Ticket::GetMoreDetails,
      FS_SERVICE_BOT_SLACK_INCIDENT_OTHER_DETAILS_PREV: ServiceBot::ExperienceHandler::Slack::Ticket::GetMoreDetails,
      # Approval Catalog Item Custom fields
      FS_SERVICE_BOT_SLACK_SR_OPEN_OTHER_DETAILS_MODAL: ServiceBot::ExperienceHandler::Slack::OpenSrOtherDetailsModal,
      FS_SERVICE_BOT_SLACK_SR_OTHER_DETAILS_NEXT: ServiceBot::ExperienceHandler::Slack::OpenSrOtherDetailsModal,
      FS_SERVICE_BOT_SLACK_SR_OTHER_DETAILS_PREV: ServiceBot::ExperienceHandler::Slack::OpenSrOtherDetailsModal
  },
    msteams: {
      FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_STATUS_FORM_IN_DM: ServiceBot::ExperienceHandler::Msteams::ApprovalStatus::OpenApprovalStatusForm,

      # Approval Action
      FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_FORM_IN_DM: ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm,
      FS_SERVICE_BOT_MSTEAMS_APPROVAL_REJECT_IN_DM: ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction,
      FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM: ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction,
      # Approval Action

      FS_SERVICE_BOT_MSTEAMS_ADD_REPLY_OR_NOTE_IN_DM: ServiceBot::ExperienceHandler::Msteams::Conversations::AddReplyOrNote,
      FS_SERVICE_BOT_MSTEAMS_ADD_REPLY_OR_NOTE_IN_GROUP: ServiceBot::ExperienceHandler::Msteams::Conversations::AddReplyOrNote,
      FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_DM: ServiceBot::ExperienceHandler::Msteams::Conversations::OpenConversationForm,
      FS_SERVICE_BOT_TEAMS_OCS_TICKET_PRIVATE_NOTE_IN_DM: ServiceBot::ExperienceHandler::Msteams::TicketPrivateNote::AddPrivateNote,
      FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_GROUP: ServiceBot::ExperienceHandler::Msteams::Conversations::OpenConversationForm,

      # Feedback Controls
      FS_SERVICE_BOT_MSTEAMS_SEARCH_SERVICE_ITEMS_IN_DM: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_MSTEAMS_MORE_SERVICE_ITEMS_IN_DM: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_MSTEAMS_SEARCH_SOLUTION_ARTICLES_IN_DM: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_MSTEAMS_MORE_SOLUTION_ARTICLES_IN_DM: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_MSTEAMS_SEARCH_SERVICE_ITEMS_IN_GROUP: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_MSTEAMS_MORE_SERVICE_ITEMS_IN_GROUP: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_MSTEAMS_SEARCH_SOLUTION_ARTICLES_IN_GROUP: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_MSTEAMS_MORE_SOLUTION_ARTICLES_IN_GROUP: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      # Feedback Controls

      # Change conversation
      FS_SERVICE_BOT_MSTEAMS_CHANGE_CONVERSATION_FORM_IN_DM: ServiceBot::ExperienceHandler::Msteams::Change::OpenChangeConversationForm,
      FS_SERVICE_BOT_MSTEAMS_CHANGE_ADD_REPLY_OR_NOTE_IN_DM: ServiceBot::ExperienceHandler::Msteams::Change::AddReplyOrNote,
      # Change conversation

      # Approval Catalog Item Custom fields
      FS_SERVICE_BOT_MSTEAMS_APPROVAL_OPEN_OTHER_DETAILS_MODAL: ServiceBot::ExperienceHandler::Msteams::Approval::OpenOtherDetailsModal,
      FS_SERVICE_BOT_MSTEAMS_APPROVAL_OPEN_OTHER_DETAILS_NEXT: ServiceBot::ExperienceHandler::Msteams::Approval::OpenOtherDetailsModal,
      FS_SERVICE_BOT_MSTEAMS_APPROVAL_OPEN_OTHER_DETAILS_PREV: ServiceBot::ExperienceHandler::Msteams::Approval::OpenOtherDetailsModal,
      # Approval Catalog Item Custom fields

      # Ms teams group notification
      FS_SERVICE_BOT_MSTEAMS_OPEN_UPDATE_TICKET_FORM_IN_GROUP: ServiceBot::ExperienceHandler::Msteams::Group::OpenTicketUpdateForm,

      # Agent group notification
      FS_SERVICE_BOT_MSTEAMS_UPDATE_TICKET_IN_GROUP: ServiceBot::ExperienceHandler::Msteams::Group::UpdateTicket,

      # Fetch specific approval, ticket
      FS_SERVICE_BOT_MSTEAMS_FETCH_APPROVAL: ServiceBot::ExperienceHandler::Msteams::Approval::FetchApproval,
      FS_SERVICE_BOT_MSTEAMS_FETCH_TICKET_IN_DM: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_MSTEAMS_FETCH_TICKET_IN_GROUP: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      # Fetch specific approval, ticket

      FS_SERVICE_BOT_MSTEAMS_TICKET_MORE_DETAILS_IN_GROUP: ServiceBot::ExperienceHandler::Msteams::TicketMoreDetails::GetMoreDetails,

      # Filter tickets
      FS_SERVICE_BOT_MSTEAMS_REQUESTER_FILTER_TICKETS: ServiceBot::ExperienceHandler::AskAdviceFromFreddy,
      FS_SERVICE_BOT_MSTEAMS_AGENT_FILTER_TICKETS: ServiceBot::ExperienceHandler::Msteams::AgentFilterTicket,
      # Filter tickets

      # Place Service Request
      FS_SERVICE_BOT_MSTEAMS_PLACE_SERVICE_REQUEST_IN_DM: ServiceBot::ExperienceHandler::Msteams::ServiceRequest::OpenServiceRequestForm,
      FS_SERVICE_BOT_MSTEAMS_PLACE_SERVICE_REQUEST_IN_GROUP: ServiceBot::ExperienceHandler::Msteams::ServiceRequest::OpenServiceRequestForm,
      FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_DM: ServiceBot::ExperienceHandler::Msteams::ServiceRequest::RequestedItemFormOpen,
      FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_GROUP: ServiceBot::ExperienceHandler::Msteams::ServiceRequest::RequestedItemFormOpen,
      FS_SERVICE_BOT_MSTEAMS_REQUESTED_ITEM_FORM_SUBMIT_IN_DM: ServiceBot::ExperienceHandler::Msteams::ServiceRequest::SubmitRequestedItemsForm,
      FS_SERVICE_BOT_MSTEAMS_REQUESTED_ITEM_FORM_SUBMIT_IN_GROUP: ServiceBot::ExperienceHandler::Msteams::ServiceRequest::SubmitRequestedItemsForm,
      # Place Service Request

      # raise a ticket
      FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM: ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm,
      FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_CONTINUE_IN_DM: ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentForm,
      FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_DM: ServiceBot::ExperienceHandler::Msteams::RaiseTicket::SubmitIncident,
      FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_GROUP: ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm,
      FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_CONTINUE_IN_GROUP: ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentForm,
      FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_GROUP: ServiceBot::ExperienceHandler::Msteams::RaiseTicket::SubmitIncident,
      FS_SERVICE_BOT_MSTEAMS_CREATE_ADMISSIONS_TICKET: ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentWorkspaceForm,
      # raise a ticket

      FS_SERVICE_BOT_MSTEAMS_AGENT_SHOW_REQUESTED_TICKETS_IN_DM: ServiceBot::ExperienceHandler::Msteams::AgentShowRequestedTickets,
      FS_SERVICE_BOT_MSTEAMS_AGENT_SHOW_ASSIGNED_TICKETS_IN_DM: ServiceBot::ExperienceHandler::Msteams::AgentShowAssignedTickets,
      FS_SERVICE_BOT_MSTEAMS_ASSOCIATE_GROUP_CHANNEL: ServiceBot::ExperienceHandler::Msteams::AssociateGroupChannel,
      FS_SERVICE_BOT_MSTEAMS_FETCH_GROUP_TICKETS: ServiceBot::ExperienceHandler::Msteams::FetchGroupTickets,

      FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES: ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback,
      FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO: ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback,
      FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES: ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback,
      FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO: ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback,

      FS_SERVICE_BOT_MSTEAMS_SURVEY_IN_IFRAME: ServiceBot::ExperienceHandler::Msteams::TicketSurvey
    },
    gchat: {
      FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES: ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback,
      FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO: ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback,
      FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES: ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback,
      FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO: ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback,
      # Approval
      FS_SERVICE_BOT_GCHAT_OPEN_APPROVE_MODAL_IN_DM: ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalModalOpen,
      FS_SERVICE_BOT_GCHAT_OPEN_REJECT_MODAL_IN_DM: ServiceBot::ExperienceHandler::Gchat::Approval::RejectModalOpen,
      FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM: ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalAction,
      FS_SERVICE_BOT_GCHAT_APPROVAL_REJECT_IN_DM: ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalAction,

      FS_SERVICE_BOT_GCHAT_SHOW_MY_TICKETS: ServiceBot::ExperienceHandler::Gchat::AskAdviceFromFreddy,
      FS_SERVICE_BOT_GCHAT_SHOW_MY_PENDING_APPROVALS: ServiceBot::ExperienceHandler::Gchat::AskAdviceFromFreddy
    }
  }.with_indifferent_access
  ACTION_HANDLERS[:slack].default = ServiceBot::ExperienceHandler::Default
  ACTION_HANDLERS[:msteams].default = ServiceBot::ExperienceHandler::Default
  ACTION_HANDLERS[:gchat].default = ServiceBot::ExperienceHandler::Default

  def create
    @response_data = action_handler.call
    Rails.logger.info("Response: #{@response_data.to_json}")
    render '/response', status: :ok
  end

  private

  def action_handler
    @_action_handler ||= ACTION_HANDLERS[params[:id]][action_id].new(params: params_hash(params).merge(action_id: action_id))
  end

  def action_id
    @_action_id ||=  SERVICE_BOT_APPS[params[:channel_type]][:action_id].call(params_hash(params))
  end

  def track_metrics
    VirtualAgent::Metrics.new(type: action_id, params: params, source: params[:channel_type].downcase).call
  end
end
