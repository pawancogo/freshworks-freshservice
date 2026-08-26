var postIncidentReportShow = function (ctx) {
  setPageName(ctx, true);
  var pirId = ctx.params.pirId;
  var apiUrl = API_URLS.post_incident_report.show.replace("[report_id]", pirId);
  var data;

  if (hasAccess(ctx)) {
    init();
  }

  function init() {
    // Show loader while fetching data
    $(PAGE_MAIN).html(PARTIALS.ticket_show_loader());

    // Load Post Incident Report Details
    performServerCall({
      url: apiUrl,
      type: "GET",
      getPageData: true,
    })
      .then(handlePirResponse)
      .catch(handlePirLoadError);
  }

  function handlePirResponse(response) {
    data = response;

    // Redirect if redirect flag is present
    if (data.redirect) {
      window.location.href = data.location;
      return false;
    }

    if (!data.post_incident_report) {
      page.redirect("/support/login");
      return false;
    }

    render();
    afterRender();
  }

  function handlePirLoadError(error) {
    console.error("Error loading post incident report:", error);
  }

  function setPageTitle() {
    document.title = I18n.t("portal.page_title.pir_view", {
      portal_name: PORTAL.name,
      pir_id: pirId,
    });
  }

  function constructPirShowObject() {
    return {
      breadcrumbs: {
        list: [
          {
            url: "/support/post-incident-reports",
            content: I18n.t("portal.post_incident_reports.label"),
          },
          {
            url: ctx.pathname,
            content: "#" + data.post_incident_report.id,
            lastLink: true,
          },
        ],
      },
      post_incident_report: data.post_incident_report,
    };
  }

  function render() {
    setPageTitle();
    var pirShowObj = constructPirShowObject();
    $(PAGE_MAIN).html(PAGES_TEMPLATES.post_incident_report_show(pirShowObj));
  }

  function afterRender() {
    document.getElementsByTagName("html")[0].scrollTop = 0;

    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: ctx,
        page: PAGE_NAME[ctx.routePath],
        data: data,
      },
    });
  }
};
