function notFound(ctx) {

  if(ctx !== undefined) {
    window.location.href = ctx.path;
  }
  else {
    $('body').attr('page', 'not_found');
    document.title = I18n.t('portal.not_found.page_does_not_exist');
    $(PAGE_MAIN).html(PAGES_TEMPLATES.not_found());
  }

}