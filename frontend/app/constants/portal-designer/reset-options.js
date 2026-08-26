const RESET_OPTIONS_MAP = intl => { 
  return [
    {
      id: 'reset-page-to-last-published',
      label: intl.t('portal_designer.reset_page_to_last_published'),
      desc: intl.t('portal_designer.reset_page_to_last_published_desc'),
      disabled: true
    },
    {
      id: 'reset-all-to-last-published',
      label: intl.t('portal_designer.reset_to_last_published'),
      desc: intl.t('portal_designer.reset_to_last_published_desc'),
      disabled: true
    },
    {
      id: 'reset-all-to-default',
      label: intl.t('portal_designer.reset_to_default'),
      desc: intl.t('portal_designer.reset_to_default_desc'),
      disabled: false,
      caution: true
    }
  ];
}


const TRY_IT_OUT_RESET_OPTIONS = intl => { 
  return [
    {
      id: 'reset-to-initial',
      label: intl.t('portal_designer.reset_to_initial'),
      desc: intl.t('portal_designer.reset_to_initial_desc'),
      disabled: false
    },
    {
      id: 'reset-all-to-default',
      label: intl.t('portal_designer.reset_to_default'),
      desc: intl.t('portal_designer.reset_to_default_no_publish'),
      disabled: false,
      caution: true
    }
  ];
}
export {
  RESET_OPTIONS_MAP,
  TRY_IT_OUT_RESET_OPTIONS
};
