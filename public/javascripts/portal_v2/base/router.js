/*
  
  * All Routes and route related function bindings

  Sample Route Syntax:
    > page('<route after /support>', <function name>)

*/

var Router = function() {

  page('*', setPageConfigs);


  page('/support/home', home);

  page('/support/announcements', announcementsList);
  page.exit('/support/announcements', closeSideModal);
  page('/support/announcements/:announcementId', announcementDetail);
  page.exit('/support/announcements/:announcementId', closeSideModal);

  page('/support/tickets/new', ticketNew);
  page.exit('/support/tickets/new', closeAssociateAsset);

  page('/support/tickets', ticketList);
  page.exit('/support/tickets', clearTicketList);

  page('/support/post-incident-reports', postIncidentReportsList);
  page.exit('/support/post-incident-reports', clearPostIncidentReportsList);

  page('/support/post-incident-reports/:pirId', postIncidentReportShow);

  page('/support/approvals/pending', approvalList);
  page('/support/action_items', actionItemList);
  page.exit('/support/action_items', detachEventListeners);

  page('/support/tickets/:ticketId', ticketShow);
  page.exit('/support/tickets/:ticketId', detachEventListeners);

  page('/support/catalog/items/:catalogId', serviceRequest);
  page.exit('/support/catalog/items/:catalogId', closeSideModal, clearBusinessRules);

  page('/support/catalog/items', catalogList);
  page.exit('/support/catalog/items', destroyCatalogList);
  
  page('/support/search', window.FEATURES.freddy_agent_enabled ? vaOnPortal : portalSearchPage);
  page('/support/search/:module', window.FEATURES.freddy_agent_enabled ? vaOnPortal : portalSearchPage);
  page.exit('/support/search', closePortalSearch);
  page.exit('/support/search/*', closePortalSearch);
  
  page('/support/profile/edit', profileEdit);
  page.exit('/support/profile/edit', detachUserAssetsTabEvent);
  
  page('/support/signup', signup);

  page('/support/solutions', solutionHome);
  page.exit('/support/solutions', destroySolutionHome);

  page('/support/solutions/:category_id', solutionHome);
  page.exit('/support/solutions/:category_id', destroySolutionHome);

  page('/support/solutions/folders/:folder_id', articlesList);
  page.exit('/support/solutions/folders/:folder_id', clearArticlesList);

  page('/support/solutions/articles/:article_id', articleView);

  page('/support/login', login);

  page('/password_resets/:token/edit', passwordReset);

  page('/password_resets/:token', passwordReset);

  page('/support/changes', changeList);
  page.exit('/support/changes', clearChangeList);

  page('/support/journey_requests', journeyRequestsList);
  page.exit('/support/journey_requests', clearjourneyRequestsList);
  page('/support/journey_requests/:id', journeyRequestDetails);
  page.exit('/support/journey_requests/:id', clearJourneyRequestDetails);

  page('/support/journeys', journeysList);
  page.exit('/support/journeys', clearJourneysList);
  page('/support/journeys/requests/:journeyId/tasks/:taskId/task', journeyPlainTask);
  page.exit('/support/journeys/requests/:journeyId/tasks/:taskId/task', clearjourneyPlainTask);
  page('/support/journeys/requests/:journeyId/activities/:activityId/tasks/:taskId/task', journeyPlainTask);
  page.exit('/support/journeys/requests/:journeyId/activities/:activityId/tasks/:taskId/task', clearjourneyPlainTask);
  page('/support/journeys/requests/:reqId/tasks/:taskId/form', journeyFormActivity);
  page.exit('/support/journeys/requests/:reqId/tasks/:taskId/form', clearJourneyFormActivity);
  page('/support/journeys/requests/:reqId/activities/:activityId/tasks/:taskId/form', journeyFormActivity);
  page.exit('/support/journeys/requests/:reqId/activities/:activityId/tasks/:taskId/form', clearJourneyFormActivity);
  page('/support/journeys/requests/:reqId/activities/:activityId/tasks/:taskId/sr_form', journeyFormActivity);
  page.exit('/support/journeys/requests/:reqId/activities/:activityId/tasks/:taskId/sr_form', clearJourneyFormActivity);

  // guest user routes
  page('/support/guests', actionItemList);
  page.exit('/support/guests', detachEventListeners);
  page('/support/guests/journeys/requests/:journeyId/tasks/:taskId/task', journeyPlainTask);
  page.exit('/support/guests/journeys/requests/:journeyId/tasks/:taskId/task', clearjourneyPlainTask);
  page('/support/guests/journeys/requests/:journeyId/activities/:activityId/tasks/:taskId/task', journeyPlainTask);
  page.exit('/support/guests/journeys/requests/:journeyId/activities/:activityId/tasks/:taskId/task', clearjourneyPlainTask);
  page('/support/guests/journeys/requests/:reqId/tasks/:taskId/form', journeyFormActivity);
  page.exit('/support/guests/journeys/requests/:reqId/tasks/:taskId/form', clearJourneyFormActivity);
  page('/support/guests/journeys/requests/:reqId/activities/:activityId/tasks/:taskId/form', journeyFormActivity);
  page.exit('/support/guests/journeys/requests/:reqId//activities/:activityId/tasks/:taskId/form', clearJourneyFormActivity);

  page('/support/changes/:changeId', redirectToV1Layout);
  page('/support/employee_onboarding', redirectToV1Layout);
  page('/support/employee_onboarding/:onboardingId', redirectToV1Layout);
  page('/google/login', redirectToV1Layout);
  page('/support/agent_portal/view', redirectToAgentPortal);
  page('/support/freddy',vaOnPortal);

  page('/support/journeys/:configId', journeyRequestNew);
  page.exit('/support/journeys/:configId', clearJourneyRequestNew);

  page('*', notFound);

  page();

};
