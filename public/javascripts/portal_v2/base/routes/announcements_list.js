function announcementsList(ctx) {

  function init() {
    if (!CURR_PAGE_CONTEXT) {
      home();
    }
    setPageName(ctx);
    showLoader();
    performServerCall({
      url: API_URLS.announcement,
      type: 'GET',
      getPageData: true
    }).then(render);
  }

  function render(data) {
    SideModal.updateSideModal({
      data: data,
      template: PAGES_TEMPLATES.announcements_list,
      initialFocus: ['no-announcement-msg', 'modal-header']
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
      template: PARTIALS.loader
    };
    if (!SideModal) {
      if (document.activeElement !== document.body) {
        modalData.trigger = document.activeElement;
      }
      modalData.afterClose = afterClose;
      new SideModalActions(modalData);
      announcementCtx = CURR_PAGE_CONTEXT.prevCtx;
    }
    else {
      SideModal.updateSideModal(modalData);
    }
  }

  function afterClose(opts) {
    if (opts && opts.fromPageListener) {
      return;
    }
    if (announcementCtx) {
      mimicPageChange(announcementCtx);
    }
    else {
      page(PAGE_URLS.home);
    }
  }

  init();
}

var announcementCtx;
//Closes the Side modal when back button is clicked
function closeSideModal(ctx, next) {
  if (SideModal && !page.current.startsWith(PAGE_URLS.announcements)) {
    SideModal.close(null, {
      fromPageListener: true
    });
  }
  next();
}