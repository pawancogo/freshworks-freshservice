export const JOURNEY_APPROVAL_API_URLS = {
  APPROVAL_CHAIN: 'journeys/requests/{journeyRequestId}/activities/{activityId}/approval_chain',
  RESEND: 'journeys/requests/{journeyRequestId}/activities/{activityId}/approvals/{id}/send_reminder',
  CANCEL: 'journeys/requests/{journeyRequestId}/activities/{activityId}/approvals/{id}/cancel',
  UPDATE_APPROVAL_URL: 'journeys/requests/{journeyRequestId}/activities/{activityId}/approvals/{id}',
  UPDATE_APPROVAL_MODULE_URL: 'journeys/requests/{journeyRequestId}/activities/{activityId}/approvals/{id}',
  CANCEL_GROUP: 'journeys/requests/{journeyRequestId}/activities/{activityId}/approval_groups/{approvalGroupId}/cancel',
  CONTENT: 'approvals-platform/approvals/{id}/approval-content',
};
