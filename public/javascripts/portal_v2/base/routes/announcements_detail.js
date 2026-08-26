function announcementDetail(ctx) {
  var prevCtx;

  function init() {
    if (!CURR_PAGE_CONTEXT) {
      home();
    }

    if(USER_INFO && USER_INFO.is_agent && !(getParams(ctx.path).preview)) {
      window.location.href= '/helpdesk/custom_dashboard/announcement/' + ctx.params.announcementId;
      return false;
    }

    setPageName(ctx);
    showLoader();
    performServerCall({
      url: API_URLS.announcement + ctx.params.announcementId,
      type: 'GET',
      getPageData: true
    }).then(render);
  }

  function render(data) {
    SideModal.updateSideModal({
      data: data,
      template: PAGES_TEMPLATES.announcement_detail,
      initialFocus: 'announcement-detail-title',
    });
    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: ctx,
        page: PAGE_NAME[ctx.routePath],
        data: data
      }
    });
  }

  function showLoader() {
    var modalData = {
      template: PAGES_TEMPLATES.announcement_detail,
      data: {
        showLoader: true
      }
    };
    if (!SideModal) {
      if (document.activeElement !== document.body) {
        modalData.trigger = document.activeElement;
      }
      modalData.afterClose = afterClose;
      new SideModalActions(modalData);
      prevCtx = CURR_PAGE_CONTEXT.prevCtx;
    }
    else {
      SideModal.updateSideModal(modalData);
    }
  }

  function afterClose(opts) {
    if (opts && opts.fromPageListener) {
      return;
    }
    if (prevCtx) {
      mimicPageChange(prevCtx);
    }
    else {
      page(PAGE_URLS.home);
    }
  }

  init();
}